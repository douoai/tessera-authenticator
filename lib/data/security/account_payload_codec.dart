import 'dart:convert';
import 'dart:typed_data';

import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';

/// Decrypted account fields. Owns [secret]; callers must [dispose] it.
final class AccountPayload {
  AccountPayload({
    required this.issuer,
    required this.accountName,
    required this.config,
    required this.secret,
  });

  final String issuer;
  final String accountName;
  final OtpConfig config;
  final SecretBytes secret;

  void dispose() => secret.zeroize();

  @override
  String toString() => 'AccountPayload(redacted)';
}

/// Compact binary codec for the encrypted account payload.
///
/// A binary layout is used instead of JSON so the secret never becomes an
/// immutable Dart string. Layout (big endian):
///
/// ```
/// u8  formatVersion (1)
/// u8  algorithm (0 sha1, 1 sha256, 2 sha512)
/// u8  digits
/// u8  reserved (0)
/// u16 period
/// u32 t0
/// u16 issuerByteLength
/// u16 accountByteLength
/// u16 secretByteLength
/// ...issuer UTF-8, account UTF-8, secret
/// ```
final class AccountPayloadCodec {
  const AccountPayloadCodec();

  static const int formatVersion = 1;
  static const int headerLength = 16;
  static const int maxLabelBytes = 1024;
  static const int maxSecretBytes = 1024;

  Uint8List encode(AccountPayload payload) {
    if (!payload.config.isValid) {
      throw const CryptoOperationException('payload_invalid');
    }
    final issuerBytes = _encodeLabel(payload.issuer);
    final accountBytes = _encodeLabel(payload.accountName);
    if (issuerBytes.isEmpty && accountBytes.isEmpty) {
      throw const CryptoOperationException('payload_invalid');
    }
    final secretLength = payload.secret.length;
    if (secretLength < 1 || secretLength > maxSecretBytes) {
      throw const CryptoOperationException('payload_invalid');
    }

    final total =
        headerLength + issuerBytes.length + accountBytes.length + secretLength;
    final out = Uint8List(total);
    final data = ByteData.sublistView(out);
    out[0] = formatVersion;
    out[1] = payload.config.algorithm.index;
    out[2] = payload.config.digits;
    out[3] = 0;
    data.setUint16(4, payload.config.period);
    data.setUint32(6, payload.config.t0Seconds);
    data.setUint16(10, issuerBytes.length);
    data.setUint16(12, accountBytes.length);
    data.setUint16(14, secretLength);

    var cursor = headerLength;
    out.setRange(cursor, cursor + issuerBytes.length, issuerBytes);
    cursor += issuerBytes.length;
    out.setRange(cursor, cursor + accountBytes.length, accountBytes);
    cursor += accountBytes.length;
    out.setRange(cursor, cursor + secretLength, payload.secret.view);
    return out;
  }

  AccountPayload decode(Uint8List bytes) {
    if (bytes.length < headerLength) {
      throw const CryptoOperationException('payload_invalid');
    }
    final data = ByteData.sublistView(bytes);
    if (bytes[0] != formatVersion || bytes[3] != 0) {
      throw const CryptoOperationException('payload_invalid');
    }
    final algorithmIndex = bytes[1];
    if (algorithmIndex >= OtpAlgorithm.values.length) {
      throw const CryptoOperationException('payload_invalid');
    }
    final digits = bytes[2];
    final period = data.getUint16(4);
    final t0 = data.getUint32(6);
    final issuerLength = data.getUint16(10);
    final accountLength = data.getUint16(12);
    final secretLength = data.getUint16(14);

    if (digits < OtpConfig.minDigits ||
        digits > OtpConfig.maxDigits ||
        period < OtpConfig.minPeriod ||
        period > OtpConfig.maxPeriod ||
        t0 > OtpConfig.maxT0Seconds ||
        issuerLength > maxLabelBytes ||
        accountLength > maxLabelBytes ||
        secretLength < 1 ||
        secretLength > maxSecretBytes) {
      throw const CryptoOperationException('payload_invalid');
    }
    final expected = headerLength + issuerLength + accountLength + secretLength;
    if (bytes.length != expected) {
      throw const CryptoOperationException('payload_invalid');
    }

    var cursor = headerLength;
    final issuer = _decodeLabel(bytes, cursor, issuerLength);
    cursor += issuerLength;
    final accountName = _decodeLabel(bytes, cursor, accountLength);
    cursor += accountLength;
    final secretSlice = Uint8List.fromList(
      bytes.sublist(cursor, cursor + secretLength),
    );
    final secret = SecretBytes(secretSlice);
    secretSlice.fillRange(0, secretSlice.length, 0);

    if (issuer.trim().isEmpty && accountName.trim().isEmpty) {
      secret.zeroize();
      throw const CryptoOperationException('payload_invalid');
    }

    return AccountPayload(
      issuer: issuer,
      accountName: accountName,
      config: OtpConfig(
        algorithm: OtpAlgorithm.values[algorithmIndex],
        digits: digits,
        period: period,
        t0Seconds: t0,
      ),
      secret: secret,
    );
  }

  static Uint8List _encodeLabel(String value) {
    final bytes = utf8.encode(value);
    if (bytes.length > maxLabelBytes) {
      throw const CryptoOperationException('payload_invalid');
    }
    return Uint8List.fromList(bytes);
  }

  static String _decodeLabel(Uint8List bytes, int start, int length) {
    try {
      return utf8.decode(bytes.sublist(start, start + length));
    } on FormatException {
      throw const CryptoOperationException('payload_invalid');
    }
  }
}
