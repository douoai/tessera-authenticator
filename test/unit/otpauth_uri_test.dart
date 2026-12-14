import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/value_objects/otpauth_uri.dart';

const String _secret = 'JBSWY3DPEHPK3PXP';
const List<int> _secretBytes = <int>[
  72,
  101,
  108,
  108,
  111,
  33,
  222,
  173,
  190,
  239,
];

String _uri(String label, [String extra = '']) =>
    'otpauth://totp/$label?secret=$_secret$extra';

OtpAuthDetails _parse(String raw) {
  final details = OtpAuthUri.parse(raw);
  addTearDown(details.dispose);
  return details;
}

Matcher _rejectsWith(OtpAuthError reason) => throwsA(
  isA<InvalidOtpAuthUriException>().having(
    (error) => error.reason,
    'reason',
    reason,
  ),
);

void _expectRejected(String raw, OtpAuthError reason) {
  expect(() => OtpAuthUri.parse(raw), _rejectsWith(reason));
}

void main() {
  group('valid URIs', () {
    test('parses a minimal URI with defaults', () {
      final details = _parse(_uri('Example'));
      expect(details.issuer, '');
      expect(details.accountName, 'Example');
      expect(details.labelIssuer, isNull);
      expect(details.hasIssuerConflict, isFalse);
      expect(details.config, const OtpConfig());
      expect(details.secret.length, 10);

      final bytes = details.secret.copy();
      addTearDown(() => bytes.fillRange(0, bytes.length, 0));
      expect(bytes, equals(_secretBytes));
    });

    test('splits the issuer from the label', () {
      final details = _parse(_uri('Acme%20Corp:alice%40example.com'));
      expect(details.issuer, 'Acme Corp');
      expect(details.accountName, 'alice@example.com');
      expect(details.labelIssuer, isNull);
      expect(details.hasIssuerConflict, isFalse);
    });

    test('prefers the issuer query parameter over the label prefix', () {
      final details = _parse(
        _uri('LabelIssuer:account', '&issuer=Query%20Issuer'),
      );
      expect(details.issuer, 'Query Issuer');
      expect(details.accountName, 'account');
      expect(details.labelIssuer, 'LabelIssuer');
      expect(details.hasIssuerConflict, isTrue);
    });

    test('does not record a conflict when both issuers agree', () {
      final details = _parse(_uri('Acme:alice', '&issuer=Acme'));
      expect(details.issuer, 'Acme');
      expect(details.accountName, 'alice');
      expect(details.labelIssuer, isNull);
      expect(details.hasIssuerConflict, isFalse);
    });

    test('uses the query issuer when the label has no prefix', () {
      final details = _parse(_uri('alice', '&issuer=Acme'));
      expect(details.issuer, 'Acme');
      expect(details.accountName, 'alice');
      expect(details.labelIssuer, isNull);
      expect(details.hasIssuerConflict, isFalse);
    });

    test('allows an empty account name when an issuer is present', () {
      final details = _parse('otpauth://totp/?secret=$_secret&issuer=Acme');
      expect(details.issuer, 'Acme');
      expect(details.accountName, '');
      expect(details.labelIssuer, isNull);
    });

    test('decodes percent-encoded unicode and spaces', () {
      final details = _parse(_uri('%E4%BA%9A%E6%B4%B2%3Aalice%20smith'));
      expect(details.issuer, '\u4e9a\u6d32');
      expect(details.accountName, 'alice smith');
    });

    test('trims whitespace around label parts', () {
      final details = _parse(_uri('%20Acme%20%3A%20alice%20'));
      expect(details.issuer, 'Acme');
      expect(details.accountName, 'alice');
    });

    test('accepts a lowercase scheme and host', () {
      final details = _parse('OTPAUTH://TOTP/Example?secret=$_secret');
      expect(details.accountName, 'Example');
    });

    const algorithmCases = <(String, OtpAlgorithm)>[
      ('SHA1', OtpAlgorithm.sha1),
      ('sha1', OtpAlgorithm.sha1),
      ('SHA-1', OtpAlgorithm.sha1),
      ('sha256', OtpAlgorithm.sha256),
      ('SHA-256', OtpAlgorithm.sha256),
      ('SHA512', OtpAlgorithm.sha512),
      ('sha-512', OtpAlgorithm.sha512),
    ];

    for (final (value, algorithm) in algorithmCases) {
      test('accepts algorithm $value', () {
        final details = _parse(_uri('Example', '&algorithm=$value'));
        expect(details.config.algorithm, algorithm);
        expect(details.config.isValid, isTrue);
      });
    }

    test('accepts every supported digit count', () {
      for (final digits in <int>[6, 7, 8]) {
        final details = _parse(_uri('Example', '&digits=$digits'));
        expect(details.config.digits, digits);
      }
    });

    test('accepts period boundaries', () {
      for (final period in <int>[1, 30, 300]) {
        final details = _parse(_uri('Example', '&period=$period'));
        expect(details.config.period, period);
      }
    });

    test('accepts T0 boundaries', () {
      for (final t0 in <int>[0, 100, OtpConfig.maxT0Seconds]) {
        final details = _parse(_uri('Example', '&t0=$t0'));
        expect(details.config.t0Seconds, t0);
      }
    });

    test('combines non-default parameters', () {
      final details = _parse(
        _uri('Example', '&algorithm=SHA256&digits=8&period=60&t0=100'),
      );
      expect(
        details.config,
        const OtpConfig(
          algorithm: OtpAlgorithm.sha256,
          digits: 8,
          period: 60,
          t0Seconds: 100,
        ),
      );
    });

    test('ignores unknown query parameters', () {
      final details = _parse(
        _uri(
          'Example',
          '&image=https%3A%2F%2Fexample.com%2Ficon.png&foo=bar&digits=8',
        ),
      );
      expect(details.accountName, 'Example');
      expect(details.config.digits, 8);
    });

    test('splits the label at the first colon only', () {
      final details = _parse(_uri('A:B:C'));
      expect(details.issuer, 'A');
      expect(details.accountName, 'B:C');
    });

    test('handles an encoded colon separator', () {
      final details = _parse(_uri('Acme%3Aalice'));
      expect(details.issuer, 'Acme');
      expect(details.accountName, 'alice');
    });

    test('handles an encoded colon inside the account name', () {
      final details = _parse(_uri('Issuer:user%3Aname'));
      expect(details.issuer, 'Issuer');
      expect(details.accountName, 'user:name');
    });

    test('ignores a trailing slash in the label path', () {
      final details = _parse(_uri('Acme:alice/'));
      expect(details.issuer, 'Acme');
      expect(details.accountName, 'alice');
    });

    test('accepts a label of exactly 256 characters', () {
      final label = 'A'.padRight(OtpAuthUri.maxLabelCharacters, 'A');
      final details = _parse(_uri(label));
      expect(details.accountName, label);
      expect(details.accountName.length, OtpAuthUri.maxLabelCharacters);
    });

    test('accepts a secret of exactly 1024 characters', () {
      final longSecret = 'A'.padRight(OtpAuthUri.maxSecretCharacters, 'A');
      final details = _parse('otpauth://totp/Example?secret=$longSecret');
      expect(details.secret.length, 640);
    });

    test('does not reveal fields through toString', () {
      final details = _parse(
        _uri('SecretAccountName', '&issuer=SecretIssuerName'),
      );
      expect(details.toString(), isNot(contains('SecretAccountName')));
      expect(details.toString(), isNot(contains('SecretIssuerName')));
      expect(details.toString(), isNot(contains(_secret)));
    });

    test('dispose zeroizes the secret and is idempotent', () {
      final details = OtpAuthUri.parse(_uri('Example'));
      expect(details.secret.isZeroized, isFalse);
      details.dispose();
      expect(details.secret.isZeroized, isTrue);
      expect(details.secret.copy, throwsStateError);
      details.dispose();
    });
  });

  group('rejected URIs', () {
    test('rejects empty and unresolvable input as malformed', () {
      _expectRejected('', OtpAuthError.malformed);
      _expectRejected('   ', OtpAuthError.malformed);
      _expectRejected(
        'otpauth://totp:notaport/Example?secret=$_secret',
        OtpAuthError.malformed,
      );
    });

    test('wraps malformed query escapes in a typed exception', () {
      expect(
        () => OtpAuthUri.parse('otpauth://totp/Example?secret=%ZZ'),
        throwsA(isA<InvalidOtpAuthUriException>()),
      );
    });

    test('rejects non-otpauth schemes', () {
      _expectRejected(
        'https://totp/Example?secret=$_secret',
        OtpAuthError.unsupportedScheme,
      );
      _expectRejected(
        'otpauthx://totp/Example?secret=$_secret',
        OtpAuthError.unsupportedScheme,
      );
      _expectRejected(
        'ftp://totp/Example?secret=$_secret',
        OtpAuthError.unsupportedScheme,
      );
    });

    test('rejects non-TOTP types', () {
      _expectRejected(
        'otpauth://hotp/Example?secret=$_secret&counter=0',
        OtpAuthError.unsupportedType,
      );
      _expectRejected(
        'otpauth://steam/Example?secret=$_secret',
        OtpAuthError.unsupportedType,
      );
      _expectRejected(
        'otpauth:/totp/Example?secret=$_secret',
        OtpAuthError.unsupportedType,
      );
    });

    test('rejects missing or empty secrets', () {
      _expectRejected('otpauth://totp/Example', OtpAuthError.missingSecret);
      _expectRejected(
        'otpauth://totp/Example?issuer=Acme',
        OtpAuthError.missingSecret,
      );
      _expectRejected(
        'otpauth://totp/Example?secret=',
        OtpAuthError.missingSecret,
      );
      _expectRejected(
        'otpauth://totp/Example?secret=%20%20',
        OtpAuthError.missingSecret,
      );
    });

    test('rejects secrets that are not valid base32', () {
      _expectRejected(
        'otpauth://totp/Example?secret=MZ',
        OtpAuthError.invalidSecret,
      );
      _expectRejected(
        'otpauth://totp/Example?secret=!!!!',
        OtpAuthError.invalidSecret,
      );
      _expectRejected(
        'otpauth://totp/Example?secret=ABC',
        OtpAuthError.invalidSecret,
      );
    });

    test('rejects secrets longer than 1024 characters', () {
      final longSecret = 'A'.padRight(OtpAuthUri.maxSecretCharacters + 1, 'A');
      _expectRejected(
        'otpauth://totp/Example?secret=$longSecret',
        OtpAuthError.secretTooLong,
      );
    });

    test('rejects unknown algorithms', () {
      for (final value in <String>['MD5', 'SHA3', 'SHA%20256', '']) {
        _expectRejected(
          _uri('Example', '&algorithm=$value'),
          OtpAuthError.invalidAlgorithm,
        );
      }
    });

    test('rejects digits outside 6..8', () {
      for (final value in <String>['5', '9', '0', 'abc', '']) {
        _expectRejected(
          _uri('Example', '&digits=$value'),
          OtpAuthError.invalidDigits,
        );
      }
    });

    test('rejects periods outside 1..300', () {
      for (final value in <String>['0', '301', '-1', 'abc', '']) {
        _expectRejected(
          _uri('Example', '&period=$value'),
          OtpAuthError.invalidPeriod,
        );
      }
    });

    test('rejects T0 outside 0..4102444800', () {
      for (final value in <String>['-1', '4102444801', 'abc', '']) {
        _expectRejected(_uri('Example', '&t0=$value'), OtpAuthError.invalidT0);
      }
    });

    test('rejects empty labels when no issuer is present', () {
      _expectRejected(
        'otpauth://totp/?secret=$_secret',
        OtpAuthError.invalidLabel,
      );
      _expectRejected(
        'otpauth://totp/:?secret=$_secret',
        OtpAuthError.invalidLabel,
      );
      _expectRejected(
        'otpauth://totp/%20%20?secret=$_secret',
        OtpAuthError.invalidLabel,
      );
    });

    test('rejects control characters in the label', () {
      for (final value in <String>[
        'Bad%0AName',
        'Bad%00Name',
        'Bad%7FName',
        'Bad%C2%85Name',
      ]) {
        _expectRejected(_uri(value), OtpAuthError.invalidLabel);
      }
    });

    test('rejects control characters in the issuer query parameter', () {
      for (final value in <String>['Bad%0AIssuer', 'Bad%00Issuer']) {
        _expectRejected(
          _uri('Example', '&issuer=$value'),
          OtpAuthError.invalidLabel,
        );
      }
    });

    test('rejects labels longer than 256 characters', () {
      final longAccount = 'A'.padRight(OtpAuthUri.maxLabelCharacters + 1, 'A');
      _expectRejected(_uri(longAccount), OtpAuthError.labelTooLong);

      final longIssuer = 'B'.padRight(OtpAuthUri.maxLabelCharacters + 1, 'B');
      _expectRejected(_uri('$longIssuer:alice'), OtpAuthError.labelTooLong);

      final longQueryIssuer = 'C'.padRight(
        OtpAuthUri.maxLabelCharacters + 1,
        'C',
      );
      _expectRejected(
        _uri('Example', '&issuer=$longQueryIssuer'),
        OtpAuthError.labelTooLong,
      );
    });
  });
}
