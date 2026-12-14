import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/time/time_sample.dart';
import 'package:tessera_authenticator/data/db/app_database.dart';
import 'package:tessera_authenticator/data/repositories/account_repository_impl.dart';
import 'package:tessera_authenticator/data/security/identity_hasher.dart';
import 'package:tessera_authenticator/data/security/key_manager.dart';
import 'package:tessera_authenticator/data/security/secret_draft_store.dart';
import 'package:tessera_authenticator/data/security/secret_vault.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/backup_account.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/entities/pending_account.dart';
import 'package:tessera_authenticator/domain/repositories/backup_service.dart';
import 'package:tessera_authenticator/domain/services/totp_engine.dart';

import '../helpers/in_memory_secure_store.dart';

const String _sha1SeedAscii = '12345678901234567890';
final DateTime _fixedNow = DateTime.utc(2026, 3, 1, 12, 0, 15);

void main() {
  late AppDatabase database;
  late InMemorySecureKeyValueStore secureStore;
  late KeyManager keyManager;
  late SecretVault vault;
  late SecretDraftStore drafts;
  late AccountRepositoryImpl repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    secureStore = InMemorySecureKeyValueStore();
    keyManager = KeyManager(store: secureStore);
    vault = SecretVault(database: database, keyManager: keyManager);
    drafts = SecretDraftStore();
    repository = AccountRepositoryImpl(
      database: database,
      vault: vault,
      drafts: drafts,
      hasher: IdentityHasher(keyManager: keyManager),
      clock: () => _fixedNow,
    );
    await vault.load();
  });

  tearDown(() async {
    await database.close();
  });

  TimeSample sample() => TimeSample(
    utcNow: _fixedNow,
    offset: Duration.zero,
    status: TimeSyncStatus.synced,
  );

  Future<AccountSummary> addAccount({
    String issuer = 'Example',
    String accountName = 'alice@example.com',
    OtpConfig config = const OtpConfig(),
    String secretAscii = _sha1SeedAscii,
  }) async {
    final draftId = await repository.putSecretDraft(
      SecretBytes(utf8.encode(secretAscii)),
    );
    return repository.addFromDraft(
      PendingAccount(
        draftId: draftId,
        issuer: issuer,
        accountName: accountName,
        config: config,
        source: AccountSource.manual,
      ),
    );
  }

  String expectedCode(String secretAscii, OtpConfig config, {DateTime? at}) {
    return const TotpEngine().generateCode(
      secret: SecretBytes(utf8.encode(secretAscii)),
      config: config,
      utcTime: at ?? _fixedNow,
    );
  }

  group('addFromDraft', () {
    test('persists only ciphertext and opaque coordinates', () async {
      final summary = await addAccount(issuer: 'Contoso Bank');

      final rows = await database.selectAllAccounts();
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.id, summary.id);
      expect(row.nonce, hasLength(12));
      expect(row.mac, hasLength(16));
      expect(row.keyVersion, KeyManager.keyVersion);
      expect(row.payload, isNotEmpty);
      expect(
        _containsSequence(row.payload, utf8.encode('Contoso Bank')),
        isFalse,
      );
      expect(
        _containsSequence(row.payload, utf8.encode('alice@example.com')),
        isFalse,
      );
      expect(
        _containsSequence(row.payload, utf8.encode(_sha1SeedAscii)),
        isFalse,
      );
      expect(
        _containsSequence(row.identityHmac, utf8.encode('Contoso')),
        isFalse,
      );
    });

    test('generates the RFC-compliant code for the stored secret', () async {
      final summary = await addAccount();
      final accounts = await repository.getAll();
      final codes = await repository.generateCodes(
        accounts: accounts,
        sample: sample(),
      );
      expect(
        codes[summary.id],
        expectedCode(_sha1SeedAscii, const OtpConfig()),
      );
    });

    test('rejects an identity duplicate after normalization', () async {
      await addAccount(issuer: 'Example', accountName: 'alice@example.com');
      final draftId = await repository.putSecretDraft(
        SecretBytes(utf8.encode('different-secret-value')),
      );
      await expectLater(
        repository.addFromDraft(
          PendingAccount(
            draftId: draftId,
            issuer: '  example ',
            accountName: 'ALICE@Example.com ',
            config: const OtpConfig(),
            source: AccountSource.manual,
          ),
        ),
        throwsA(
          isA<DuplicateAccountException>().having(
            (error) => error.kind,
            'kind',
            DuplicateKind.identity,
          ),
        ),
      );
      expect(await repository.count(), 1);
    });

    test('rejects a duplicate secret under a different name', () async {
      await addAccount();
      final draftId = await repository.putSecretDraft(
        SecretBytes(utf8.encode(_sha1SeedAscii)),
      );
      await expectLater(
        repository.addFromDraft(
          PendingAccount(
            draftId: draftId,
            issuer: 'Other',
            accountName: 'bob@example.com',
            config: const OtpConfig(),
            source: AccountSource.manual,
          ),
        ),
        throwsA(
          isA<DuplicateAccountException>().having(
            (error) => error.kind,
            'kind',
            DuplicateKind.secret,
          ),
        ),
      );
    });

    test('rejects a missing draft', () async {
      await expectLater(
        repository.addFromDraft(
          const PendingAccount(
            draftId: 'missing',
            issuer: 'Example',
            accountName: 'alice',
            config: OtpConfig(),
            source: AccountSource.manual,
          ),
        ),
        throwsA(isA<CryptoOperationException>()),
      );
    });
  });

  group('update and delete', () {
    test('updates metadata and re-encrypts the record', () async {
      final summary = await addAccount();
      final before = (await database.selectAccountById(summary.id))!;

      final updated = await repository.update(
        id: summary.id,
        edit: const AccountEdit(
          issuer: 'Renamed',
          accountName: 'bob@example.com',
          config: OtpConfig(digits: 8, period: 60),
        ),
      );

      expect(updated.issuer, 'Renamed');
      expect(updated.accountName, 'bob@example.com');
      expect(updated.config.digits, 8);
      expect(updated.config.period, 60);
      expect(updated.createdAt, summary.createdAt);
      expect(updated.updatedAt, _fixedNow);
      final after = (await database.selectAccountById(summary.id))!;
      expect(after.payload, isNot(before.payload));
      expect(after.identityHmac, isNot(before.identityHmac));

      final codes = await repository.generateCodes(
        accounts: await repository.getAll(),
        sample: sample(),
      );
      expect(
        codes[summary.id],
        expectedCode(_sha1SeedAscii, const OtpConfig(digits: 8, period: 60)),
      );
    });

    test('replaces the secret through a draft', () async {
      final summary = await addAccount();
      const newSecret = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
      final draftId = await repository.putSecretDraft(
        SecretBytes(utf8.encode(newSecret)),
      );
      await repository.update(
        id: summary.id,
        edit: AccountEdit(
          issuer: 'Example',
          accountName: 'alice@example.com',
          config: const OtpConfig(),
          replacementDraftId: draftId,
        ),
      );
      final codes = await repository.generateCodes(
        accounts: await repository.getAll(),
        sample: sample(),
      );
      expect(codes[summary.id], expectedCode(newSecret, const OtpConfig()));
    });

    test('delete removes the account and resequences the order', () async {
      final first = await addAccount(accountName: 'one');
      final second = await addAccount(
        accountName: 'two',
        secretAscii: '22222222222222222222',
      );
      final third = await addAccount(
        accountName: 'three',
        secretAscii: '33333333333333333333',
      );

      await repository.delete(second.id);

      final accounts = await repository.getAll();
      expect(accounts.map((account) => account.id), [first.id, third.id]);
      expect(accounts.map((account) => account.sortIndex), [0, 1]);
      expect(await repository.count(), 2);
    });
  });

  group('ordering', () {
    test('persists a complete manual order', () async {
      final first = await addAccount(accountName: 'one');
      final second = await addAccount(
        accountName: 'two',
        secretAscii: '22222222222222222222',
      );
      final third = await addAccount(
        accountName: 'three',
        secretAscii: '33333333333333333333',
      );

      await repository.reorder([third.id, first.id, second.id]);

      final accounts = await repository.getAll();
      expect(accounts.map((account) => account.id), [
        third.id,
        first.id,
        second.id,
      ]);
      expect(accounts.map((account) => account.sortIndex), [0, 1, 2]);

      await expectLater(
        repository.reorder([first.id]),
        throwsA(isA<InvalidAccountDataException>()),
      );
      await expectLater(
        repository.reorder([first.id, second.id, first.id]),
        throwsA(isA<InvalidAccountDataException>()),
      );
    });
  });

  group('locking', () {
    test(
      'hides codes and metadata while locked and restores after unlock',
      () async {
        final summary = await addAccount();
        await vault.lock();

        expect(vault.isUnlocked, isFalse);
        expect(await repository.count(), 1);
        await expectLater(
          repository.getAll(),
          throwsA(isA<VaultLockedException>()),
        );
        await expectLater(
          repository.generateCodes(
            accounts: [
              AccountSummary(
                id: summary.id,
                issuer: summary.issuer,
                accountName: summary.accountName,
                config: summary.config,
                sortIndex: 0,
                createdAt: summary.createdAt,
                updatedAt: summary.updatedAt,
              ),
            ],
            sample: sample(),
          ),
          throwsA(isA<VaultLockedException>()),
        );

        await vault.load();
        expect(vault.isUnlocked, isTrue);
        final accounts = await repository.getAll();
        expect(accounts.single.id, summary.id);
        final codes = await repository.generateCodes(
          accounts: accounts,
          sample: sample(),
        );
        expect(
          codes[summary.id],
          expectedCode(_sha1SeedAscii, const OtpConfig()),
        );
      },
    );

    test('detects a foreign or corrupted master key', () async {
      await addAccount();
      await vault.lock();
      secureStore.values[KeyManager.keyName] = base64Encode(
        List<int>.filled(KeyManager.keyLength, 7),
      );

      await expectLater(
        vault.load(),
        throwsA(isA<MasterKeyMismatchException>()),
      );
    });
  });

  group('preview and empty states', () {
    test('previews a draft code without consuming it', () async {
      final draftId = await repository.putSecretDraft(
        SecretBytes(utf8.encode(_sha1SeedAscii)),
      );
      final code = await repository.previewDraftCode(
        draftId: draftId,
        config: const OtpConfig(),
        sample: sample(),
      );
      expect(code, expectedCode(_sha1SeedAscii, const OtpConfig()));
      final again = await repository.previewDraftCode(
        draftId: draftId,
        config: const OtpConfig(),
        sample: sample(),
      );
      expect(again, code);
      await repository.discardSecretDraft(draftId);
      await expectLater(
        repository.previewDraftCode(
          draftId: draftId,
          config: const OtpConfig(),
          sample: sample(),
        ),
        throwsA(isA<CryptoOperationException>()),
      );
    });

    test('omits codes whose T0 lies in the future', () async {
      final futureT0 = _fixedNow.millisecondsSinceEpoch ~/ 1000 + 3600;
      final summary = await addAccount(config: OtpConfig(t0Seconds: futureT0));
      final codes = await repository.generateCodes(
        accounts: await repository.getAll(),
        sample: sample(),
      );
      expect(codes, isEmpty);

      final draftId = await repository.putSecretDraft(
        SecretBytes(utf8.encode(_sha1SeedAscii)),
      );
      await expectLater(
        repository.previewDraftCode(
          draftId: draftId,
          config: OtpConfig(t0Seconds: futureT0),
          sample: sample(),
        ),
        throwsA(isA<OtpUnavailableException>()),
      );
      expect(summary.config.t0Seconds, futureT0);
    });

    test(
      'deleteAll removes every account but keeps the vault unlocked',
      () async {
        await addAccount(accountName: 'one');
        await addAccount(
          accountName: 'two',
          secretAscii: '22222222222222222222',
        );
        await repository.deleteAll();
        expect(await repository.count(), 0);
        expect(await repository.getAll(), isEmpty);
        expect(vault.isUnlocked, isTrue);
      },
    );
  });

  group('backup port', () {
    test('exports sorted copies and detects identities', () async {
      await addAccount(accountName: 'one');
      await addAccount(accountName: 'two', secretAscii: '22222222222222222222');
      final exported = await repository.exportAccounts();
      expect(exported, hasLength(2));
      expect(exported.first.sortIndex, 0);
      expect(exported[1].sortIndex, 1);
      for (final entry in exported) {
        expect(entry.secret.isZeroized, isFalse);
        entry.dispose();
        expect(entry.secret.isZeroized, isTrue);
      }

      expect(
        await repository.identityExists(
          issuer: ' example ',
          accountName: 'ONE',
        ),
        isTrue,
      );
      expect(
        await repository.identityExists(issuer: 'missing', accountName: 'one'),
        isFalse,
      );
    });

    test('skips existing identities and zeroizes imported secrets', () async {
      await addAccount(issuer: 'Existing', accountName: 'one');
      final imported = <BackupAccountSecret>[
        BackupAccountSecret(
          issuer: 'New',
          accountName: 'two',
          config: const OtpConfig(digits: 7),
          secret: SecretBytes(utf8.encode('22222222222222222222')),
          sortIndex: 5,
        ),
        BackupAccountSecret(
          issuer: 'existing',
          accountName: 'ONE',
          config: const OtpConfig(),
          secret: SecretBytes(utf8.encode('33333333333333333333')),
          sortIndex: 6,
        ),
      ];

      final result = await repository.importAccounts(
        accounts: imported,
        strategy: DuplicateStrategy.skip,
      );

      expect(result.added, 1);
      expect(result.updated, 0);
      expect(result.skipped, 1);
      expect(imported.every((entry) => entry.secret.isZeroized), isTrue);
      final accounts = await repository.getAll();
      expect(accounts, hasLength(2));
      expect(accounts.last.issuer, 'New');
      expect(accounts.last.config.digits, 7);
      expect(accounts.last.sortIndex, 1);
    });

    test('overwrites an existing identity and refreshes codes', () async {
      final existing = await addAccount(issuer: 'Existing', accountName: 'one');
      final imported = <BackupAccountSecret>[
        BackupAccountSecret(
          issuer: 'existing',
          accountName: 'ONE',
          config: const OtpConfig(digits: 8),
          secret: SecretBytes(utf8.encode('22222222222222222222')),
          sortIndex: 0,
        ),
      ];

      final result = await repository.importAccounts(
        accounts: imported,
        strategy: DuplicateStrategy.overwrite,
      );

      expect(result.added, 0);
      expect(result.updated, 1);
      final accounts = await repository.getAll();
      expect(accounts.single.id, existing.id);
      expect(accounts.single.config.digits, 8);
      final codes = await repository.generateCodes(
        accounts: accounts,
        sample: sample(),
      );
      expect(
        codes[existing.id],
        expectedCode('22222222222222222222', const OtpConfig(digits: 8)),
      );
    });

    test('rolls back the whole import when any entry is invalid', () async {
      await addAccount(issuer: 'Existing', accountName: 'one');
      final imported = <BackupAccountSecret>[
        BackupAccountSecret(
          issuer: 'Valid',
          accountName: 'two',
          config: const OtpConfig(),
          secret: SecretBytes(utf8.encode('22222222222222222222')),
          sortIndex: 0,
        ),
        BackupAccountSecret(
          issuer: 'Broken',
          accountName: 'three',
          config: const OtpConfig(digits: 0),
          secret: SecretBytes(utf8.encode('33333333333333333333')),
          sortIndex: 1,
        ),
      ];

      await expectLater(
        repository.importAccounts(
          accounts: imported,
          strategy: DuplicateStrategy.skip,
        ),
        throwsA(
          isA<BackupException>().having(
            (error) => error.reason,
            'reason',
            BackupError.invalidContent,
          ),
        ),
      );

      expect(await repository.count(), 1);
      expect(imported.every((entry) => entry.secret.isZeroized), isTrue);
      expect((await repository.getAll()).single.accountName, 'one');
    });
  });
}

bool _containsSequence(List<int> haystack, List<int> needle) {
  if (needle.isEmpty || needle.length > haystack.length) {
    return false;
  }
  for (var start = 0; start <= haystack.length - needle.length; start++) {
    var matched = true;
    for (var offset = 0; offset < needle.length; offset++) {
      if (haystack[start + offset] != needle[offset]) {
        matched = false;
        break;
      }
    }
    if (matched) {
      return true;
    }
  }
  return false;
}
