import 'dart:math';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:cryptography/cryptography.dart';
import 'package:equatable/equatable.dart';

import '../../core/error/app_exception.dart';

/// Authenticated-encryption output for one secret payload.
///
/// Byte fields are distinct lists: the nonce is a 12-byte GCM IV, the MAC is
/// the 16-byte GCM tag, and [ciphertext] has exactly the plaintext length.
final class EncryptedRecord extends Equatable {
  /// Creates a record.
  const EncryptedRecord({
    required this.nonce,
    required this.ciphertext,
    required this.mac,
    required this.keyVersion,
  });

  /// 12-byte AES-GCM nonce.
  final Uint8List nonce;

  /// Encrypted payload bytes.
  final Uint8List ciphertext;

  /// 16-byte authentication tag.
  final Uint8List mac;

  /// Master-key version used for this record.
  final int keyVersion;

  /// Combined byte length of [nonce], [ciphertext], and [mac].
  int get totalLength => nonce.length + ciphertext.length + mac.length;

  static const ListEquality<int> _bytesEquality = ListEquality<int>();

  @override
  List<Object?> get props => <Object?>[nonce, ciphertext, mac, keyVersion];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EncryptedRecord &&
          keyVersion == other.keyVersion &&
          _bytesEquality.equals(nonce, other.nonce) &&
          _bytesEquality.equals(ciphertext, other.ciphertext) &&
          _bytesEquality.equals(mac, other.mac);

  @override
  int get hashCode => Object.hash(
    keyVersion,
    _bytesEquality.hash(nonce),
    _bytesEquality.hash(ciphertext),
    _bytesEquality.hash(mac),
  );
}

/// AES-256-GCM encryption for TOTP secrets.
///
/// AES-GCM authenticates both the ciphertext and the caller-supplied associated
/// data, so a record moved to another account or context fails to decrypt.
final class SecretCipher {
  /// Creates a cipher for [key].
  factory SecretCipher({
    required SecretKey key,
    int keyVersion = 1,
    Random? random,
  }) => SecretCipher._(key, keyVersion, random ?? Random.secure());

  SecretCipher._(this._key, this._keyVersion, this._random)
    : _algorithm = AesGcm.with256bits();

  /// Required nonce length in bytes.
  static const int nonceLength = 12;

  /// Required authentication tag length in bytes.
  static const int macLength = 16;

  final SecretKey _key;
  final int _keyVersion;
  final Random _random;
  final AesGcm _algorithm;

  /// Version tag attached to records produced by this cipher.
  int get keyVersion => _keyVersion;

  /// Encrypts [plaintext], authenticating [aad] as associated data.
  ///
  /// A fresh random nonce is generated for every call. The caller retains
  /// ownership of [plaintext] and it is never modified.
  Future<EncryptedRecord> encrypt({
    required List<int> plaintext,
    required List<int> aad,
  }) async {
    final nonce = _newNonce();
    final box = await _algorithm.encrypt(
      plaintext,
      secretKey: _key,
      nonce: nonce,
      aad: aad,
    );
    return EncryptedRecord(
      nonce: Uint8List.fromList(box.nonce),
      ciphertext: Uint8List.fromList(box.cipherText),
      mac: Uint8List.fromList(box.mac.bytes),
      keyVersion: _keyVersion,
    );
  }

  /// Decrypts and authenticates [record] with [aad].
  ///
  /// Throws [CryptoOperationException] with `crypto_version_mismatch` when the
  /// record belongs to another key version, and with `crypto_auth_failed` for
  /// malformed lengths, a wrong key, or any authentication failure.
  Future<Uint8List> decrypt({
    required EncryptedRecord record,
    required List<int> aad,
  }) async {
    if (record.keyVersion != _keyVersion) {
      throw const CryptoOperationException('crypto_version_mismatch');
    }
    if (record.nonce.length != nonceLength || record.mac.length != macLength) {
      throw const CryptoOperationException('crypto_auth_failed');
    }
    final box = SecretBox(
      record.ciphertext,
      nonce: record.nonce,
      mac: Mac(record.mac),
    );
    try {
      final clearText = await _algorithm.decrypt(
        box,
        secretKey: _key,
        aad: aad,
      );
      return Uint8List.fromList(clearText);
    } catch (_) {
      throw const CryptoOperationException('crypto_auth_failed');
    }
  }

  Uint8List _newNonce() {
    final nonce = Uint8List(nonceLength);
    for (var index = 0; index < nonceLength; index++) {
      nonce[index] = _random.nextInt(256);
    }
    return nonce;
  }
}
