// ignore_for_file: prefer_initializing_formals

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show Hmac, sha256;

import '../../core/crypto/secret_bytes.dart';
import '../security/key_manager.dart';

/// Computes keyed identity and secret fingerprints.
///
/// HMAC outputs are deterministic for a given master key but cannot be reversed
/// without it, so the database can detect duplicates without storing names in a
/// form that is trivially enumerable.
final class IdentityHasher {
  IdentityHasher({required KeyManager keyManager}) : _keyManager = keyManager;

  final KeyManager _keyManager;

  /// Normalizes labels for duplicate detection (case- and whitespace-folded).
  static String normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  Future<Uint8List> identity({
    required String issuer,
    required String accountName,
  }) async {
    final normalized =
        'identity|${normalize(issuer)}|${normalize(accountName)}';
    return _hmac(utf8.encode(normalized));
  }

  Future<Uint8List> secret(SecretBytes secret) async {
    final prefix = utf8.encode('secret|');
    final buffer = Uint8List(prefix.length + secret.length);
    buffer.setRange(0, prefix.length, prefix);
    buffer.setRange(prefix.length, buffer.length, secret.view);
    try {
      return await _hmac(buffer);
    } finally {
      buffer.fillRange(0, buffer.length, 0);
    }
  }

  Future<Uint8List> _hmac(List<int> message) async {
    final key = _keyManager.copyKeyBytes();
    try {
      final digest = Hmac(sha256, key).convert(message);
      return Uint8List.fromList(digest.bytes);
    } finally {
      key.fillRange(0, key.length, 0);
    }
  }
}
