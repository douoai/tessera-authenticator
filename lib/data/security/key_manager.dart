import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/error/app_exception.dart';

/// Minimal secure key-value abstraction used by [KeyManager].
///
/// Implementations must persist values encrypted at rest and must surface
/// failures as [SecureStorageException].
abstract interface class SecureKeyValueStore {
  /// Reads a value, or `null` when the key is absent.
  Future<String?> read(String key);

  /// Writes a value.
  Future<void> write(String key, String value);

  /// Deletes one key if present.
  Future<void> delete(String key);

  /// Deletes every stored key.
  Future<void> deleteAll();
}

/// [SecureKeyValueStore] backed by Android Keystore through
/// `flutter_secure_storage`.
///
/// Automatic error reset is deliberately disabled so a transient Keystore
/// failure can never silently destroy the master key (and with it every
/// encrypted account).
final class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  /// Creates a store, optionally wrapping a preconfigured [storage] instance.
  FlutterSecureKeyValueStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
            // iOS keeps the master key in the device-only Keychain, available
            // after the first unlock and never synchronized to iCloud.
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
              synchronizable: false,
            ),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _guard(() => _storage.read(key: key));

  @override
  Future<void> write(String key, String value) =>
      _guard(() => _storage.write(key: key, value: value));

  @override
  Future<void> delete(String key) => _guard(() => _storage.delete(key: key));

  @override
  Future<void> deleteAll() => _guard(_storage.deleteAll);

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on SecureStorageException {
      rethrow;
    } catch (_) {
      throw const SecureStorageException('secure_storage_unavailable');
    }
  }
}

/// Owns the 32-byte AES-256 master key and its integrity verifier.
///
/// The key is stored only as base64 text inside [SecureKeyValueStore]. The
/// verifier is an HMAC-SHA256 over a fixed, non-secret ASCII string; it lets
/// the application detect a corrupted or foreign key before decrypting any
/// account data.
final class KeyManager {
  /// Creates a key manager.
  factory KeyManager({required SecureKeyValueStore store, Random? random}) =>
      KeyManager._(store, random ?? Random.secure());

  KeyManager._(this._store, this._random);

  /// Storage key of the base64-encoded master key.
  static const String keyName = 'tessera.master_key.v1';

  /// Storage key of the base64-encoded HMAC verifier.
  static const String verifierName = 'tessera.master_key_check.v1';

  /// Version tag stored alongside ciphertexts.
  static const int keyVersion = 1;

  /// Required master key length in bytes (AES-256).
  static const int keyLength = 32;

  static const String _verifierInput = 'tessera-key-check-v1';
  static final Hmac _hmac = Hmac.sha256();

  final SecureKeyValueStore _store;
  final Random _random;

  Future<void>? _initializing;
  Uint8List? _keyBytes;
  SecretKeyData? _masterKey;
  bool _ready = false;

  /// Whether a verified master key is available in memory.
  bool get isReady => _ready && _keyBytes != null;

  /// The master key suitable for [SecretCipher].
  ///
  /// Throws [VaultLockedException] before [initialize] succeeds.
  SecretKey get masterKey {
    final key = _masterKey;
    if (!isReady || key == null) {
      throw const VaultLockedException();
    }
    return key;
  }

  /// Loads or creates the master key and verifies its integrity.
  ///
  /// Concurrent calls share a single in-flight operation. A failed attempt
  /// leaves the manager unlocked and may be retried.
  Future<void> initialize() {
    if (isReady) {
      return Future<void>.value();
    }
    final inFlight = _initializing;
    if (inFlight != null) {
      return inFlight;
    }
    final completer = Completer<void>();
    _initializing = completer.future;
    unawaited(_runInitialize(completer));
    return completer.future;
  }

  /// Recomputes the verifier and compares it with the stored value.
  Future<bool> verify() async {
    final bytes = _keyBytes;
    if (!isReady || bytes == null) {
      return false;
    }
    final stored = await _store.read(verifierName);
    if (stored == null) {
      return false;
    }
    final expected = await _computeVerifier(bytes);
    return _constantTimeEquals(stored, expected);
  }

  /// Returns an independent copy of the raw key bytes.
  ///
  /// The caller owns the copy and must zeroize it when done.
  Uint8List copyKeyBytes() {
    final bytes = _keyBytes;
    if (!isReady || bytes == null) {
      throw const VaultLockedException();
    }
    return Uint8List.fromList(bytes);
  }

  /// Drops the in-memory key without deleting the persisted values.
  ///
  /// Call this when the app locks. A later [initialize] re-reads and verifies
  /// the key from secure storage.
  void unload() {
    _clearState();
  }

  /// Deletes both persisted values and wipes the in-memory key.
  Future<void> reset() async {
    await _store.delete(keyName);
    await _store.delete(verifierName);
    _clearState();
  }

  Future<void> _runInitialize(Completer<void> completer) async {
    try {
      await _loadOrCreate();
      _initializing = null;
      completer.complete();
    } catch (failure, stackTrace) {
      _initializing = null;
      completer.completeError(failure, stackTrace);
    }
  }

  Future<void> _loadOrCreate() async {
    final storedKey = await _store.read(keyName);
    if (storedKey == null) {
      final bytes = _generateKeyBytes();
      try {
        final verifier = await _computeVerifier(bytes);
        await _store.write(keyName, base64Encode(bytes));
        await _store.write(verifierName, verifier);
      } catch (_) {
        _zeroize(bytes);
        rethrow;
      }
      _install(bytes);
      return;
    }

    final bytes = _decodeStoredKey(storedKey);
    try {
      final expected = await _computeVerifier(bytes);
      final storedVerifier = await _store.read(verifierName);
      if (storedVerifier == null) {
        await _store.write(verifierName, expected);
      } else if (!_constantTimeEquals(storedVerifier, expected)) {
        throw const MasterKeyMismatchException();
      }
    } catch (_) {
      _zeroize(bytes);
      rethrow;
    }
    _install(bytes);
  }

  Uint8List _generateKeyBytes() {
    final bytes = Uint8List(keyLength);
    for (var index = 0; index < keyLength; index++) {
      bytes[index] = _random.nextInt(256);
    }
    return bytes;
  }

  Uint8List _decodeStoredKey(String encoded) {
    Uint8List bytes;
    try {
      bytes = base64Decode(encoded);
    } on FormatException {
      throw const MasterKeyMismatchException();
    }
    if (bytes.length != keyLength) {
      _zeroize(bytes);
      throw const MasterKeyMismatchException();
    }
    return bytes;
  }

  Future<String> _computeVerifier(Uint8List keyBytes) async {
    final secret = SecretKeyData(
      Uint8List.fromList(keyBytes),
      overwriteWhenDestroyed: true,
    );
    try {
      final mac = await _hmac.calculateMac(
        ascii.encode(_verifierInput),
        secretKey: secret,
      );
      return base64Encode(mac.bytes);
    } finally {
      secret.destroy();
    }
  }

  void _install(Uint8List bytes) {
    _keyBytes = bytes;
    _masterKey = SecretKeyData(
      Uint8List.fromList(bytes),
      overwriteWhenDestroyed: true,
    );
    _ready = true;
  }

  void _clearState() {
    final bytes = _keyBytes;
    if (bytes != null) {
      _zeroize(bytes);
    }
    _masterKey?.destroy();
    _keyBytes = null;
    _masterKey = null;
    _ready = false;
    _initializing = null;
  }

  static void _zeroize(Uint8List bytes) {
    bytes.fillRange(0, bytes.length, 0);
  }

  static bool _constantTimeEquals(String first, String second) {
    final firstBytes = ascii.encode(first);
    final secondBytes = ascii.encode(second);
    if (firstBytes.length != secondBytes.length) {
      return false;
    }
    var difference = 0;
    for (var index = 0; index < firstBytes.length; index++) {
      difference |= firstBytes[index] ^ secondBytes[index];
    }
    return difference == 0;
  }
}
