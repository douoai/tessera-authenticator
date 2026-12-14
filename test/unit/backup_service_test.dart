import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/data/backup/backup_codec.dart';
import 'package:tessera_authenticator/data/backup/backup_service_impl.dart';
import 'package:tessera_authenticator/data/backup/pending_restore_store.dart';
import 'package:tessera_authenticator/domain/entities/backup_account.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/repositories/backup_import_port.dart';
import 'package:tessera_authenticator/domain/repositories/backup_service.dart';

const BackupKdfParams _fastParams = BackupKdfParams(
  memoryKiB: 1024,
  iterations: 1,
  parallelism: 1,
  keyLength: 32,
);

const String _password = 'correct horse battery staple';
const String _appVersion = '9.9.9';
final DateTime _createdAt = DateTime.utc(2025, 6, 7, 8, 9, 10);

BackupAccountSecret _account({
  required String issuer,
  required String accountName,
  required String secret,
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
  secret: SecretBytes(utf8.encode(secret)),
  sortIndex: sortIndex,
);

Matcher _throwsBackup(BackupError reason) => throwsA(
  isA<BackupException>().having(
    (BackupException error) => error.reason,
    'reason',
    reason,
  ),
);

final class _FakeBackupPort implements BackupImportPort {
  _FakeBackupPort({
    List<BackupAccountSecret>? accounts,
    this.identityError,
    this.importError,
    this.importResult = const RestoreResult(added: 0, updated: 0, skipped: 0),
  }) : _accounts = accounts ?? <BackupAccountSecret>[];

  final List<BackupAccountSecret> _accounts;
  final Object? identityError;
  final Object? importError;
  final RestoreResult importResult;
  final Set<String> existing = <String>{};
  final List<BackupAccountSecret> imported = <BackupAccountSecret>[];

  DuplicateStrategy? lastStrategy;
  int exportCalls = 0;
  int identityCalls = 0;
  int importCalls = 0;

  @override
  Future<List<BackupAccountSecret>> exportAccounts() async {
    exportCalls += 1;
    return _accounts;
  }

  @override
  Future<bool> identityExists({
    required String issuer,
    required String accountName,
  }) async {
    identityCalls += 1;
    final error = identityError;
    if (error != null) {
      throw error;
    }
    return existing.contains('$issuer|$accountName');
  }

  @override
  Future<RestoreResult> importAccounts({
    required List<BackupAccountSecret> accounts,
    required DuplicateStrategy strategy,
  }) async {
    importCalls += 1;
    lastStrategy = strategy;
    imported.addAll(accounts);
    try {
      final error = importError;
      if (error != null) {
        throw error;
      }
      return importResult;
    } finally {
      for (final account in accounts) {
        account.dispose();
      }
    }
  }
}

BackupServiceImpl _service(
  BackupImportPort port, {
  PendingRestoreStore? restores,
}) => BackupServiceImpl(
  port: port,
  codec: BackupCodec(params: _fastParams),
  restores: restores,
  clock: () => _createdAt,
);

Future<Uint8List> _createFile(
  BackupServiceImpl service, {
  String password = _password,
}) async => Uint8List.fromList(
  await service.createBackup(password: password, appVersion: _appVersion),
);

void main() {
  group('BackupServiceImpl.createBackup', () {
    test('encrypts exported accounts and disposes the exports', () async {
      final accounts = <BackupAccountSecret>[
        _account(
          issuer: 'GitHub',
          accountName: 'octocat',
          secret: 'github-secret-value',
          sortIndex: 0,
        ),
        _account(
          issuer: 'GitLab',
          accountName: 'octocat',
          secret: 'gitlab-secret-value',
          algorithm: OtpAlgorithm.sha256,
          digits: 8,
          period: 60,
          sortIndex: 1,
        ),
      ];
      final port = _FakeBackupPort(accounts: accounts);
      final service = _service(port);

      final bytes = await _createFile(service);

      expect(port.exportCalls, 1);
      expect(accounts.every((account) => account.secret.isZeroized), isTrue);
      final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      expect(envelope['appVersion'], _appVersion);
      expect(envelope['createdAt'], _createdAt.toIso8601String());
      expect(envelope['formatVersion'], 1);

      final decoded = await BackupCodec(params: _fastParams)
          .decode(fileBytes: bytes, password: _password);
      addTearDown(() {
        for (final account in decoded) {
          account.dispose();
        }
      });
      expect(decoded.length, 2);
      expect(decoded[0].issuer, 'GitHub');
      expect(decoded[1].issuer, 'GitLab');
      expect(decoded[1].config, accounts[1].config);
    });

    test('allows an explicitly empty backup', () async {
      final port = _FakeBackupPort();
      final service = _service(port);

      final bytes = await _createFile(service);
      final decoded = await BackupCodec(params: _fastParams)
          .decode(fileBytes: bytes, password: _password);

      expect(decoded, isEmpty);
    });

    test('disposes exported secrets when encoding fails', () async {
      final accounts = <BackupAccountSecret>[
        _account(
          issuer: 'Broken',
          accountName: 'account',
          secret: 'broken-secret-value',
          digits: 9,
        ),
      ];
      final port = _FakeBackupPort(accounts: accounts);
      final service = _service(port);

      await expectLater(_createFile(service), throwsArgumentError);
      expect(accounts.single.secret.isZeroized, isTrue);
    });

    test('rejects a password outside the policy before exporting', () async {
      final port = _FakeBackupPort();
      final service = _service(port);

      await expectLater(
        service.createBackup(password: 'short', appVersion: _appVersion),
        throwsArgumentError,
      );
      expect(port.exportCalls, 0);
    });
  });

  group('BackupServiceImpl.inspectBackup', () {
    test('builds a secret-free preview with duplicate flags', () async {
      final accounts = <BackupAccountSecret>[
        _account(
          issuer: 'GitHub',
          accountName: 'octocat',
          secret: 'github-secret-value',
        ),
        _account(
          issuer: 'GitLab',
          accountName: 'octocat',
          secret: 'gitlab-secret-value',
        ),
      ];
      final port = _FakeBackupPort(accounts: accounts)
        ..existing.add('GitHub|octocat');
      final store = PendingRestoreStore();
      final service = _service(port, restores: store);
      final bytes = await _createFile(service);

      final preview = await service.inspectBackup(
        bytes: bytes,
        password: _password,
      );

      expect(preview.totalCount, 2);
      expect(preview.duplicateCount, 1);
      expect(preview.createdAt, _createdAt);
      expect(preview.token, isNotEmpty);
      expect(port.identityCalls, 2);
      expect(
        preview.accounts
            .firstWhere((entry) => entry.issuer == 'GitHub')
            .duplicate,
        isTrue,
      );
      expect(
        preview.accounts
            .firstWhere((entry) => entry.issuer == 'GitLab')
            .duplicate,
        isFalse,
      );
      expect(
        preview.accounts.map((entry) => entry.previewId).toSet().length,
        2,
      );
      expect(store.length, 1);
      final pending = store.peek(preview.token);
      expect(pending, isNotNull);
      expect(pending!.length, 2);
      expect(pending.every((account) => !account.secret.isZeroized), isTrue);

      service.discardRestore(preview.token);
      expect(store.length, 0);
      expect(pending.every((account) => account.secret.isZeroized), isTrue);
    });

    test('a wrong password reports wrongPassword and stores nothing', () async {
      final port = _FakeBackupPort()..existing.add('unused|unused');
      final store = PendingRestoreStore();
      final service = _service(port, restores: store);
      final bytes = await _createFile(service, password: '12345678');

      await expectLater(
        service.inspectBackup(bytes: bytes, password: '87654321'),
        _throwsBackup(BackupError.wrongPassword),
      );
      expect(store.length, 0);
    });

    test('an oversized file is rejected before decoding', () async {
      final port = _FakeBackupPort();
      final store = PendingRestoreStore();
      final service = _service(port, restores: store);

      await expectLater(
        service.inspectBackup(
          bytes: Uint8List(BackupCodec.maxFileBytes + 1),
          password: _password,
        ),
        _throwsBackup(BackupError.tooLarge),
      );
      expect(store.length, 0);
      expect(port.identityCalls, 0);
    });

    test('an identity lookup failure discards the pending restore', () async {
      final error = StateError('identity lookup failed');
      final accounts = <BackupAccountSecret>[
        _account(
          issuer: 'GitHub',
          accountName: 'octocat',
          secret: 'github-secret-value',
        ),
      ];
      final port = _FakeBackupPort(accounts: accounts, identityError: error);
      final store = PendingRestoreStore();
      final service = _service(port, restores: store);
      final bytes = await _createFile(service);

      await expectLater(
        service.inspectBackup(bytes: bytes, password: _password),
        throwsA(same(error)),
      );
      expect(store.length, 0);
    });
  });

  group('BackupServiceImpl.applyRestore', () {
    test(
      'takes the pending accounts, imports them, and zeroizes them',
      () async {
        final accounts = <BackupAccountSecret>[
          _account(
            issuer: 'GitHub',
            accountName: 'octocat',
            secret: 'github-secret-value',
          ),
          _account(
            issuer: 'GitLab',
            accountName: 'octocat',
            secret: 'gitlab-secret-value',
          ),
        ];
        final port = _FakeBackupPort(
          accounts: accounts,
          importResult: const RestoreResult(added: 1, updated: 0, skipped: 1),
        );
        final store = PendingRestoreStore();
        final service = _service(port, restores: store);
        final bytes = await _createFile(service);
        final preview = await service.inspectBackup(
          bytes: bytes,
          password: _password,
        );
        final pending = store.peek(preview.token)!;

        final result = await service.applyRestore(
          restoreToken: preview.token,
          strategy: DuplicateStrategy.skip,
        );

        expect(result, const RestoreResult(added: 1, updated: 0, skipped: 1));
        expect(port.importCalls, 1);
        expect(port.lastStrategy, DuplicateStrategy.skip);
        expect(port.imported.length, 2);
        expect(pending.every((account) => account.secret.isZeroized), isTrue);
        expect(store.length, 0);
        await expectLater(
          service.applyRestore(
            restoreToken: preview.token,
            strategy: DuplicateStrategy.skip,
          ),
          _throwsBackup(BackupError.invalidContent),
        );
      },
    );

    test(
      'propagates an import failure and still zeroizes the accounts',
      () async {
        final error = StateError('import failed');
        final accounts = <BackupAccountSecret>[
          _account(
            issuer: 'GitHub',
            accountName: 'octocat',
            secret: 'github-secret-value',
          ),
        ];
        final port = _FakeBackupPort(accounts: accounts, importError: error);
        final store = PendingRestoreStore();
        final service = _service(port, restores: store);
        final bytes = await _createFile(service);
        final preview = await service.inspectBackup(
          bytes: bytes,
          password: _password,
        );
        final pending = store.peek(preview.token)!;

        await expectLater(
          service.applyRestore(
            restoreToken: preview.token,
            strategy: DuplicateStrategy.overwrite,
          ),
          throwsA(same(error)),
        );
        expect(port.lastStrategy, DuplicateStrategy.overwrite);
        expect(pending.every((account) => account.secret.isZeroized), isTrue);
        expect(store.length, 0);
      },
    );

    test('an unknown token is invalid content', () async {
      final service = _service(_FakeBackupPort());

      await expectLater(
        service.applyRestore(
          restoreToken: 'missing-token',
          strategy: DuplicateStrategy.skip,
        ),
        _throwsBackup(BackupError.invalidContent),
      );
    });

    test(
      'an expired token is invalid content and zeroizes its entry',
      () async {
        final accounts = <BackupAccountSecret>[
          _account(
            issuer: 'GitHub',
            accountName: 'octocat',
            secret: 'github-secret-value',
          ),
        ];
        final port = _FakeBackupPort(accounts: accounts);
        final store = PendingRestoreStore(ttl: Duration.zero);
        final service = _service(port, restores: store);
        final bytes = await _createFile(service);
        final preview = await service.inspectBackup(
          bytes: bytes,
          password: _password,
        );
        expect(preview.token, isNotEmpty);
        expect(store.length, 0);

        await expectLater(
          service.applyRestore(
            restoreToken: preview.token,
            strategy: DuplicateStrategy.skip,
          ),
          _throwsBackup(BackupError.invalidContent),
        );
        expect(store.length, 0);
        expect(port.importCalls, 0);
      },
    );

    test(
      'discardRestore invalidates the token and zeroizes the entry',
      () async {
        final accounts = <BackupAccountSecret>[
          _account(
            issuer: 'GitHub',
            accountName: 'octocat',
            secret: 'github-secret-value',
          ),
        ];
        final port = _FakeBackupPort(accounts: accounts);
        final store = PendingRestoreStore();
        final service = _service(port, restores: store);
        final bytes = await _createFile(service);
        final preview = await service.inspectBackup(
          bytes: bytes,
          password: _password,
        );
        final pending = store.peek(preview.token)!;

        service.discardRestore(preview.token);

        expect(store.length, 0);
        expect(store.peek(preview.token), isNull);
        expect(pending.every((account) => account.secret.isZeroized), isTrue);
        await expectLater(
          service.applyRestore(
            restoreToken: preview.token,
            strategy: DuplicateStrategy.skip,
          ),
          _throwsBackup(BackupError.invalidContent),
        );
      },
    );
  });

  group('PendingRestoreStore', () {
    test('put, peek, and take transfer ownership exactly once', () {
      final store = PendingRestoreStore();
      final accounts = <BackupAccountSecret>[
        _account(
          issuer: 'GitHub',
          accountName: 'octocat',
          secret: 'github-secret-value',
        ),
      ];

      final token = store.put(accounts);

      expect(store.length, 1);
      expect(store.peek(token), same(accounts));
      expect(accounts.single.secret.isZeroized, isFalse);
      expect(store.take(token), same(accounts));
      expect(store.length, 0);
      expect(store.peek(token), isNull);
      expect(store.take(token), isNull);
      expect(accounts.single.secret.isZeroized, isFalse);
      accounts.single.dispose();
    });

    test('discard and clear zeroize retained secrets', () {
      final first = <BackupAccountSecret>[
        _account(
          issuer: 'One',
          accountName: 'account',
          secret: 'first-secret-value',
        ),
      ];
      final second = <BackupAccountSecret>[
        _account(
          issuer: 'Two',
          accountName: 'account',
          secret: 'second-secret-value',
        ),
      ];
      final store = PendingRestoreStore(maxEntries: 2);
      final firstToken = store.put(first);
      store.put(second);

      store.discard(firstToken);

      expect(first.single.secret.isZeroized, isTrue);
      expect(second.single.secret.isZeroized, isFalse);

      store.clear();

      expect(second.single.secret.isZeroized, isTrue);
      expect(store.length, 0);
    });

    test('evicts the oldest entry when maxEntries is reached', () {
      final first = <BackupAccountSecret>[
        _account(
          issuer: 'One',
          accountName: 'account',
          secret: 'first-secret-value',
        ),
      ];
      final second = <BackupAccountSecret>[
        _account(
          issuer: 'Two',
          accountName: 'account',
          secret: 'second-secret-value',
        ),
      ];
      final store = PendingRestoreStore(maxEntries: 1);
      final firstToken = store.put(first);
      final secondToken = store.put(second);

      expect(first.single.secret.isZeroized, isTrue);
      expect(second.single.secret.isZeroized, isFalse);
      expect(store.peek(firstToken), isNull);
      expect(store.peek(secondToken), same(second));
      expect(store.length, 1);
    });

    test('expires entries after the TTL and zeroizes them', () {
      final store = PendingRestoreStore();
      final accounts = <BackupAccountSecret>[
        _account(
          issuer: 'GitHub',
          accountName: 'octocat',
          secret: 'github-secret-value',
        ),
      ];

      final token = store.put(
        accounts,
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      );

      expect(store.peek(token), isNull);
      expect(accounts.single.secret.isZeroized, isTrue);
      expect(store.length, 0);
    });

    test('a zero TTL expires immediately', () {
      final store = PendingRestoreStore(ttl: Duration.zero);
      final accounts = <BackupAccountSecret>[
        _account(
          issuer: 'GitHub',
          accountName: 'octocat',
          secret: 'github-secret-value',
        ),
      ];

      final token = store.put(accounts);

      expect(store.take(token), isNull);
      expect(accounts.single.secret.isZeroized, isTrue);
    });

    test('rejects an invalid configuration', () {
      expect(() => PendingRestoreStore(maxEntries: 0), throwsArgumentError);
      expect(
        () => PendingRestoreStore(ttl: const Duration(seconds: -1)),
        throwsArgumentError,
      );
    });
  });
}
