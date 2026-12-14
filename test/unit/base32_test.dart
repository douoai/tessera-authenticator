import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/base32.dart';

void main() {
  group('Base32.decode RFC 4648 vectors', () {
    const vectors = <String, String>{
      'MY======': 'f',
      'MZXQ====': 'fo',
      'MZXW6===': 'foo',
      'MZXW6YQ=': 'foob',
      'MZXW6YTB': 'fooba',
      'MZXW6YTBOI======': 'foobar',
    };

    for (final entry in vectors.entries) {
      test('decodes ${entry.key}', () {
        expect(utf8.decode(Base32.decode(entry.key)), entry.value);
      });
    }

    const unpaddedVectors = <String, String>{
      'MY': 'f',
      'MZXQ': 'fo',
      'MZXW6': 'foo',
      'MZXW6YQ': 'foob',
      'MZXW6YTB': 'fooba',
      'MZXW6YTBOI': 'foobar',
    };

    for (final entry in unpaddedVectors.entries) {
      test('decodes unpadded ${entry.key}', () {
        expect(utf8.decode(Base32.decode(entry.key)), entry.value);
      });
    }

    // The task brief listed 'ME======' -> 'f' and friends, but those strings
    // are the RFC 4648 encodings of 'a', 'ab', 'abc' and 'abcde'. The codec
    // follows the RFC so it interoperates with real authenticators.
    test('brief example strings follow the RFC, not the shifted labels', () {
      expect(utf8.decode(Base32.decode('ME======')), 'a');
      expect(utf8.decode(Base32.decode('MFRA====')), 'ab');
      expect(utf8.decode(Base32.decode('MFRGG===')), 'abc');
      expect(utf8.decode(Base32.decode('MFRGGZDF')), 'abcde');
    });

    test('accepts lowercase and mixed case', () {
      expect(utf8.decode(Base32.decode('mzxw6ytboi======')), 'foobar');
      expect(utf8.decode(Base32.decode('MzXw6YtBoI======')), 'foobar');
    });

    test('ignores ASCII spaces and hyphens anywhere', () {
      expect(
        utf8.decode(Base32.decode('  mz-xw 6y-tb oi ==  == ==  ')),
        'foobar',
      );
      expect(utf8.decode(Base32.decode('M-Z-X-W-6-Y-T-B-O-I')), 'foobar');
      expect(utf8.decode(Base32.decode('-ME------')), 'a');
    });

    test('decodes a realistic authenticator secret', () {
      final bytes = Base32.decode('JBSWY3DPEHPK3PXP');
      expect(
        bytes,
        equals(<int>[72, 101, 108, 108, 111, 33, 222, 173, 190, 239]),
      );
      expect(bytes, isA<Uint8List>());
    });

    test('rejects empty and separator-only input', () {
      for (final input in <String>['', '   ', '---', '- - -', '=']) {
        expect(
          () => Base32.decode(input),
          throwsFormatException,
          reason: 'input: "$input"',
        );
      }
    });

    test('rejects characters outside the alphabet', () {
      const invalidAlphabet = <String>[
        'MFRG!ZDF',
        'MFRG0ZDF',
        'MFRG1ZDF',
        'MFRG8ZDF',
        'MFRG9ZDF',
        'MFRG_ZDF',
        'MFRG.ZDF',
        'MFRG\u00e9ZDF',
      ];
      for (final input in invalidAlphabet) {
        expect(
          () => Base32.decode(input),
          throwsFormatException,
          reason: 'input: $input',
        );
      }
    });

    test('rejects invalid lengths', () {
      for (final input in <String>['M', 'MFR', 'MFRGGZ', 'MFRGGZDFM']) {
        expect(
          () => Base32.decode(input),
          throwsFormatException,
          reason: 'input: $input',
        );
      }
    });

    test('rejects misplaced or malformed padding', () {
      const invalidPadding = <String>[
        'MFRG=ZDF',
        'MFRGGZDF=',
        'MFRGG==A',
        '=ME=====',
        '========',
        'MY=====',
        'MY=======',
        'ME=====',
        'MZXW6YQ==',
        'MFRGGZDF====',
      ];
      for (final input in invalidPadding) {
        expect(
          () => Base32.decode(input),
          throwsFormatException,
          reason: 'input: $input',
        );
      }
    });

    test('rejects non-zero trailing bits', () {
      for (final input in <String>['MZ', 'MZXW7', 'MZXW6YR', 'MZXR']) {
        expect(
          () => Base32.decode(input),
          throwsFormatException,
          reason: 'input: $input',
        );
      }
    });

    test('accepts zero trailing bits in unpadded final groups', () {
      expect(utf8.decode(Base32.decode('MY')), 'f');
      expect(utf8.decode(Base32.decode('MZXQ')), 'fo');
      expect(utf8.decode(Base32.decode('MZXW6')), 'foo');
      expect(utf8.decode(Base32.decode('MZXW6YQ')), 'foob');
      expect(utf8.decode(Base32.decode('MZXW6YTBOI')), 'foobar');
    });

    test('error messages never echo the rejected input', () {
      expect(
        () => Base32.decode('MZ'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            isNot(contains('MZ')),
          ),
        ),
      );
      expect(
        () => Base32.decode('MFRG!ZDF'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            isNot(contains('MFRG!ZDF')),
          ),
        ),
      );
    });

    test('enforces the maximum input length', () {
      final maxInput = 'A'.padRight(Base32.maxInputLength, 'A');
      final decoded = Base32.decode(maxInput);
      expect(decoded, hasLength(Base32.maxInputLength * 5 ~/ 8));
      expect(decoded, everyElement(0));

      final tooLong = 'A'.padRight(Base32.maxInputLength + 1, 'A');
      expect(() => Base32.decode(tooLong), throwsFormatException);
    });
  });

  group('Base32.encode', () {
    test('encodes empty input as an empty string', () {
      expect(Base32.encode(const <int>[]), '');
      expect(Base32.encode(const <int>[], padding: true), '');
    });

    test('encodes RFC 4648 vectors without padding by default', () {
      expect(Base32.encode(utf8.encode('f')), 'MY');
      expect(Base32.encode(utf8.encode('fo')), 'MZXQ');
      expect(Base32.encode(utf8.encode('foo')), 'MZXW6');
      expect(Base32.encode(utf8.encode('foob')), 'MZXW6YQ');
      expect(Base32.encode(utf8.encode('fooba')), 'MZXW6YTB');
      expect(Base32.encode(utf8.encode('foobar')), 'MZXW6YTBOI');
    });

    test('encodes RFC 4648 vectors with padding', () {
      expect(Base32.encode(utf8.encode('f'), padding: true), 'MY======');
      expect(Base32.encode(utf8.encode('fo'), padding: true), 'MZXQ====');
      expect(Base32.encode(utf8.encode('foo'), padding: true), 'MZXW6===');
      expect(Base32.encode(utf8.encode('foob'), padding: true), 'MZXW6YQ=');
      expect(Base32.encode(utf8.encode('fooba'), padding: true), 'MZXW6YTB');
      expect(
        Base32.encode(utf8.encode('foobar'), padding: true),
        'MZXW6YTBOI======',
      );
    });

    test('produces uppercase output only', () {
      final encoded = Base32.encode(const <int>[0, 1, 2, 3, 4, 5, 6, 7]);
      expect(encoded, equals(encoded.toUpperCase()));
      expect(RegExp(r'^[A-Z2-7]+$').hasMatch(encoded), isTrue);
    });

    test('round-trips every remainder with and without padding', () {
      for (var length = 1; length <= 64; length++) {
        final bytes = List<int>.generate(
          length,
          (index) => (index * 37 + 11) & 0xFF,
          growable: false,
        );

        final padded = Base32.encode(bytes, padding: true);
        expect(padded.length % 8, 0, reason: 'padded length $length');
        expect(
          Base32.decode(padded),
          equals(bytes),
          reason: 'padded round-trip length $length',
        );

        final unpadded = Base32.encode(bytes);
        expect(
          unpadded.contains('='),
          isFalse,
          reason: 'unpadded must not contain padding, length $length',
        );
        expect(
          Base32.decode(unpadded),
          equals(bytes),
          reason: 'unpadded round-trip length $length',
        );
      }
    });

    test('rejects byte values outside 0..255', () {
      expect(() => Base32.encode(<int>[256]), throwsArgumentError);
      expect(() => Base32.encode(<int>[-1]), throwsArgumentError);
      expect(
        () => Base32.encode(<int>[1, 2, 3, 4, 5, 6, 700]),
        throwsArgumentError,
      );
    });
  });

  group('Base32.normalize', () {
    test('trims, removes separators, uppercases, and strips padding', () {
      expect(Base32.normalize('  mfr-gg zd f  '), 'MFRGGZDF');
      expect(Base32.normalize('mzxw6ytboi======'), 'MZXW6YTBOI');
      expect(Base32.normalize('\tme-fr gg\n'), 'MEFRGG');
    });

    test('does not validate the alphabet', () {
      expect(Base32.normalize('mfrg!zdf'), 'MFRG!ZDF');
      expect(Base32.normalize('mfrg0'), 'MFRG0');
    });

    test('returns an empty string for separator-only input', () {
      expect(Base32.normalize('   '), '');
      expect(Base32.normalize('-----'), '');
      expect(Base32.normalize('======'), '');
    });

    test('leaves interior padding characters in place', () {
      expect(Base32.normalize('ab=cd'), 'AB=CD');
      expect(Base32.normalize('ab=cd=='), 'AB=CD');
    });
  });
}
