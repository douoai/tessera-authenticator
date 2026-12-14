import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/data/security/key_manager.dart';

final class _MemoryStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};

  int reads = 0;
  int keyWrites = 0;
  bool failReads = false;
  Completer<void>? gate;

  @override
  Future<String?> read(String key) async {
    reads += 1;
    final pending = gate;
    if (pending != null) {
      await pending.future;
    }
    if (failReads) {
      throw const SecureStorageException('secure_storage_unavailable');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (key == KeyManager.keyName) {
      keyWrites += 1;
    }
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

final class _ThrowingStorage extends FlutterSecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'keystore_failure');
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'keystore_failure');
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'keystore_failure');
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(code: 'keystore_failure');
  }
}

Matcher _throwsStorageUnavailable() => throwsA(
  isA<SecureStorageException>().having(
    (SecureStorageException failure) => failure.code,
    'code',
    'secure_storage_unavailable',
  ),
);

void main() {
  group('KeyManager', () {
    test(
      'creates and persists a 32-byte base64 key with an HMAC verifier',
      () async {
        final store = _MemoryStore();
        final manager = KeyManager(store: store, random: Random(1));

        await manager.initialize();

        expect(manager.isReady, isTrue);
        expect(store.keyWrites, 1);
        expect(
          store.values.keys,
          containsAll(<String>[KeyManager.keyName, KeyManager.verifierName]),
        );

        final encodedKey = store.values[KeyManager.keyName];
        expect(encodedKey, isNotNull);
        expect(encodedKey, matches(RegExp(r'^[A-Za-z0-9+/]+={0,2}$')));
        final keyBytes = base64Decode(encodedKey!);
        expect(keyBytes.length, KeyManager.keyLength);
        expect(manager.copyKeyBytes(), orderedEquals(keyBytes));

        final expectedMac = await Hmac.sha256().calculateMac(
          ascii.encode('tessera-key-check-v1'),
          secretKey: SecretKey(keyBytes),
        );
        expect(
          store.values[KeyManager.verifierName],
          base64Encode(expectedMac.bytes),
        );
      },
    );

    test('second initialize keeps the same key', () async {
      final store = _MemoryStore();
      final manager = KeyManager(store: store, random: Random(2));
      await manager.initialize();
      final firstKey = manager.copyKeyBytes();

      await manager.initialize();

      expect(manager.copyKeyBytes(), orderedEquals(firstKey));
      expect(store.keyWrites, 1);

      final reloaded = KeyManager(store: store, random: Random(3));
      await reloaded.initialize();
      expect(reloaded.copyKeyBytes(), orderedEquals(firstKey));
      expect(await reloaded.verify(), isTrue);
    });

    test('concurrent initialize creates exactly one key', () async {
      final store = _MemoryStore()..gate = Completer<void>();
      final manager = KeyManager(store: store, random: Random(4));

      final futures = <Future<void>>[
        manager.initialize(),
        manager.initialize(),
        manager.initialize(),
      ];
      store.gate!.complete();
      await Future.wait(futures);

      expect(store.keyWrites, 1);
      expect(store.reads, 1);
      expect(manager.isReady, isTrue);
    });

    test('injected random makes generation reproducible', () async {
      final firstStore = _MemoryStore();
      final secondStore = _MemoryStore();
      final first = KeyManager(store: firstStore, random: Random(7));
      final second = KeyManager(store: secondStore, random: Random(7));

      await first.initialize();
      await second.initialize();

      expect(first.copyKeyBytes(), orderedEquals(second.copyKeyBytes()));
      expect(
        firstStore.values[KeyManager.verifierName],
        secondStore.values[KeyManager.verifierName],
      );
    });

    test('verifier mismatch throws MasterKeyMismatchException', () async {
      final store = _MemoryStore();
      final manager = KeyManager(store: store, random: Random(5));
      await manager.initialize();
      store.values[KeyManager.verifierName] = base64Encode(
        List<int>.filled(32, 9),
      );

      final reloaded = KeyManager(store: store, random: Random(6));
      await expectLater(
        reloaded.initialize(),
        throwsA(isA<MasterKeyMismatchException>()),
      );
      expect(reloaded.isReady, isFalse);
    });

    test('malformed base64 key throws MasterKeyMismatchException', () async {
      final store = _MemoryStore()
        ..values[KeyManager.keyName] = '%%%not-base64%%%';

      await expectLater(
        KeyManager(store: store).initialize(),
        throwsA(isA<MasterKeyMismatchException>()),
      );
    });

    test('wrong-length key throws MasterKeyMismatchException', () async {
      final store = _MemoryStore()
        ..values[KeyManager.keyName] = base64Encode(List<int>.filled(16, 1));

      await expectLater(
        KeyManager(store: store).initialize(),
        throwsA(isA<MasterKeyMismatchException>()),
      );
    });

    test('missing verifier is repaired without changing the key', () async {
      final store = _MemoryStore();
      final manager = KeyManager(store: store, random: Random(8));
      await manager.initialize();
      final originalKey = manager.copyKeyBytes();
      store.values.remove(KeyManager.verifierName);

      final reloaded = KeyManager(store: store, random: Random(9));
      await reloaded.initialize();

      expect(reloaded.copyKeyBytes(), orderedEquals(originalKey));
      expect(store.values[KeyManager.verifierName], isNotNull);
      expect(await reloaded.verify(), isTrue);
      expect(store.keyWrites, 1);
    });

    test('verify returns false for a tampered verifier', () async {
      final store = _MemoryStore();
      final manager = KeyManager(store: store, random: Random(10));
      await manager.initialize();
      store.values[KeyManager.verifierName] = base64Encode(
        List<int>.filled(32, 3),
      );

      expect(await manager.verify(), isFalse);
    });

    test('reset deletes both values and allows re-initialization', () async {
      final store = _MemoryStore();
      final manager = KeyManager(store: store, random: Random(11));
      await manager.initialize();
      final originalKey = manager.copyKeyBytes();

      await manager.reset();

      expect(store.values, isEmpty);
      expect(manager.isReady, isFalse);
      expect(() => manager.masterKey, throwsA(isA<VaultLockedException>()));
      expect(manager.copyKeyBytes, throwsA(isA<VaultLockedException>()));

      await manager.initialize();

      expect(manager.isReady, isTrue);
      expect(await manager.verify(), isTrue);
      expect(manager.copyKeyBytes(), isNot(orderedEquals(originalKey)));
    });

    test('copyKeyBytes returns an independent copy', () async {
      final manager = KeyManager(store: _MemoryStore(), random: Random(12));
      await manager.initialize();
      final baseline = manager.copyKeyBytes();
      final copy = manager.copyKeyBytes();
      copy[0] = copy[0] ^ 0xFF;

      expect(copy, isNot(orderedEquals(baseline)));
      expect(manager.copyKeyBytes(), orderedEquals(baseline));
      final extracted = await manager.masterKey.extractBytes();
      expect(extracted, orderedEquals(baseline));
    });

    test('exposes no key before initialize', () {
      final manager = KeyManager(store: _MemoryStore(), random: Random(13));

      expect(manager.isReady, isFalse);
      expect(() => manager.masterKey, throwsA(isA<VaultLockedException>()));
      expect(manager.copyKeyBytes, throwsA(isA<VaultLockedException>()));
    });

    test('storage failure surfaces and a later retry succeeds', () async {
      final store = _MemoryStore()..failReads = true;
      final manager = KeyManager(store: store, random: Random(14));

      await expectLater(manager.initialize(), _throwsStorageUnavailable());
      expect(manager.isReady, isFalse);
      expect(store.keyWrites, 0);

      store.failReads = false;
      await manager.initialize();

      expect(manager.isReady, isTrue);
      expect(store.keyWrites, 1);
    });
  });

  group('FlutterSecureKeyValueStore', () {
    test('maps platform failures to SecureStorageException', () async {
      final store = FlutterSecureKeyValueStore(storage: _ThrowingStorage());

      await expectLater(store.read('key'), _throwsStorageUnavailable());
      await expectLater(
        store.write('key', 'value'),
        _throwsStorageUnavailable(),
      );
      await expectLater(store.delete('key'), _throwsStorageUnavailable());
      await expectLater(store.deleteAll(), _throwsStorageUnavailable());
    });
  });
}
