import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';

/// RFC 4226 / RFC 6238 one-time-password engine.
///
/// All time math is derived from [DateTime.millisecondsSinceEpoch], so the
/// caller's local timezone never affects the generated code. The engine is
/// stateless and safe to share.
final class TotpEngine {
  const TotpEngine();

  /// Generates a TOTP code for [utcTime].
  ///
  /// Throws [ArgumentError] when [utcTime] precedes the configured `T0`,
  /// [StateError] when [secret] is empty or zeroized.
  String generateCode({
    required SecretBytes secret,
    required OtpConfig config,
    required DateTime utcTime,
  }) {
    final counter = counterAt(config: config, utcTime: utcTime);
    return generateCodeForCounter(
      secret: secret,
      config: config,
      counter: counter,
    );
  }

  /// Generates an HOTP-style code for [counter] (RFC 4226).
  ///
  /// The counter is encoded as an unsigned 8-byte big-endian value, followed by
  /// RFC 4226 dynamic truncation and a modulo `10^digits` reduction. Leading
  /// zeroes are preserved.
  String generateCodeForCounter({
    required SecretBytes secret,
    required OtpConfig config,
    required int counter,
  }) {
    _validateConfig(config);
    if (counter < 0) {
      throw ArgumentError('counter must not be negative');
    }

    final key = _liveSecretView(secret);
    final message = _counterBytes(counter);
    final digest = Hmac(_hashFor(config.algorithm), key).convert(message).bytes;
    final offset = digest[digest.length - 1] & 0x0F;
    final binary =
        ((digest[offset] & 0x7F) << 24) |
        ((digest[offset + 1] & 0xFF) << 16) |
        ((digest[offset + 2] & 0xFF) << 8) |
        (digest[offset + 3] & 0xFF);
    final code = binary % _powersOfTen[config.digits];
    return code.toString().padLeft(config.digits, '0');
  }

  /// Returns the time-step counter containing [utcTime].
  ///
  /// Throws [ArgumentError] when [utcTime] precedes the configured `T0` or the
  /// resulting counter would be negative.
  int counterAt({required OtpConfig config, required DateTime utcTime}) {
    final elapsedMilliseconds = _elapsedMilliseconds(
      config: config,
      utcTime: utcTime,
    );
    final elapsedSeconds = _floorDivide(elapsedMilliseconds, 1000);
    final counter = _floorDivide(elapsedSeconds, config.period);
    if (counter < 0) {
      throw ArgumentError('counter must not be negative');
    }
    return counter;
  }

  /// Whole seconds remaining in the current step, always within `1..period`.
  int secondsRemaining({required OtpConfig config, required DateTime utcTime}) {
    final elapsedMilliseconds = _elapsedMilliseconds(
      config: config,
      utcTime: utcTime,
    );
    final elapsedSeconds = _floorDivide(elapsedMilliseconds, 1000);
    return config.period - (elapsedSeconds % config.period);
  }

  /// Fraction of the current step remaining, in `(0, 1]`.
  ///
  /// Sub-second precision is retained so a progress ring animates smoothly.
  /// The value is `1.0` at the exact start of a step.
  double remainingFraction({
    required OtpConfig config,
    required DateTime utcTime,
  }) {
    final elapsedMilliseconds = _elapsedMilliseconds(
      config: config,
      utcTime: utcTime,
    );
    final stepMilliseconds = config.period * 1000;
    final position = elapsedMilliseconds % stepMilliseconds;
    final fraction = 1.0 - position / stepMilliseconds;
    if (fraction < 0.0) {
      return 0.0;
    }
    if (fraction > 1.0) {
      return 1.0;
    }
    return fraction;
  }

  static const List<int> _powersOfTen = <int>[
    1,
    10,
    100,
    1000,
    10000,
    100000,
    1000000,
    10000000,
    100000000,
  ];

  static Hash _hashFor(OtpAlgorithm algorithm) {
    return switch (algorithm) {
      OtpAlgorithm.sha1 => sha1,
      OtpAlgorithm.sha256 => sha256,
      OtpAlgorithm.sha512 => sha512,
    };
  }

  static Uint8List _counterBytes(int counter) {
    final bytes = Uint8List(8);
    ByteData.sublistView(bytes).setUint64(0, counter);
    return bytes;
  }

  static Uint8List _liveSecretView(SecretBytes secret) {
    if (secret.isZeroized) {
      throw StateError('secret has been zeroized');
    }
    if (secret.length == 0) {
      throw StateError('secret must not be empty');
    }
    return secret.view;
  }

  static void _validateConfig(OtpConfig config) {
    if (!config.isValid) {
      throw ArgumentError('invalid OTP configuration');
    }
  }

  static int _elapsedMilliseconds({
    required OtpConfig config,
    required DateTime utcTime,
  }) {
    _validateConfig(config);
    final elapsed = utcTime.millisecondsSinceEpoch - config.t0Seconds * 1000;
    if (elapsed < 0) {
      throw ArgumentError('time is before the configured T0');
    }
    return elapsed;
  }

  static int _floorDivide(int value, int divisor) {
    final quotient = value ~/ divisor;
    return value < 0 && value % divisor != 0 ? quotient - 1 : quotient;
  }
}
