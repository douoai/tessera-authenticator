import 'package:tessera_authenticator/core/crypto/base32.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';

/// Parsed `otpauth://totp/...` payload.
///
/// The instance owns [secret]; callers must call [dispose] once the secret is
/// no longer needed. [toString] is deliberately redacted.
final class OtpAuthDetails {
  OtpAuthDetails({
    required this.issuer,
    required this.accountName,
    required this.config,
    required this.secret,
    this.labelIssuer,
  });

  /// Effective issuer: the `issuer` query parameter when present, otherwise
  /// the label prefix.
  final String issuer;

  /// Account name taken from the label (everything after the first `:`).
  final String accountName;

  final OtpConfig config;

  /// Raw secret bytes. The caller owns their lifetime and must call [dispose].
  final SecretBytes secret;

  /// Issuer prefix from the label when it differs from the query issuer.
  final String? labelIssuer;

  /// Whether the label prefix and the `issuer` query parameter disagreed.
  bool get hasIssuerConflict => labelIssuer != null && labelIssuer != issuer;

  /// Zeroizes the underlying secret. Safe to call more than once.
  void dispose() => secret.zeroize();

  @override
  String toString() => 'OtpAuthDetails(redacted)';
}

/// Parser for `otpauth://totp/LABEL?secret=...` URIs.
final class OtpAuthUri {
  const OtpAuthUri._();

  /// Largest accepted raw secret string, in characters.
  static const int maxSecretCharacters = 1024;

  /// Largest accepted issuer or account name, in characters.
  static const int maxLabelCharacters = 256;

  /// Parses [raw] into validated [OtpAuthDetails].
  ///
  /// Throws [InvalidOtpAuthUriException] with a stable [OtpAuthError] reason.
  /// Error messages never include the URI, label, or secret.
  static OtpAuthDetails parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const InvalidOtpAuthUriException(OtpAuthError.malformed);
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      throw const InvalidOtpAuthUriException(OtpAuthError.malformed);
    }
    if (uri.scheme.toLowerCase() != 'otpauth') {
      throw const InvalidOtpAuthUriException(OtpAuthError.unsupportedScheme);
    }
    if (uri.host.toLowerCase() != 'totp') {
      throw const InvalidOtpAuthUriException(OtpAuthError.unsupportedType);
    }

    final Map<String, String> params;
    final List<String> pathSegments;
    try {
      params = uri.queryParameters;
      pathSegments = uri.pathSegments;
    } on FormatException {
      throw const InvalidOtpAuthUriException(OtpAuthError.malformed);
    }

    final rawSecret = params['secret'];
    if (rawSecret == null || rawSecret.trim().isEmpty) {
      throw const InvalidOtpAuthUriException(OtpAuthError.missingSecret);
    }
    if (rawSecret.length > maxSecretCharacters) {
      throw const InvalidOtpAuthUriException(OtpAuthError.secretTooLong);
    }

    final labelSegments = <String>[];
    for (final segment in pathSegments) {
      if (segment.isNotEmpty) {
        labelSegments.add(segment);
      }
    }
    final label = labelSegments.join('/').trim();

    var labelIssuerPrefix = '';
    var accountName = '';
    if (label.isNotEmpty) {
      final separator = label.indexOf(':');
      if (separator < 0) {
        accountName = label;
      } else {
        labelIssuerPrefix = label.substring(0, separator).trim();
        accountName = label.substring(separator + 1).trim();
      }
    }

    final queryIssuer = (params['issuer'] ?? '').trim();
    _validateLabelPart(labelIssuerPrefix);
    _validateLabelPart(accountName);
    _validateLabelPart(queryIssuer);

    final issuer = queryIssuer.isNotEmpty ? queryIssuer : labelIssuerPrefix;
    if (issuer.isEmpty && accountName.isEmpty) {
      throw const InvalidOtpAuthUriException(OtpAuthError.invalidLabel);
    }
    final conflictingIssuer =
        labelIssuerPrefix.isNotEmpty && labelIssuerPrefix != issuer
        ? labelIssuerPrefix
        : null;

    final algorithm = _parseAlgorithm(params['algorithm']);
    final digits = _parseBoundedInt(
      value: params['digits'],
      defaultValue: OtpConfig.defaultDigits,
      min: OtpConfig.minDigits,
      max: OtpConfig.maxDigits,
      error: OtpAuthError.invalidDigits,
    );
    final period = _parseBoundedInt(
      value: params['period'],
      defaultValue: OtpConfig.defaultPeriod,
      min: OtpConfig.minPeriod,
      max: OtpConfig.maxPeriod,
      error: OtpAuthError.invalidPeriod,
    );
    final t0Seconds = _parseBoundedInt(
      value: params['t0'],
      defaultValue: OtpConfig.defaultT0Seconds,
      min: 0,
      max: OtpConfig.maxT0Seconds,
      error: OtpAuthError.invalidT0,
    );

    final SecretBytes secret;
    try {
      secret = SecretBytes(Base32.decode(rawSecret));
    } on FormatException {
      throw const InvalidOtpAuthUriException(OtpAuthError.invalidSecret);
    }

    return OtpAuthDetails(
      issuer: issuer,
      accountName: accountName,
      config: OtpConfig(
        algorithm: algorithm,
        digits: digits,
        period: period,
        t0Seconds: t0Seconds,
      ),
      secret: secret,
      labelIssuer: conflictingIssuer,
    );
  }

  static OtpAlgorithm _parseAlgorithm(String? value) {
    if (value == null) {
      return OtpAlgorithm.sha1;
    }
    final parsed = OtpAlgorithm.tryParse(value.trim());
    if (parsed == null) {
      throw const InvalidOtpAuthUriException(OtpAuthError.invalidAlgorithm);
    }
    return parsed;
  }

  static int _parseBoundedInt({
    required String? value,
    required int defaultValue,
    required int min,
    required int max,
    required OtpAuthError error,
  }) {
    if (value == null) {
      return defaultValue;
    }
    final parsed = _parseUnsignedDecimal(value);
    if (parsed == null || parsed < min || parsed > max) {
      throw InvalidOtpAuthUriException(error);
    }
    return parsed;
  }

  static int? _parseUnsignedDecimal(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    for (var index = 0; index < trimmed.length; index++) {
      final codeUnit = trimmed.codeUnitAt(index);
      if (codeUnit < 0x30 || codeUnit > 0x39) {
        return null;
      }
    }
    return int.tryParse(trimmed);
  }

  static void _validateLabelPart(String value) {
    if (value.isEmpty) {
      return;
    }
    if (value.length > maxLabelCharacters) {
      throw const InvalidOtpAuthUriException(OtpAuthError.labelTooLong);
    }
    for (var index = 0; index < value.length; index++) {
      final codeUnit = value.codeUnitAt(index);
      final isAsciiControl = codeUnit < 0x20 || codeUnit == 0x7F;
      final isC1Control = codeUnit >= 0x80 && codeUnit <= 0x9F;
      if (isAsciiControl || isC1Control) {
        throw const InvalidOtpAuthUriException(OtpAuthError.invalidLabel);
      }
    }
  }
}
