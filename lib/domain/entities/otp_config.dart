import 'package:equatable/equatable.dart';

/// Hash algorithm used to derive TOTP codes.
enum OtpAlgorithm {
  sha1('SHA1'),
  sha256('SHA256'),
  sha512('SHA512');

  const OtpAlgorithm(this.otpauthName);

  /// Canonical value used by `otpauth://` URIs.
  final String otpauthName;

  /// Parses an `otpauth` algorithm value.
  ///
  /// Matching is case-insensitive and tolerates an optional hyphen after
  /// `SHA` (`SHA-1`, `sha-256`, ...). Any other value returns `null`.
  static OtpAlgorithm? tryParse(String value) {
    return switch (value.toLowerCase()) {
      'sha1' || 'sha-1' => OtpAlgorithm.sha1,
      'sha256' || 'sha-256' => OtpAlgorithm.sha256,
      'sha512' || 'sha-512' => OtpAlgorithm.sha512,
      _ => null,
    };
  }
}

/// Immutable TOTP parameters for one account.
///
/// The default constructor accepts any values so that persisted records can be
/// inspected, but [isValid] reports whether the values fit the supported
/// ranges. Use [OtpConfig.validated] when constructing new configurations from
/// untrusted input.
final class OtpConfig extends Equatable {
  const OtpConfig({
    this.algorithm = OtpAlgorithm.sha1,
    this.digits = defaultDigits,
    this.period = defaultPeriod,
    this.t0Seconds = defaultT0Seconds,
  });

  /// Creates a configuration, rejecting unsupported values.
  ///
  /// Throws [ArgumentError] when [digits], [period], or [t0Seconds] fall
  /// outside their supported ranges. Messages never contain secret material.
  factory OtpConfig.validated({
    OtpAlgorithm algorithm = OtpAlgorithm.sha1,
    int digits = defaultDigits,
    int period = defaultPeriod,
    int t0Seconds = defaultT0Seconds,
  }) {
    if (digits < minDigits || digits > maxDigits) {
      throw ArgumentError('digits must be between $minDigits and $maxDigits');
    }
    if (period < minPeriod || period > maxPeriod) {
      throw ArgumentError('period must be between $minPeriod and $maxPeriod');
    }
    if (t0Seconds < 0 || t0Seconds > maxT0Seconds) {
      throw ArgumentError('t0Seconds must be between 0 and $maxT0Seconds');
    }
    return OtpConfig(
      algorithm: algorithm,
      digits: digits,
      period: period,
      t0Seconds: t0Seconds,
    );
  }

  static const int minDigits = 6;
  static const int maxDigits = 8;
  static const int minPeriod = 1;
  static const int maxPeriod = 300;
  static const int defaultDigits = 6;
  static const int defaultPeriod = 30;
  static const int defaultT0Seconds = 0;

  /// 2100-01-01T00:00:00Z, the largest accepted `T0`.
  static const int maxT0Seconds = 4102444800;

  final OtpAlgorithm algorithm;

  /// Number of decimal digits in a generated code (6..8).
  final int digits;

  /// Length of one time step in seconds (1..300).
  final int period;

  /// Unix epoch offset of the first time step, in seconds.
  final int t0Seconds;

  /// Whether every field is within its supported range.
  bool get isValid =>
      digits >= minDigits &&
      digits <= maxDigits &&
      period >= minPeriod &&
      period <= maxPeriod &&
      t0Seconds >= 0 &&
      t0Seconds <= maxT0Seconds;

  OtpConfig copyWith({
    OtpAlgorithm? algorithm,
    int? digits,
    int? period,
    int? t0Seconds,
  }) {
    return OtpConfig(
      algorithm: algorithm ?? this.algorithm,
      digits: digits ?? this.digits,
      period: period ?? this.period,
      t0Seconds: t0Seconds ?? this.t0Seconds,
    );
  }

  @override
  List<Object> get props => <Object>[algorithm, digits, period, t0Seconds];
}
