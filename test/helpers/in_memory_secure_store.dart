import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/data/security/key_manager.dart';

/// Deterministic in-memory secure storage for tests.
///
/// Mirrors the production contract: values are opaque strings and failures surface
/// as [SecureStorageException].
final class InMemorySecureKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};
  bool failReads = false;
  bool failWrites = false;
  int writeCount = 0;

  @override
  Future<String?> read(String key) async {
    if (failReads) {
      throw const SecureStorageException('secure_storage_unavailable');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) {
      throw const SecureStorageException('secure_storage_unavailable');
    }
    writeCount++;
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    values.clear();
  }
}
