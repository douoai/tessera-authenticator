import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:otp/otp.dart' as otp;
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/services/totp_engine.dart';

const TotpEngine _engine = TotpEngine();
const OtpConfig _defaultConfig = OtpConfig();
const OtpConfig _config8 = OtpConfig(digits: 8);
const OtpConfig _config8Sha256 = OtpConfig(
  algorithm: OtpAlgorithm.sha256,
  digits: 8,
);
const OtpConfig _config8Sha512 = OtpConfig(
  algorithm: OtpAlgorithm.sha512,
  digits: 8,
);

const String _sha1Seed = '12345678901234567890';
const String _sha256Seed = '12345678901234567890123456789012';
const String _sha512Seed =
    '1234567890123456789012345678901234567890123456789012345678901234';

const List<(int, String, String, String)> _rfc6238Vectors =
    <(int, String, String, String)>[
      (59, '94287082', '46119246', '90693936'),
      (1111111109, '07081804', '68084774', '25091201'),
      (1111111111, '14050471', '67062674', '99943326'),
      (1234567890, '89005924', '91819424', '93441116'),
      (2000000000, '69279037', '90698825', '38618901'),
      (20000000000, '65353130', '77737706', '47863826'),
    ];

const List<(int, String)> _rfc6238Sha1SixDigitVectors = <(int, String)>[
  (59, '287082'),
  (1111111109, '081804'),
  (1111111111, '050471'),
  (1234567890, '005924'),
  (2000000000, '279037'),
  (20000000000, '353130'),
];

const List<(int, String)> _rfc4226Vectors = <(int, String)>[
  (0, '755224'),
  (1, '287082'),
  (2, '359152'),
  (3, '969429'),
  (4, '338314'),
  (5, '254676'),
  (6, '287922'),
  (7, '162583'),
  (8, '399871'),
  (9, '520489'),
];

SecretBytes _asciiSecret(String value) => SecretBytes(ascii.encode(value));

DateTime _at(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

DateTime _atMilliseconds(int milliseconds) =>
    DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);

void main() {
  group('RFC 6238 Appendix B vectors', () {
    for (final (time, sha1Code, sha256Code, sha512Code) in _rfc6238Vectors) {
      test('8-digit code at t=$time', () {
        final sha1Secret = _asciiSecret(_sha1Seed);
        final sha256Secret = _asciiSecret(_sha256Seed);
        final sha512Secret = _asciiSecret(_sha512Seed);
        addTearDown(sha1Secret.zeroize);
        addTearDown(sha256Secret.zeroize);
        addTearDown(sha512Secret.zeroize);

        final utcTime = _at(time);
        expect(
          _engine.generateCode(
            secret: sha1Secret,
            config: _config8,
            utcTime: utcTime,
          ),
          sha1Code,
        );
        expect(
          _engine.generateCode(
            secret: sha256Secret,
            config: _config8Sha256,
            utcTime: utcTime,
          ),
          sha256Code,
        );
        expect(
          _engine.generateCode(
            secret: sha512Secret,
            config: _config8Sha512,
            utcTime: utcTime,
          ),
          sha512Code,
        );
      });
    }

    for (final (time, expected) in _rfc6238Sha1SixDigitVectors) {
      test('6-digit SHA1 code at t=$time', () {
        final secret = _asciiSecret(_sha1Seed);
        addTearDown(secret.zeroize);
        expect(
          _engine.generateCode(
            secret: secret,
            config: _defaultConfig,
            utcTime: _at(time),
          ),
          expected,
        );
      });
    }
  });

  group('RFC 4226 Appendix D vectors', () {
    for (final (counter, expected) in _rfc4226Vectors) {
      test('counter $counter', () {
        final secret = _asciiSecret(_sha1Seed);
        addTearDown(secret.zeroize);
        expect(
          _engine.generateCodeForCounter(
            secret: secret,
            config: _defaultConfig,
            counter: counter,
          ),
          expected,
        );
      });
    }
  });

  group('code formatting', () {
    test('preserves leading zeroes', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      expect(
        _engine.generateCode(
          secret: secret,
          config: _defaultConfig,
          utcTime: _at(1234567890),
        ),
        '005924',
      );
    });

    test('7-digit codes are the low seven digits of 8-digit codes', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      const config7 = OtpConfig(digits: 7);
      for (var counter = 0; counter < 20; counter++) {
        final eight = _engine.generateCodeForCounter(
          secret: secret,
          config: _config8,
          counter: counter,
        );
        final seven = _engine.generateCodeForCounter(
          secret: secret,
          config: config7,
          counter: counter,
        );
        expect(seven, eight.substring(1), reason: 'counter $counter');
        expect(seven, hasLength(7), reason: 'counter $counter');
      }
    });

    test('encodes the counter as 8 bytes big-endian', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      expect(
        _engine.generateCodeForCounter(
          secret: secret,
          config: _defaultConfig,
          counter: 0x100000000,
        ),
        '999456',
      );
      expect(
        _engine.generateCodeForCounter(
          secret: secret,
          config: _config8,
          counter: 0x100000000,
        ),
        '55999456',
      );
      expect(
        _engine.generateCodeForCounter(
          secret: secret,
          config: _config8,
          counter: 0x0102030405060708,
        ),
        '81292799',
      );
      expect(
        _engine.generateCodeForCounter(
          secret: secret,
          config: _config8,
          counter: 0x100000000,
        ),
        isNot(
          _engine.generateCodeForCounter(
            secret: secret,
            config: _config8,
            counter: 0,
          ),
        ),
      );
    });
  });

  group('time stepping', () {
    test('uses the default 30 second period', () {
      expect(_engine.counterAt(config: _defaultConfig, utcTime: _at(0)), 0);
      expect(_engine.counterAt(config: _defaultConfig, utcTime: _at(29)), 0);
      expect(_engine.counterAt(config: _defaultConfig, utcTime: _at(30)), 1);
      expect(_engine.counterAt(config: _defaultConfig, utcTime: _at(59)), 1);
      expect(_engine.counterAt(config: _defaultConfig, utcTime: _at(60)), 2);
    });

    test('honors a custom period', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      const config = OtpConfig(period: 60);

      expect(_engine.counterAt(config: config, utcTime: _at(0)), 0);
      expect(_engine.counterAt(config: config, utcTime: _at(59)), 0);
      expect(_engine.counterAt(config: config, utcTime: _at(60)), 1);
      expect(_engine.counterAt(config: config, utcTime: _at(119)), 1);
      expect(_engine.counterAt(config: config, utcTime: _at(120)), 2);

      expect(_engine.secondsRemaining(config: config, utcTime: _at(59)), 1);
      expect(_engine.secondsRemaining(config: config, utcTime: _at(60)), 60);
      expect(_engine.remainingFraction(config: config, utcTime: _at(60)), 1.0);
      expect(
        _engine.remainingFraction(config: config, utcTime: _at(90)),
        closeTo(0.5, 1e-12),
      );

      expect(
        _engine.generateCode(secret: secret, config: config, utcTime: _at(60)),
        _engine.generateCodeForCounter(
          secret: secret,
          config: config,
          counter: 1,
        ),
      );
    });

    test('honors a custom T0', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      const config = OtpConfig(t0Seconds: 100);

      expect(_engine.counterAt(config: config, utcTime: _at(100)), 0);
      expect(_engine.counterAt(config: config, utcTime: _at(129)), 0);
      expect(_engine.counterAt(config: config, utcTime: _at(130)), 1);
      expect(_engine.counterAt(config: config, utcTime: _at(159)), 1);
      expect(_engine.counterAt(config: config, utcTime: _at(160)), 2);

      expect(_engine.secondsRemaining(config: config, utcTime: _at(100)), 30);
      expect(_engine.secondsRemaining(config: config, utcTime: _at(129)), 1);
      expect(_engine.secondsRemaining(config: config, utcTime: _at(130)), 30);

      expect(
        _engine.generateCode(secret: secret, config: config, utcTime: _at(100)),
        _engine.generateCodeForCounter(
          secret: secret,
          config: config,
          counter: 0,
        ),
      );
    });

    test('rejects times before T0', () {
      const config = OtpConfig(t0Seconds: 100);
      final before = _atMilliseconds(99999);
      expect(
        () => _engine.counterAt(config: config, utcTime: before),
        throwsArgumentError,
      );
      expect(
        () => _engine.secondsRemaining(config: config, utcTime: before),
        throwsArgumentError,
      );
      expect(
        () => _engine.remainingFraction(config: config, utcTime: before),
        throwsArgumentError,
      );
      expect(
        () => _engine.generateCode(
          secret: _asciiSecret(_sha1Seed),
          config: config,
          utcTime: before,
        ),
        throwsArgumentError,
      );
    });

    test('handles exact step boundaries and sub-second precision', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);

      expect(
        _engine.counterAt(
          config: _defaultConfig,
          utcTime: _atMilliseconds(29999),
        ),
        0,
      );
      expect(
        _engine.counterAt(
          config: _defaultConfig,
          utcTime: _atMilliseconds(30000),
        ),
        1,
      );
      expect(
        _engine.counterAt(
          config: _defaultConfig,
          utcTime: _atMilliseconds(59999),
        ),
        1,
      );
      expect(
        _engine.counterAt(
          config: _defaultConfig,
          utcTime: _atMilliseconds(60000),
        ),
        2,
      );

      expect(
        _engine.secondsRemaining(
          config: _defaultConfig,
          utcTime: _atMilliseconds(29999),
        ),
        1,
      );
      expect(
        _engine.secondsRemaining(
          config: _defaultConfig,
          utcTime: _atMilliseconds(30000),
        ),
        30,
      );
      expect(
        _engine.secondsRemaining(
          config: _defaultConfig,
          utcTime: _atMilliseconds(59999),
        ),
        1,
      );
      expect(
        _engine.secondsRemaining(
          config: _defaultConfig,
          utcTime: _atMilliseconds(60000),
        ),
        30,
      );

      expect(
        _engine.remainingFraction(
          config: _defaultConfig,
          utcTime: _atMilliseconds(30000),
        ),
        1.0,
      );
      expect(
        _engine.remainingFraction(
          config: _defaultConfig,
          utcTime: _atMilliseconds(29999),
        ),
        closeTo(1 / 30000, 1e-12),
      );
      expect(
        _engine.remainingFraction(
          config: _defaultConfig,
          utcTime: _atMilliseconds(45000),
        ),
        closeTo(0.5, 1e-12),
      );

      expect(
        _engine.generateCode(
          secret: secret,
          config: _defaultConfig,
          utcTime: _atMilliseconds(59999),
        ),
        isNot(
          _engine.generateCode(
            secret: secret,
            config: _defaultConfig,
            utcTime: _atMilliseconds(60000),
          ),
        ),
      );
    });

    test('secondsRemaining and remainingFraction stay within range', () {
      for (var milliseconds = 0; milliseconds < 60000; milliseconds += 97) {
        final utcTime = _atMilliseconds(milliseconds);
        expect(
          _engine.secondsRemaining(config: _defaultConfig, utcTime: utcTime),
          inInclusiveRange(1, 30),
          reason: 'milliseconds=$milliseconds',
        );
        final fraction = _engine.remainingFraction(
          config: _defaultConfig,
          utcTime: utcTime,
        );
        expect(
          fraction,
          greaterThan(0.0),
          reason: 'milliseconds=$milliseconds',
        );
        expect(
          fraction,
          lessThanOrEqualTo(1.0),
          reason: 'milliseconds=$milliseconds',
        );
      }
    });

    test('is independent of the DateTime zone', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      final utc = DateTime.utc(2023, 11, 14, 22, 13, 20);
      final local = utc.toLocal();
      expect(local.isUtc, isFalse);
      expect(
        _engine.generateCode(
          secret: secret,
          config: _defaultConfig,
          utcTime: local,
        ),
        _engine.generateCode(
          secret: secret,
          config: _defaultConfig,
          utcTime: utc,
        ),
      );
    });
  });

  group('input validation', () {
    test('rejects negative counters', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      expect(
        () => _engine.generateCodeForCounter(
          secret: secret,
          config: _defaultConfig,
          counter: -1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid configurations', () {
      final secret = _asciiSecret(_sha1Seed);
      addTearDown(secret.zeroize);
      expect(
        () => _engine.generateCodeForCounter(
          secret: secret,
          config: const OtpConfig(digits: 5),
          counter: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => _engine.generateCodeForCounter(
          secret: secret,
          config: const OtpConfig(digits: 9),
          counter: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => _engine.generateCodeForCounter(
          secret: secret,
          config: const OtpConfig(period: 0),
          counter: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => _engine.counterAt(
          config: const OtpConfig(period: 301),
          utcTime: _at(0),
        ),
        throwsArgumentError,
      );
      expect(
        () => _engine.secondsRemaining(
          config: const OtpConfig(t0Seconds: -1),
          utcTime: _at(0),
        ),
        throwsArgumentError,
      );
      expect(
        () => _engine.remainingFraction(
          config: const OtpConfig(t0Seconds: OtpConfig.maxT0Seconds + 1),
          utcTime: _at(0),
        ),
        throwsArgumentError,
      );
    });

    test('throws StateError for a zeroized secret', () {
      final secret = SecretBytes(const <int>[1, 2, 3, 4]);
      secret.zeroize();
      expect(
        () => _engine.generateCodeForCounter(
          secret: secret,
          config: _defaultConfig,
          counter: 0,
        ),
        throwsStateError,
      );
      expect(
        () => _engine.generateCode(
          secret: secret,
          config: _defaultConfig,
          utcTime: _at(0),
        ),
        throwsStateError,
      );
    });

    test('empty secret cannot be used', () {
      SecretBytes? maybeEmpty;
      try {
        maybeEmpty = SecretBytes(const <int>[]);
      } on AssertionError {
        maybeEmpty = null;
      }
      final empty = maybeEmpty;
      if (empty == null) {
        return;
      }
      expect(
        () => _engine.generateCodeForCounter(
          secret: empty,
          config: _defaultConfig,
          counter: 0,
        ),
        throwsStateError,
      );
    });
  });

  group('OtpConfig', () {
    test('defaults match TOTP defaults', () {
      expect(_defaultConfig.algorithm, OtpAlgorithm.sha1);
      expect(_defaultConfig.digits, 6);
      expect(_defaultConfig.period, 30);
      expect(_defaultConfig.t0Seconds, 0);
      expect(_defaultConfig.isValid, isTrue);
    });

    test('validated accepts the supported boundaries', () {
      expect(
        OtpConfig.validated(digits: 6, period: 1, t0Seconds: 0).isValid,
        isTrue,
      );
      expect(
        OtpConfig.validated(
          digits: 8,
          period: 300,
          t0Seconds: OtpConfig.maxT0Seconds,
        ).isValid,
        isTrue,
      );
      expect(
        OtpConfig.validated(
          algorithm: OtpAlgorithm.sha512,
          digits: 7,
          period: 60,
          t0Seconds: 100,
        ),
        const OtpConfig(
          algorithm: OtpAlgorithm.sha512,
          digits: 7,
          period: 60,
          t0Seconds: 100,
        ),
      );
    });

    test('validated rejects unsupported values', () {
      expect(() => OtpConfig.validated(digits: 5), throwsArgumentError);
      expect(() => OtpConfig.validated(digits: 9), throwsArgumentError);
      expect(() => OtpConfig.validated(period: 0), throwsArgumentError);
      expect(() => OtpConfig.validated(period: 301), throwsArgumentError);
      expect(() => OtpConfig.validated(t0Seconds: -1), throwsArgumentError);
      expect(
        () => OtpConfig.validated(t0Seconds: OtpConfig.maxT0Seconds + 1),
        throwsArgumentError,
      );
    });

    test('isValid reports raw constructor values', () {
      expect(const OtpConfig(digits: 9).isValid, isFalse);
      expect(const OtpConfig(period: 0).isValid, isFalse);
      expect(const OtpConfig(t0Seconds: -1).isValid, isFalse);
      expect(
        const OtpConfig(t0Seconds: OtpConfig.maxT0Seconds + 1).isValid,
        isFalse,
      );
    });

    test('copyWith replaces only the requested fields', () {
      final copied = _defaultConfig.copyWith(
        algorithm: OtpAlgorithm.sha256,
        digits: 8,
      );
      expect(copied.algorithm, OtpAlgorithm.sha256);
      expect(copied.digits, 8);
      expect(copied.period, 30);
      expect(copied.t0Seconds, 0);
      expect(copied, isNot(_defaultConfig));
    });

    test('has value equality', () {
      expect(const OtpConfig(digits: 8), const OtpConfig(digits: 8));
      expect(
        const OtpConfig(digits: 8).hashCode,
        const OtpConfig(digits: 8).hashCode,
      );
      expect(const OtpConfig(digits: 8), isNot(const OtpConfig(digits: 6)));
    });
  });

  group('OtpAlgorithm', () {
    test('exposes canonical otpauth names', () {
      expect(OtpAlgorithm.sha1.otpauthName, 'SHA1');
      expect(OtpAlgorithm.sha256.otpauthName, 'SHA256');
      expect(OtpAlgorithm.sha512.otpauthName, 'SHA512');
    });

    test('tryParse is case-insensitive and tolerates an optional hyphen', () {
      for (final value in <String>['sha1', 'SHA1', 'Sha1', 'sha-1', 'SHA-1']) {
        expect(OtpAlgorithm.tryParse(value), OtpAlgorithm.sha1, reason: value);
      }
      for (final value in <String>['sha256', 'SHA256', 'sha-256', 'SHA-256']) {
        expect(
          OtpAlgorithm.tryParse(value),
          OtpAlgorithm.sha256,
          reason: value,
        );
      }
      for (final value in <String>['sha512', 'SHA512', 'sha-512', 'SHA-512']) {
        expect(
          OtpAlgorithm.tryParse(value),
          OtpAlgorithm.sha512,
          reason: value,
        );
      }
    });

    test('tryParse rejects unknown values', () {
      const unknown = <String>[
        '',
        'sha',
        'sha0',
        'md5',
        'sha 1',
        'sha--1',
        'S-H-A-1',
        'sha1024',
        'sha256x',
      ];
      for (final value in unknown) {
        expect(OtpAlgorithm.tryParse(value), isNull, reason: value);
      }
    });
  });

  group('differential against package:otp', () {
    const timestamps = <int>[
      0,
      59000,
      1111111109000,
      1111111111000,
      1234567890000,
      2000000000000,
      20000000000000,
    ];
    const algorithms = <(String, otp.Algorithm, OtpAlgorithm)>[
      (_sha1Seed, otp.Algorithm.SHA1, OtpAlgorithm.sha1),
      (_sha256Seed, otp.Algorithm.SHA256, OtpAlgorithm.sha256),
      (_sha512Seed, otp.Algorithm.SHA512, OtpAlgorithm.sha512),
    ];
    const digitsOptions = <int>[6, 8];

    for (final (seed, referenceAlgorithm, algorithm) in algorithms) {
      for (final timestamp in timestamps) {
        for (final digits in digitsOptions) {
          test('${algorithm.otpauthName} $digits digits at $timestamp ms', () {
            final secret = _asciiSecret(seed);
            addTearDown(secret.zeroize);

            final expected = otp.OTP.generateTOTPCodeString(
              seed,
              timestamp,
              length: digits,
              interval: 30,
              algorithm: referenceAlgorithm,
            );
            final actual = _engine.generateCode(
              secret: secret,
              config: OtpConfig(algorithm: algorithm, digits: digits),
              utcTime: _atMilliseconds(timestamp),
            );
            expect(actual, expected);
          });
        }
      }
    }
  });
}
