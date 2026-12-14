import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/data/security/secret_cipher.dart';

final List<int> _keyBytes = List<int>.generate(32, (int index) => index);

SecretCipher _createCipher({int keyVersion = 1, int seed = 1}) => SecretCipher(
  key: SecretKey(_keyBytes),
  keyVersion: keyVersion,
  random: Random(seed),
);

Future<EncryptedRecord> _sampleRecord(SecretCipher cipher) => cipher.encrypt(
  plaintext: utf8.encode('sample totp secret'),
  aad: utf8.encode('account:1'),
);

Matcher _throwsCryptoCode(String code) => throwsA(
  isA<CryptoOperationException>().having(
    (CryptoOperationException failure) => failure.code,
    'code',
    code,
  ),
);

void main() {
  group('SecretCipher', () {
    test('roundtrip preserves plaintext and authenticates AAD', () async {
      final cipher = _createCipher();
      final plaintext = utf8.encode('hello totp secret');
      final aad = utf8.encode('account:1');

      final record = await cipher.encrypt(plaintext: plaintext, aad: aad);

      expect(record.nonce.length, SecretCipher.nonceLength);
      expect(record.mac.length, SecretCipher.macLength);
      expect(record.ciphertext.length, plaintext.length);
      expect(record.keyVersion, 1);
      expect(record.totalLength, plaintext.length + 28);

      final decrypted = await cipher.decrypt(record: record, aad: aad);
      expect(decrypted, orderedEquals(plaintext));
      // The caller's plaintext is never zeroized or mutated.
      expect(plaintext, orderedEquals(utf8.encode('hello totp secret')));
    });

    test('nonces and ciphertexts are unique across 200 encryptions', () async {
      final cipher = _createCipher();
      final plaintext = <int>[1, 2, 3, 4];
      final aad = <int>[9];
      final nonces = <String>{};
      final ciphertexts = <String>{};

      for (var index = 0; index < 200; index++) {
        final record = await cipher.encrypt(plaintext: plaintext, aad: aad);
        nonces.add(base64Encode(record.nonce));
        ciphertexts.add(base64Encode(record.ciphertext));
      }

      expect(nonces.length, 200);
      expect(ciphertexts.length, 200);
    });

    test('identical plaintext produces different ciphertexts', () async {
      final cipher = _createCipher();
      const plaintext = <int>[7, 8, 9];
      const aad = <int>[];

      final first = await cipher.encrypt(plaintext: plaintext, aad: aad);
      final second = await cipher.encrypt(plaintext: plaintext, aad: aad);

      expect(first.nonce, isNot(orderedEquals(second.nonce)));
      expect(first.ciphertext, isNot(orderedEquals(second.ciphertext)));
      expect(first, isNot(equals(second)));
    });

    test('tampered ciphertext is rejected', () async {
      final cipher = _createCipher();
      final record = await _sampleRecord(cipher);
      final ciphertext = Uint8List.fromList(record.ciphertext);
      ciphertext[0] = ciphertext[0] ^ 0x01;

      final tampered = EncryptedRecord(
        nonce: record.nonce,
        ciphertext: ciphertext,
        mac: record.mac,
        keyVersion: record.keyVersion,
      );

      await expectLater(
        cipher.decrypt(record: tampered, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
    });

    test('tampered MAC is rejected', () async {
      final cipher = _createCipher();
      final record = await _sampleRecord(cipher);
      final mac = Uint8List.fromList(record.mac);
      mac[0] = mac[0] ^ 0x01;

      final tampered = EncryptedRecord(
        nonce: record.nonce,
        ciphertext: record.ciphertext,
        mac: mac,
        keyVersion: record.keyVersion,
      );

      await expectLater(
        cipher.decrypt(record: tampered, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
    });

    test('tampered nonce is rejected', () async {
      final cipher = _createCipher();
      final record = await _sampleRecord(cipher);
      final nonce = Uint8List.fromList(record.nonce);
      nonce[0] = nonce[0] ^ 0x01;

      final tampered = EncryptedRecord(
        nonce: nonce,
        ciphertext: record.ciphertext,
        mac: record.mac,
        keyVersion: record.keyVersion,
      );

      await expectLater(
        cipher.decrypt(record: tampered, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
    });

    test('tampered AAD is rejected', () async {
      final cipher = _createCipher();
      final record = await _sampleRecord(cipher);

      await expectLater(
        cipher.decrypt(record: record, aad: utf8.encode('account:2')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
    });

    test('wrong key is rejected', () async {
      final writer = _createCipher();
      final reader = SecretCipher(
        key: SecretKey(List<int>.generate(32, (int index) => 255 - index)),
      );
      final record = await _sampleRecord(writer);

      await expectLater(
        reader.decrypt(record: record, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
    });

    test('wrong key version is rejected before decryption', () async {
      final writer = _createCipher(keyVersion: 2);
      final reader = _createCipher();
      final record = await _sampleRecord(writer);

      expect(record.keyVersion, 2);
      await expectLater(
        reader.decrypt(record: record, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_version_mismatch'),
      );
    });

    test('malformed nonce and MAC lengths are rejected', () async {
      final cipher = _createCipher();
      final record = await _sampleRecord(cipher);

      final shortNonce = EncryptedRecord(
        nonce: Uint8List(SecretCipher.nonceLength - 1),
        ciphertext: record.ciphertext,
        mac: record.mac,
        keyVersion: record.keyVersion,
      );
      final shortMac = EncryptedRecord(
        nonce: record.nonce,
        ciphertext: record.ciphertext,
        mac: Uint8List(SecretCipher.macLength - 1),
        keyVersion: record.keyVersion,
      );
      final longMac = EncryptedRecord(
        nonce: record.nonce,
        ciphertext: record.ciphertext,
        mac: Uint8List(SecretCipher.macLength + 1),
        keyVersion: record.keyVersion,
      );

      await expectLater(
        cipher.decrypt(record: shortNonce, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
      await expectLater(
        cipher.decrypt(record: shortMac, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
      await expectLater(
        cipher.decrypt(record: longMac, aad: utf8.encode('account:1')),
        _throwsCryptoCode('crypto_auth_failed'),
      );
    });

    test('empty plaintext is supported', () async {
      final cipher = _createCipher();
      final record = await cipher.encrypt(
        plaintext: const <int>[],
        aad: const <int>[],
      );

      expect(record.ciphertext, isEmpty);
      final decrypted = await cipher.decrypt(
        record: record,
        aad: const <int>[],
      );
      expect(decrypted, isEmpty);
    });

    test('100KB payload roundtrips', () async {
      final cipher = _createCipher();
      final plaintext = List<int>.generate(
        100 * 1024,
        (int index) => index & 0xFF,
      );
      final aad = utf8.encode('account:large');

      final record = await cipher.encrypt(plaintext: plaintext, aad: aad);
      final decrypted = await cipher.decrypt(record: record, aad: aad);

      expect(decrypted.length, plaintext.length);
      expect(decrypted, orderedEquals(plaintext));
    });

    test('EncryptedRecord uses byte-list equality', () async {
      final cipher = _createCipher();
      final record = await _sampleRecord(cipher);
      final copy = EncryptedRecord(
        nonce: Uint8List.fromList(record.nonce),
        ciphertext: Uint8List.fromList(record.ciphertext),
        mac: Uint8List.fromList(record.mac),
        keyVersion: record.keyVersion,
      );

      expect(copy, equals(record));
      expect(copy.hashCode, record.hashCode);
      expect(copy.totalLength, record.totalLength);

      final mac = Uint8List.fromList(record.mac);
      mac[0] = mac[0] ^ 0x01;
      final different = EncryptedRecord(
        nonce: record.nonce,
        ciphertext: record.ciphertext,
        mac: mac,
        keyVersion: record.keyVersion,
      );
      expect(different, isNot(equals(record)));
    });

    test('injected random makes nonces reproducible', () async {
      final first = _createCipher(seed: 21);
      final second = _createCipher(seed: 21);
      const plaintext = <int>[4, 5, 6];
      const aad = <int>[1, 1];

      final firstRecord = await first.encrypt(plaintext: plaintext, aad: aad);
      final secondRecord = await second.encrypt(plaintext: plaintext, aad: aad);

      expect(firstRecord.nonce, orderedEquals(secondRecord.nonce));
      expect(firstRecord, equals(secondRecord));
    });
  });
}
