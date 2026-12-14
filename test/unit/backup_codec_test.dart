import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/data/backup/backup_codec.dart';
import 'package:tessera_authenticator/domain/entities/backup_account.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';

const BackupKdfParams _fastParams = BackupKdfParams(
  memoryKiB: 1024,
  iterations: 1,
  parallelism: 1,
  keyLength: 32,
);

const String _password = 'correct horse battery staple';
const String _appVersion = '1.2.3';
final DateTime _createdAt = DateTime.utc(2025, 1, 2, 3, 4, 5);
final Uint8List _salt = Uint8List.fromList(
  List<int>.generate(16, (int index) => index + 1),
);
final Uint8List _nonce = Uint8List.fromList(
  List<int>.generate(12, (int index) => index + 21),
);

final Matcher _invalidKdf = _throwsBackup(BackupError.invalidContent);

BackupCodec _codec({int seed = 7}) =>
    BackupCodec(params: _fastParams, random: Random(seed));

BackupAccountSecret _account({
  required String issuer,
  required String accountName,
  required List<int> secret,
  OtpAlgorithm algorithm = OtpAlgorithm.sha1,
  int digits = 6,
  int period = 30,
  int t0 = 0,
  int sortIndex = 0,
}) => BackupAccountSecret(
  issuer: issuer,
  accountName: accountName,
  config: OtpConfig(
    algorithm: algorithm,
    digits: digits,
    period: period,
    t0Seconds: t0,
  ),
  secret: SecretBytes(secret),
  sortIndex: sortIndex,
);

List<BackupAccountSecret> _sampleAccounts() => <BackupAccountSecret>[
  _account(
    issuer: 'Alice 安全',
    accountName: 'alice@example.com',
    secret: utf8.encode('alice-secret-0123456789'),
    sortIndex: 0,
  ),
  _account(
    issuer: 'Bob',
    accountName: 'bob@例え.jp',
    secret: Uint8List.fromList(List<int>.generate(32, (int index) => index)),
    algorithm: OtpAlgorithm.sha256,
    digits: 8,
    period: 60,
    t0: 1234,
    sortIndex: 1,
  ),
  _account(
    issuer: '🚀 Rocket',
    accountName: 'rocket@example.org',
    secret: Uint8List.fromList(
      List<int>.generate(64, (int index) => 255 - index),
    ),
    algorithm: OtpAlgorithm.sha512,
    digits: 6,
    period: 45,
    t0: OtpConfig.maxT0Seconds,
    sortIndex: 2,
  ),
];

void _disposeAll(List<BackupAccountSecret> accounts) {
  for (final account in accounts) {
    account.dispose();
  }
}

Matcher _throwsBackup(BackupError reason) => throwsA(
  isA<BackupException>().having(
    (BackupException error) => error.reason,
    'reason',
    reason,
  ),
);

Map<String, Object?> _envelope(Uint8List bytes) {
  final Object? value = jsonDecode(utf8.decode(bytes));
  if (value is! Map<String, Object?>) {
    fail('backup envelope is not a JSON object');
  }
  return value;
}

Map<String, Object?> _child(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! Map<String, Object?>) {
    fail('missing object field $key');
  }
  return value;
}

String _string(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! String) {
    fail('missing string field $key');
  }
  return value;
}

Uint8List _mutated(
  Uint8List file,
  void Function(Map<String, Object?> envelope) mutate,
) {
  final envelope = _envelope(file);
  mutate(envelope);
  return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
}

bool _containsBytes(List<int> haystack, List<int> needle) {
  if (needle.isEmpty || needle.length > haystack.length) {
    return false;
  }
  for (var start = 0; start <= haystack.length - needle.length; start++) {
    var matches = true;
    for (var offset = 0; offset < needle.length; offset++) {
      if (haystack[start + offset] != needle[offset]) {
        matches = false;
        break;
      }
    }
    if (matches) {
      return true;
    }
  }
  return false;
}

Uint8List _u32(int value) {
  final bytes = Uint8List(4);
  ByteData.sublistView(bytes).setUint32(0, value);
  return bytes;
}

Uint8List _payload({
  required int count,
  List<List<int>> entries = const <List<int>>[],
  List<int> magic = BackupCodec.payloadMagic,
  List<int> trailing = const <int>[],
}) {
  final builder = BytesBuilder();
  builder.add(magic);
  builder.add(_u32(count));
  for (final entry in entries) {
    builder.add(entry);
  }
  builder.add(trailing);
  return builder.toBytes();
}

Uint8List _entry({
  int sortIndex = 0,
  int algorithm = 0,
  int digits = 6,
  int reserved = 0,
  int period = 30,
  int t0 = 0,
  List<int> issuer = const <int>[0x41],
  List<int> accountName = const <int>[0x42],
  List<int> secret = const <int>[0x43],
  int? issuerLength,
  int? accountNameLength,
  int? secretLength,
}) {
  final header = Uint8List(19);
  final data = ByteData.sublistView(header);
  data.setUint32(0, sortIndex);
  data.setUint8(4, algorithm);
  data.setUint8(5, digits);
  data.setUint8(6, reserved);
  data.setUint16(7, period);
  data.setUint32(9, t0);
  data.setUint16(13, issuerLength ?? issuer.length);
  data.setUint16(15, accountNameLength ?? accountName.length);
  data.setUint16(17, secretLength ?? secret.length);
  return Uint8List.fromList(<int>[
    ...header,
    ...issuer,
    ...accountName,
    ...secret,
  ]);
}

Future<Uint8List> _encryptPayload(Uint8List payload) async {
  final saltBase64 = base64Encode(_salt);
  final nonceBase64 = base64Encode(_nonce);
  final createdAtIso = _createdAt.toIso8601String();
  final aad = utf8.encode(
    'tessera-backup|1|argon2id|$saltBase64|1024|1|1|32|AES-256-GCM|'
    '$nonceBase64|$createdAtIso',
  );
  final algorithm = Argon2id(
    memory: _fastParams.memoryKiB,
    iterations: _fastParams.iterations,
    parallelism: _fastParams.parallelism,
    hashLength: _fastParams.keyLength,
  );
  final key = await algorithm.deriveKey(
    secretKey: SecretKey(utf8.encode(_password)),
    nonce: _salt,
  );
  final box = await AesGcm.with256bits().encrypt(
    payload,
    secretKey: key,
    nonce: _nonce,
    aad: aad,
  );
  final cipherText = box.cipherText;
  final tag = box.mac.bytes;
  final envelope = <String, Object?>{
    'magic': BackupCodec.fileMagic,
    'formatVersion': BackupCodec.formatVersion,
    'createdAt': createdAtIso,
    'appVersion': 'crafted',
    'kdf': <String, Object?>{
      'type': BackupCodec.kdfName,
      'salt': saltBase64,
      'memoryKiB': _fastParams.memoryKiB,
      'iterations': _fastParams.iterations,
      'parallelism': _fastParams.parallelism,
      'keyLength': _fastParams.keyLength,
    },
    'cipher': <String, Object?>{
      'type': BackupCodec.cipherName,
      'nonce': nonceBase64,
    },
    'ciphertext': base64Encode(cipherText),
    'tag': base64Encode(tag),
    'checksum': sha256.convert(<int>[...cipherText, ...tag]).toString(),
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
}

Future<void> _expectPayloadRejected(Uint8List payload) async {
  final file = await _encryptPayload(payload);
  await expectLater(
    _codec().decode(fileBytes: file, password: _password),
    _throwsBackup(BackupError.corrupted),
  );
}

void main() {
  group('BackupKdfParams', () {
    test('production defaults match the documented parameters', () {
      const params = BackupKdfParams();
      expect(params.memoryKiB, 19456);
      expect(params.iterations, 2);
      expect(params.parallelism, 1);
      expect(params.keyLength, 32);
      expect(params.isValid, isTrue);
      expect(params.toJson(), <String, Object?>{
        'memoryKiB': 19456,
        'iterations': 2,
        'parallelism': 1,
        'keyLength': 32,
      });
      expect(
        BackupKdfParams.fromJson(params.toJson()),
        const BackupKdfParams(),
      );
    });

    test('fromJson rejects out-of-range or malformed values', () {
      final invalid = <Map<String, Object?>>[
        <String, Object?>{
          'memoryKiB': 8191,
          'iterations': 2,
          'parallelism': 1,
          'keyLength': 32,
        },
        <String, Object?>{
          'memoryKiB': 262145,
          'iterations': 2,
          'parallelism': 1,
          'keyLength': 32,
        },
        <String, Object?>{
          'memoryKiB': 19456,
          'iterations': 0,
          'parallelism': 1,
          'keyLength': 32,
        },
        <String, Object?>{
          'memoryKiB': 19456,
          'iterations': 11,
          'parallelism': 1,
          'keyLength': 32,
        },
        <String, Object?>{
          'memoryKiB': 19456,
          'iterations': 2,
          'parallelism': 0,
          'keyLength': 32,
        },
        <String, Object?>{
          'memoryKiB': 19456,
          'iterations': 2,
          'parallelism': 5,
          'keyLength': 32,
        },
        <String, Object?>{
          'memoryKiB': 19456,
          'iterations': 2,
          'parallelism': 1,
          'keyLength': 16,
        },
        <String, Object?>{
          'memoryKiB': 19456,
          'iterations': 2,
          'parallelism': 1,
        },
        <String, Object?>{
          'memoryKiB': '19456',
          'iterations': 2,
          'parallelism': 1,
          'keyLength': 32,
        },
      ];
      for (final json in invalid) {
        expect(() => BackupKdfParams.fromJson(json), _invalidKdf);
      }
    });

    test('fromJson honors an explicit lower memory floor for tests', () {
      final parsed = BackupKdfParams.fromJson(
        _fastParams.toJson(),
        minimumMemoryKiB: 1024,
      );
      expect(parsed, _fastParams);
    });
  });

  group('BackupCodec roundtrip', () {
    test('encodes and decodes three accounts with metadata intact', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final codec = _codec();

      final file = await codec.encode(
        accounts: accounts,
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
      final decoded = await codec.decode(fileBytes: file, password: _password);
      addTearDown(() => _disposeAll(decoded));

      expect(decoded.length, 3);
      for (var index = 0; index < accounts.length; index++) {
        final expected = accounts[index];
        final actual = decoded[index];
        expect(actual.issuer, expected.issuer);
        expect(actual.accountName, expected.accountName);
        expect(actual.config, expected.config);
        expect(actual.sortIndex, expected.sortIndex);
        expect(actual.secret.copy(), orderedEquals(expected.secret.view));
      }
    });

    test('accepts an explicitly empty account set', () async {
      final codec = _codec();
      final file = await codec.encode(
        accounts: <BackupAccountSecret>[],
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
      final decoded = await codec.decode(fileBytes: file, password: _password);
      expect(decoded, isEmpty);
    });

    test('writes a compact authenticated v1 envelope', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final file = await _codec().encode(
        accounts: accounts,
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
      final text = utf8.decode(file);
      final envelope = _envelope(file);
      final kdf = _child(envelope, 'kdf');
      final cipher = _child(envelope, 'cipher');
      final cipherText = base64Decode(_string(envelope, 'ciphertext'));
      final tag = base64Decode(_string(envelope, 'tag'));

      expect(_string(envelope, 'magic'), BackupCodec.fileMagic);
      expect(envelope['formatVersion'], BackupCodec.formatVersion);
      expect(_string(envelope, 'createdAt'), _createdAt.toIso8601String());
      expect(_string(envelope, 'appVersion'), _appVersion);
      expect(_string(kdf, 'type'), BackupCodec.kdfName);
      expect(_string(cipher, 'type'), BackupCodec.cipherName);
      expect(base64Decode(_string(kdf, 'salt')).length, BackupCodec.saltLength);
      expect(
        base64Decode(_string(cipher, 'nonce')).length,
        BackupCodec.nonceLength,
      );
      expect(tag.length, BackupCodec.tagLength);
      expect(_string(envelope, 'checksum').length, 64);
      expect(
        _string(envelope, 'checksum'),
        sha256.convert(<int>[...cipherText, ...tag]).toString(),
      );

      expect(text, contains('"magic":"TESSERA-BACKUP"'));
      expect(text, contains('"formatVersion":1'));
      expect(text, contains('"type":"argon2id"'));
      expect(text, contains('"memoryKiB":1024'));
      expect(text, contains('"iterations":1'));
      expect(text, contains('"parallelism":1'));
      expect(text, contains('"keyLength":32'));
      expect(text, contains('"checksum":'));
    });

    test('raw file bytes never contain labels or raw secrets', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final file = await _codec().encode(
        accounts: accounts,
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
      for (final account in accounts) {
        expect(
          _containsBytes(file, utf8.encode(account.issuer)),
          isFalse,
          reason: 'issuer leaked into the file',
        );
        expect(
          _containsBytes(file, utf8.encode(account.accountName)),
          isFalse,
          reason: 'account name leaked into the file',
        );
        expect(
          _containsBytes(file, account.secret.view),
          isFalse,
          reason: 'secret leaked into the file',
        );
      }
    });

    test('produces a new salt and nonce for every encode', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final codec = _codec();
      final first = _envelope(
        await codec.encode(
          accounts: accounts,
          password: _password,
          appVersion: _appVersion,
          now: _createdAt,
        ),
      );
      final second = _envelope(
        await codec.encode(
          accounts: accounts,
          password: _password,
          appVersion: _appVersion,
          now: _createdAt,
        ),
      );
      expect(
        _string(_child(first, 'kdf'), 'salt'),
        isNot(_string(_child(second, 'kdf'), 'salt')),
      );
      expect(
        _string(_child(first, 'cipher'), 'nonce'),
        isNot(_string(_child(second, 'cipher'), 'nonce')),
      );
      expect(
        _string(first, 'ciphertext'),
        isNot(_string(second, 'ciphertext')),
      );
    });

    test('a wrong password reports wrongPassword', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final codec = _codec();
      final file = await codec.encode(
        accounts: accounts,
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
      await expectLater(
        codec.decode(fileBytes: file, password: 'another strong password'),
        _throwsBackup(BackupError.wrongPassword),
      );
    });
  });

  group('BackupCodec tampering', () {
    late Uint8List file;

    setUp(() async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      file = await _codec().encode(
        accounts: accounts,
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
    });

    test('ciphertext tampering fails the checksum', () async {
      final tampered = _mutated(file, (envelope) {
        final cipherText = base64Decode(_string(envelope, 'ciphertext'));
        cipherText[0] ^= 0xFF;
        envelope['ciphertext'] = base64Encode(cipherText);
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('tag tampering fails the checksum', () async {
      final tampered = _mutated(file, (envelope) {
        final tag = base64Decode(_string(envelope, 'tag'));
        tag[0] ^= 0xFF;
        envelope['tag'] = base64Encode(tag);
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('checksum tampering is detected', () async {
      final tampered = _mutated(file, (envelope) {
        final checksum = _string(envelope, 'checksum');
        envelope['checksum'] =
            '${checksum[0] == '0' ? '1' : '0'}${checksum.substring(1)}';
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('nonce tampering fails authentication', () async {
      final tampered = _mutated(file, (envelope) {
        final cipher = _child(envelope, 'cipher');
        final nonce = base64Decode(_string(cipher, 'nonce'));
        nonce[0] ^= 0xFF;
        cipher['nonce'] = base64Encode(nonce);
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.wrongPassword),
      );
    });

    test('salt tampering fails authentication', () async {
      final tampered = _mutated(file, (envelope) {
        final kdf = _child(envelope, 'kdf');
        final salt = base64Decode(_string(kdf, 'salt'));
        salt[0] ^= 0xFF;
        kdf['salt'] = base64Encode(salt);
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.wrongPassword),
      );
    });

    test('createdAt tampering fails authentication', () async {
      final tampered = _mutated(file, (envelope) {
        envelope['createdAt'] = '2020-01-01T00:00:00.000Z';
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.wrongPassword),
      );
    });

    test('a bad magic is corrupted', () async {
      final tampered = _mutated(file, (envelope) {
        envelope['magic'] = 'NOT-TESSERA';
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('a future format version is unsupported', () async {
      final tampered = _mutated(file, (envelope) {
        envelope['formatVersion'] = 2;
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.unsupportedVersion),
      );
    });

    test('an invalid KDF parameter is invalid content', () async {
      final tampered = _mutated(file, (envelope) {
        _child(envelope, 'kdf')['memoryKiB'] = 512;
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.invalidContent),
      );
    });
  });

  group('BackupCodec malformed input', () {
    test('an empty file is corrupted', () async {
      await expectLater(
        _codec().decode(fileBytes: Uint8List(0), password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('invalid JSON is corrupted', () async {
      final file = Uint8List.fromList(utf8.encode('{'));
      await expectLater(
        _codec().decode(fileBytes: file, password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('a truncated file is corrupted', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final file = await _codec().encode(
        accounts: accounts,
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
      final truncated = Uint8List.sublistView(file, 0, file.length ~/ 2);
      await expectLater(
        _codec().decode(fileBytes: truncated, password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('bad base64 in the ciphertext is corrupted', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final file = await _codec().encode(
        accounts: accounts,
        password: _password,
        appVersion: _appVersion,
        now: _createdAt,
      );
      final tampered = _mutated(file, (envelope) {
        envelope['ciphertext'] = '!!!!not-base64!!!!';
      });
      await expectLater(
        _codec().decode(fileBytes: tampered, password: _password),
        _throwsBackup(BackupError.corrupted),
      );
    });

    test('a file above the size limit is rejected before parsing', () async {
      final oversized = Uint8List(BackupCodec.maxFileBytes + 1);
      await expectLater(
        _codec().decode(fileBytes: oversized, password: _password),
        _throwsBackup(BackupError.tooLarge),
      );
    });
  });

  group('BackupCodec password policy', () {
    test('rejects passwords shorter than 8 UTF-8 bytes', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      await expectLater(
        _codec().encode(
          accounts: accounts,
          password: 'short',
          appVersion: _appVersion,
        ),
        throwsArgumentError,
      );
      await expectLater(
        _codec().encode(
          accounts: accounts,
          password: 'ééé',
          appVersion: _appVersion,
        ),
        throwsArgumentError,
      );
    });

    test('rejects passwords longer than 1024 UTF-8 bytes', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final ascii = List<String>.filled(1025, 'a').join();
      await expectLater(
        _codec().encode(
          accounts: accounts,
          password: ascii,
          appVersion: _appVersion,
        ),
        throwsArgumentError,
      );
      final multibyte = List<String>.filled(513, 'é').join();
      await expectLater(
        _codec().encode(
          accounts: accounts,
          password: multibyte,
          appVersion: _appVersion,
        ),
        throwsArgumentError,
      );
    });

    test('accepts exactly 8 and 1024 UTF-8 byte passwords', () async {
      final accounts = _sampleAccounts();
      addTearDown(() => _disposeAll(accounts));
      final codec = _codec();
      final eight = await codec.encode(
        accounts: accounts,
        password: '12345678',
        appVersion: _appVersion,
      );
      final decodedEight = await codec.decode(
        fileBytes: eight,
        password: '12345678',
      );
      addTearDown(() => _disposeAll(decodedEight));
      expect(decodedEight.length, accounts.length);

      final multibyte = List<String>.filled(512, 'é').join();
      final long = await codec.encode(
        accounts: accounts,
        password: multibyte,
        appVersion: _appVersion,
      );
      final decodedLong = await codec.decode(
        fileBytes: long,
        password: multibyte,
      );
      addTearDown(() => _disposeAll(decodedLong));
      expect(decodedLong.length, accounts.length);
    });
  });

  group('BackupCodec payload validation', () {
    test('rejects a count larger than the number of entries', () async {
      await _expectPayloadRejected(
        _payload(count: 2, entries: <List<int>>[_entry()]),
      );
    });

    test('rejects trailing payload bytes', () async {
      await _expectPayloadRejected(
        _payload(
          count: 1,
          entries: <List<int>>[_entry()],
          trailing: const <int>[0],
        ),
      );
    });

    test('rejects a zero-length secret', () async {
      await _expectPayloadRejected(
        _payload(count: 1, entries: <List<int>>[_entry(secret: const <int>[])]),
      );
    });

    test('rejects a secret longer than 1024 bytes', () async {
      await _expectPayloadRejected(
        _payload(
          count: 1,
          entries: <List<int>>[_entry(secret: List<int>.filled(1025, 7))],
        ),
      );
    });

    test('rejects invalid UTF-8 in the issuer', () async {
      await _expectPayloadRejected(
        _payload(
          count: 1,
          entries: <List<int>>[
            _entry(issuer: const <int>[0xC3, 0x28]),
          ],
        ),
      );
    });

    test('rejects invalid UTF-8 in the account name', () async {
      await _expectPayloadRejected(
        _payload(
          count: 1,
          entries: <List<int>>[
            _entry(accountName: const <int>[0xFF]),
          ],
        ),
      );
    });

    test('rejects digits outside 6..8', () async {
      await _expectPayloadRejected(
        _payload(count: 1, entries: <List<int>>[_entry(digits: 9)]),
      );
    });

    test('rejects an unknown algorithm code', () async {
      await _expectPayloadRejected(
        _payload(count: 1, entries: <List<int>>[_entry(algorithm: 3)]),
      );
    });

    test('rejects a non-zero reserved byte', () async {
      await _expectPayloadRejected(
        _payload(count: 1, entries: <List<int>>[_entry(reserved: 1)]),
      );
    });

    test('rejects a period outside 1..300', () async {
      await _expectPayloadRejected(
        _payload(count: 1, entries: <List<int>>[_entry(period: 0)]),
      );
      await _expectPayloadRejected(
        _payload(count: 1, entries: <List<int>>[_entry(period: 301)]),
      );
    });

    test('rejects t0 beyond the supported maximum', () async {
      await _expectPayloadRejected(
        _payload(
          count: 1,
          entries: <List<int>>[_entry(t0: OtpConfig.maxT0Seconds + 1)],
        ),
      );
    });

    test('rejects over-long declared labels', () async {
      await _expectPayloadRejected(
        _payload(count: 1, entries: <List<int>>[_entry(issuerLength: 1025)]),
      );
      await _expectPayloadRejected(
        _payload(
          count: 1,
          entries: <List<int>>[_entry(accountNameLength: 1025)],
        ),
      );
    });

    test('rejects a bad payload magic', () async {
      await _expectPayloadRejected(
        _payload(
          count: 1,
          entries: <List<int>>[_entry()],
          magic: const <int>[0, 0, 0, 0],
        ),
      );
    });

    test('rejects an account count above 4096', () async {
      await _expectPayloadRejected(_payload(count: 4097));
    });

    test('rejects a truncated entry header', () async {
      await _expectPayloadRejected(
        Uint8List.fromList(<int>[...BackupCodec.payloadMagic, ..._u32(1), 0]),
      );
    });

    test('accepts a well-formed empty payload', () async {
      final file = await _encryptPayload(_payload(count: 0));
      final decoded = await _codec().decode(
        fileBytes: file,
        password: _password,
      );
      expect(decoded, isEmpty);
      expect(_envelope(file)['formatVersion'], 1);
    });
  });
}
