import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/platform/clipboard_service_impl.dart';

int _writeCalls(List<MethodCall> calls) =>
    calls.where((MethodCall call) => call.method == 'Clipboard.setData').length;

int _readCalls(List<MethodCall> calls) =>
    calls.where((MethodCall call) => call.method == 'Clipboard.getData').length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late String? clipboardText;
  late List<MethodCall> calls;
  late bool failRead;
  late bool failWrite;
  late bool missingReadImplementation;

  setUp(() {
    clipboardText = null;
    calls = <MethodCall>[];
    failRead = false;
    failWrite = false;
    missingReadImplementation = false;

    messenger.setMockMethodCallHandler(SystemChannels.platform, (
      MethodCall call,
    ) async {
      calls.add(call);
      switch (call.method) {
        case 'Clipboard.setData':
          if (failWrite) {
            throw PlatformException(code: 'write_failed');
          }
          final Map<Object?, Object?> arguments =
              call.arguments as Map<Object?, Object?>;
          clipboardText = arguments['text'] as String?;
          return null;
        case 'Clipboard.getData':
          if (missingReadImplementation) {
            throw MissingPluginException('no clipboard implementation');
          }
          if (failRead) {
            throw PlatformException(code: 'read_failed');
          }
          return <String, dynamic>{'text': clipboardText};
        default:
          return null;
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('writes the exact value and clears it after the default delay', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(service.copySensitive('123456'));
      async.flushMicrotasks();

      expect(calls, hasLength(1));
      expect(calls.single.method, 'Clipboard.setData');
      expect(calls.single.arguments, <Object?, Object?>{'text': '123456'});
      expect(clipboardText, '123456');

      async.elapse(const Duration(seconds: 29));
      expect(clipboardText, '123456');
      expect(_readCalls(calls), 0);

      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();

      expect(_readCalls(calls), 1);
      expect(clipboardText, '');
      expect(_writeCalls(calls), 2);

      service.dispose();
    });
  });

  test('honours an explicit autoClearAfter instead of the default', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(
        service.copySensitive(
          '654321',
          autoClearAfter: const Duration(seconds: 5),
        ),
      );
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 4));
      expect(clipboardText, '654321');

      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(clipboardText, '');

      service.dispose();
    });
  });

  test('a custom default delay is used when no override is given', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl(
        defaultClearAfter: const Duration(seconds: 3),
      );

      unawaited(service.copySensitive('111222'));
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 2));
      expect(clipboardText, '111222');

      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(clipboardText, '');

      service.dispose();
    });
  });

  test('a null default delay disables automatic clearing', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl(
        defaultClearAfter: null,
      );

      unawaited(service.copySensitive('246810'));
      async.flushMicrotasks();

      async.elapse(const Duration(hours: 1));
      async.flushMicrotasks();

      expect(clipboardText, '246810');
      expect(_readCalls(calls), 0);

      service.dispose();
    });
  });

  test('autoClear false never clears, even with an explicit delay', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(
        service.copySensitive(
          '777777',
          autoClearAfter: Duration.zero,
          autoClear: false,
        ),
      );
      async.flushMicrotasks();

      expect(clipboardText, '777777');
      expect(_writeCalls(calls), 1);

      async.elapse(const Duration(hours: 1));
      async.flushMicrotasks();

      expect(_readCalls(calls), 0);
      expect(_writeCalls(calls), 1);
      expect(clipboardText, '777777');

      service.dispose();
    });
  });

  test('a zero duration clears immediately after the write', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(service.copySensitive('000000', autoClearAfter: Duration.zero));
      async.flushMicrotasks();

      expect(clipboardText, '');
      expect(_writeCalls(calls), 2);
      expect(calls.last.arguments, <Object?, Object?>{'text': ''});

      // Nothing is left scheduled to fire later.
      async.elapse(const Duration(hours: 1));
      async.flushMicrotasks();
      expect(_writeCalls(calls), 2);

      service.dispose();
    });
  });

  test('leaves a clipboard that changed after the copy untouched', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(service.copySensitive('123456'));
      async.flushMicrotasks();

      clipboardText = 'written by someone else';
      final int writesBefore = _writeCalls(calls);

      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();

      expect(clipboardText, 'written by someone else');
      expect(_writeCalls(calls), writesBefore);
      expect(_readCalls(calls), 1);

      service.dispose();
    });
  });

  test('a second copy cancels the clear scheduled by the first', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(service.copySensitive('111111'));
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 20));
      unawaited(service.copySensitive('222222'));
      async.flushMicrotasks();
      expect(clipboardText, '222222');

      // The first timer would have fired 30s after the first copy.
      async.elapse(const Duration(seconds: 10));
      async.flushMicrotasks();
      expect(clipboardText, '222222');

      // The second timer fires 30s after the second copy.
      async.elapse(const Duration(seconds: 20));
      async.flushMicrotasks();
      expect(clipboardText, '');

      service.dispose();
    });
  });

  test('dispose cancels a pending clear', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(service.copySensitive('999999'));
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 10));
      service.dispose();

      async.elapse(const Duration(hours: 1));
      async.flushMicrotasks();

      expect(clipboardText, '999999');
      expect(_readCalls(calls), 0);
    });
  });

  test('does nothing when reading the clipboard fails', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(service.copySensitive('135790'));
      async.flushMicrotasks();
      final int writesBefore = _writeCalls(calls);

      failRead = true;
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();

      expect(_readCalls(calls), 1);
      expect(_writeCalls(calls), writesBefore);
      expect(clipboardText, '135790');

      service.dispose();
    });
  });

  test('does nothing when the clipboard channel is missing', () {
    fakeAsync((FakeAsync async) {
      final ClipboardServiceImpl service = ClipboardServiceImpl();

      unawaited(service.copySensitive('864209'));
      async.flushMicrotasks();
      final int writesBefore = _writeCalls(calls);

      missingReadImplementation = true;
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();

      expect(_readCalls(calls), 1);
      expect(_writeCalls(calls), writesBefore);
      expect(clipboardText, '864209');

      service.dispose();
    });
  });
}
