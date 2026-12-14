import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/logging/secure_logger.dart';

final class _CapturingSink implements LogSink {
  final List<String> lines = <String>[];

  @override
  void write(String line) {
    lines.add(line);
  }
}

final class _EvilValue {
  @override
  String toString() => 'JBSWY3DPEHPK3PXP';
}

void main() {
  late _CapturingSink sink;
  late SecureLogger logger;

  setUp(() {
    sink = _CapturingSink();
    logger = SecureLogger(sink: sink);
  });

  group('rendering', () {
    test('writes one line with scalar fields', () {
      logger.info('vault.opened', <String, Object?>{
        'accountId': 'abc',
        'count': 3,
        'latency': 1.5,
        'ok': true,
        'nothing': null,
      });

      expect(sink.lines, <String>[
        'vault.opened accountId=abc count=3 latency=1.5 ok=true nothing=null',
      ]);
    });

    test('replaces non-scalar values without calling toString', () {
      logger.info('custom', <String, Object?>{
        'list': <int>[1, 2],
        'map': <String, int>{'a': 1},
        'object': _EvilValue(),
      });

      final line = sink.lines.single;
      expect(
        line,
        'custom list=<non-scalar> map=<non-scalar> object=<non-scalar>',
      );
      expect(line.contains('JBSWY3DPEHPK3PXP'), isFalse);
    });

    test('keeps a record on a single line', () {
      logger.info('multiline', <String, Object?>{'value': 'first\nsecond'});

      final line = sink.lines.single;
      expect(line.contains('\n'), isFalse);
      expect(line, 'multiline value=first second');
    });
  });

  group('redaction', () {
    test('redacts otpauth URIs', () {
      const uri =
          'otpauth://totp/Example:alice@example.com'
          '?secret=JBSWY3DPEHPK3PXP&issuer=Example';
      logger.info('scan', <String, Object?>{'payload': uri});

      final line = sink.lines.single;
      expect(line, 'scan payload=<redacted>');
      expect(line.contains('JBSWY3DPEHPK3PXP'), isFalse);
      expect(line.contains('otpauth'), isFalse);
    });

    test('redacts base32 secrets including grouped digits', () {
      logger.info('secret', <String, Object?>{
        'compact': 'JBSWY3DPEHPK3PXP',
        'grouped': 'JBSW Y3DP EHPK 3PXP',
      });

      expect(sink.lines.single, 'secret compact=<redacted> grouped=<redacted>');
    });

    test('redacts base64-like blobs', () {
      final blob = List<String>.filled(32, 'A').join();
      final padded = base64Encode(List<int>.filled(16, 1));
      logger.info('blob', <String, Object?>{'value': blob, 'padded': padded});

      expect(sink.lines.single, 'blob value=<redacted> padded=<redacted>');
    });

    test('redacts long hexadecimal strings', () {
      logger.info('digest', <String, Object?>{
        'value': '0123456789abcdef0123456789abcdef',
      });

      expect(sink.lines.single, 'digest value=<redacted>');
    });

    test('redacts values whose field name is sensitive', () {
      logger.info('settings', <String, Object?>{
        'secret': 'alpha',
        'passWord': 'bravo',
        'access_token': 'charlie',
        'apiKey': 'delta',
        'safe': 'echo',
      });

      expect(
        sink.lines.single,
        'settings secret=<redacted> passWord=<redacted> '
        'access_token=<redacted> apiKey=<redacted> safe=echo',
      );
    });
  });

  group('limits', () {
    test('truncates ordinary string values', () {
      final shortLogger = SecureLogger(sink: sink, maxFieldLength: 5);
      shortLogger.info('trim', <String, Object?>{'value': 'hello world'});

      expect(sink.lines.single, 'trim value=hello');
    });

    test('keeps full values at the limit', () {
      final shortLogger = SecureLogger(sink: sink, maxFieldLength: 5);
      shortLogger.info('trim', <String, Object?>{'value': 'hello'});

      expect(sink.lines.single, 'trim value=hello');
    });

    test('disabled logger emits nothing', () {
      final disabled = SecureLogger(sink: sink, enabled: false);
      disabled.info('one');
      disabled.warn('two', <String, Object?>{'secret': 'value'});
      disabled.error(
        'three',
        error: StateError('JBSWY3DPEHPK3PXP'),
        stack: StackTrace.current,
      );

      expect(sink.lines, isEmpty);
    });
  });

  group('errors', () {
    test('logs AppException runtime type and stable code', () {
      logger.error('init.failed', error: const MasterKeyMismatchException());

      expect(
        sink.lines.single,
        'init.failed error=MasterKeyMismatchException '
        'code=master_key_mismatch',
      );
    });

    test('never renders exception messages or payloads', () {
      const secret = 'JBSWY3DPEHPK3PXP';
      final failure = Exception(
        'leaked $secret otpauth://totp/x?secret=$secret',
      );
      logger.error('failure', error: failure, stack: StackTrace.current);

      final line = sink.lines.single;
      expect(line.contains(secret), isFalse);
      expect(line.contains('otpauth'), isFalse);
      expect(line.contains('leaked'), isFalse);
      expect(line, startsWith('failure error='));
      expect(line, endsWith('stack=present'));
    });

    test('does not record an empty stack trace', () {
      logger.error('failure', stack: StackTrace.empty);

      expect(sink.lines.single.contains('stack='), isFalse);
    });

    test('user fields cannot override built-in error fields', () {
      logger.error(
        'failure',
        error: const SecureStorageException('secure_storage_unavailable'),
        fields: <String, Object?>{'error': 'spoofed', 'code': 'spoofed'},
      );

      expect(
        sink.lines.single,
        'failure error=SecureStorageException '
        'code=secure_storage_unavailable',
      );
    });
  });
}
