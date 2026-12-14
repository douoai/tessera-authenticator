// ignore_for_file: prefer_initializing_formals

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../core/crypto/secret_bytes.dart';
import '../../core/error/app_exception.dart';
import '../../core/time/time_sample.dart';
import '../../domain/entities/account_summary.dart';
import '../../domain/entities/backup_account.dart';
import '../../domain/entities/otp_config.dart';
import '../../domain/entities/pending_account.dart';
import '../../domain/repositories/account_repository.dart';
import '../../domain/repositories/backup_import_port.dart';
import '../../domain/repositories/backup_service.dart';
import '../../domain/services/totp_engine.dart';
import '../db/app_database.dart';
import '../security/account_payload_codec.dart';
import '../security/identity_hasher.dart';
import '../security/secret_cipher.dart';
import '../security/secret_draft_store.dart';
import '../security/secret_vault.dart';

/// Encrypted account storage.
///
/// This is the only class that combines database rows with decrypted secrets.
/// All returned values are secret-free; codes are computed inside the vault.
final class AccountRepositoryImpl
    implements AccountRepository, BackupImportPort {
  AccountRepositoryImpl({
    required AppDatabase database,
    required SecretVault vault,
    required SecretDraftStore drafts,
    required IdentityHasher hasher,
    Uuid? uuid,
    DateTime Function()? clock,
    TotpEngine engine = const TotpEngine(),
    AccountPayloadCodec codec = const AccountPayloadCodec(),
  }) : _database = database,
       _vault = vault,
       _drafts = drafts,
       _hasher = hasher,
       _uuid = uuid ?? const Uuid(),
       _clock = clock ?? DateTime.now,
       _engine = engine,
       _codec = codec;

  static const int maxLabelCharacters = 256;
  static const int maxLabelBytes = 1024;

  final AppDatabase _database;
  final SecretVault _vault;
  final SecretDraftStore _drafts;
  final IdentityHasher _hasher;
  final Uuid _uuid;
  final DateTime Function() _clock;
  final TotpEngine _engine;
  final AccountPayloadCodec _codec;

  @override
  Future<List<AccountSummary>> getAll() async {
    _requireUnlocked();
    return _vault.summaries;
  }

  @override
  Future<AccountSummary?> findById(String id) async {
    _requireUnlocked();
    return _vault.summaryFor(id);
  }

  @override
  Future<int> count() => _database.selectAccountCount();

  @override
  Future<AccountSummary> addFromDraft(PendingAccount pending) async {
    _requireUnlocked();
    final issuer = _validateLabel(pending.issuer);
    final accountName = _validateLabel(pending.accountName);
    if (issuer.isEmpty && accountName.isEmpty) {
      throw const InvalidAccountDataException('invalid_label');
    }
    if (!pending.config.isValid) {
      throw const InvalidAccountDataException('invalid_config');
    }

    final secret = _drafts.take(pending.draftId);
    if (secret == null) {
      throw const CryptoOperationException('draft_missing');
    }
    var transferred = false;
    try {
      final identityHmac = await _hasher.identity(
        issuer: issuer,
        accountName: accountName,
      );
      final secretHmac = await _hasher.secret(secret);
      await _ensureNoDuplicate(identityHmac, secretHmac);

      final id = _uuid.v4();
      final now = _clock().toUtc();
      final sortIndex = await _database.nextSortIndex();
      final payload = AccountPayload(
        issuer: issuer,
        accountName: accountName,
        config: pending.config,
        secret: secret,
      );
      final encrypted = await _encryptPayload(id, payload);

      try {
        await _database.insertAccount(
          AccountRecordsCompanion.insert(
            id: id,
            payload: encrypted.ciphertext,
            nonce: encrypted.nonce,
            mac: encrypted.mac,
            keyVersion: encrypted.keyVersion,
            identityHmac: identityHmac,
            secretHmac: secretHmac,
            sortIndex: sortIndex,
            createdAt: now.millisecondsSinceEpoch,
            updatedAt: now.millisecondsSinceEpoch,
          ),
        );
      } on Exception catch (error) {
        if (_isUniqueConstraint(error)) {
          throw const DuplicateAccountException(DuplicateKind.identity);
        }
        rethrow;
      }

      final summary = AccountSummary(
        id: id,
        issuer: issuer,
        accountName: accountName,
        config: pending.config,
        sortIndex: sortIndex,
        createdAt: now,
        updatedAt: now,
      );
      _vault.put(summary, secret);
      transferred = true;
      return summary;
    } finally {
      if (!transferred) {
        secret.zeroize();
      }
    }
  }

  @override
  Future<AccountSummary> update({
    required String id,
    required AccountEdit edit,
  }) async {
    _requireUnlocked();
    final row = await _database.selectAccountById(id);
    if (row == null) {
      throw const AccountNotFoundException();
    }
    final issuer = _validateLabel(edit.issuer);
    final accountName = _validateLabel(edit.accountName);
    if (issuer.isEmpty && accountName.isEmpty) {
      throw const InvalidAccountDataException('invalid_label');
    }
    if (!edit.config.isValid) {
      throw const InvalidAccountDataException('invalid_config');
    }

    SecretBytes? replacement;
    if (edit.replacementDraftId != null) {
      replacement = _drafts.take(edit.replacementDraftId!);
      if (replacement == null) {
        throw const CryptoOperationException('draft_missing');
      }
    }
    final secret = replacement ?? _vault.secretFor(id);
    if (secret == null) {
      replacement?.zeroize();
      throw const AccountNotFoundException();
    }

    var transferred = false;
    try {
      final identityHmac = await _hasher.identity(
        issuer: issuer,
        accountName: accountName,
      );
      final secretHmac = await _hasher.secret(secret);
      await _ensureNoDuplicate(identityHmac, secretHmac, excludeAccountId: id);

      final now = _clock().toUtc();
      final encrypted = await _encryptPayload(
        id,
        AccountPayload(
          issuer: issuer,
          accountName: accountName,
          config: edit.config,
          secret: secret,
        ),
      );
      try {
        await _database.updateAccount(
          id,
          AccountRecordsCompanion(
            payload: Value<Uint8List>(encrypted.ciphertext),
            nonce: Value<Uint8List>(encrypted.nonce),
            mac: Value<Uint8List>(encrypted.mac),
            keyVersion: Value<int>(encrypted.keyVersion),
            identityHmac: Value<Uint8List>(identityHmac),
            secretHmac: Value<Uint8List>(secretHmac),
            updatedAt: Value<int>(now.millisecondsSinceEpoch),
          ),
        );
      } on Exception catch (error) {
        if (_isUniqueConstraint(error)) {
          throw const DuplicateAccountException(DuplicateKind.identity);
        }
        rethrow;
      }

      final summary = AccountSummary(
        id: id,
        issuer: issuer,
        accountName: accountName,
        config: edit.config,
        sortIndex: row.sortIndex,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          row.createdAt,
          isUtc: true,
        ),
        updatedAt: now,
      );
      if (replacement != null) {
        _vault.replaceSecret(id, replacement);
        transferred = true;
      }
      _vault.updateSummary(summary);
      return summary;
    } finally {
      if (!transferred) {
        replacement?.zeroize();
      }
    }
  }

  @override
  Future<void> delete(String id) async {
    _requireUnlocked();
    await _database.deleteAccountById(id);
    _vault.remove(id);
    await _resequence();
  }

  @override
  Future<void> reorder(List<String> orderedIds) async {
    _requireUnlocked();
    final rows = await _database.selectAllAccounts();
    final existing = rows.map((row) => row.id).toSet();
    if (existing.length != orderedIds.length ||
        orderedIds.toSet().length != orderedIds.length ||
        !existing.containsAll(orderedIds)) {
      throw const InvalidAccountDataException('invalid_order');
    }
    await _database.applyOrder(orderedIds);
    _vault.applyOrder(orderedIds);
  }

  @override
  Future<void> assertNotDuplicate({
    required String draftId,
    required String issuer,
    required String accountName,
    String? excludeAccountId,
  }) async {
    _requireUnlocked();
    final secret = _drafts.peek(draftId);
    if (secret == null) {
      throw const CryptoOperationException('draft_missing');
    }
    final identityHmac = await _hasher.identity(
      issuer: issuer,
      accountName: accountName,
    );
    final secretHmac = await _hasher.secret(secret);
    await _ensureNoDuplicate(
      identityHmac,
      secretHmac,
      excludeAccountId: excludeAccountId,
    );
  }

  @override
  Future<Map<String, String>> generateCodes({
    required List<AccountSummary> accounts,
    required TimeSample sample,
  }) async {
    _requireUnlocked();
    final result = <String, String>{};
    for (final account in accounts) {
      if (!_vault.contains(account.id)) {
        continue;
      }
      try {
        result[account.id] = await _vault.codeFor(account.id, sample);
      } on ArgumentError {
        // Time precedes a custom T0: the code is undefined, not fabricated.
        continue;
      }
    }
    return Map<String, String>.unmodifiable(result);
  }

  @override
  Future<String> previewDraftCode({
    required String draftId,
    required OtpConfig config,
    required TimeSample sample,
  }) async {
    _requireUnlocked();
    final secret = _drafts.peek(draftId);
    if (secret == null) {
      throw const CryptoOperationException('draft_missing');
    }
    try {
      return _engine.generateCode(
        secret: secret,
        config: config,
        utcTime: sample.utcNow,
      );
    } on ArgumentError {
      throw const OtpUnavailableException();
    }
  }

  @override
  Future<void> deleteAll() async {
    await _database.deleteAllAccounts();
    _vault.clearAccounts();
  }

  @override
  Future<String> putSecretDraft(SecretBytes secret) async {
    return _drafts.store(secret);
  }

  @override
  Future<void> discardSecretDraft(String draftId) async {
    _drafts.discard(draftId);
  }

  @override
  Future<List<BackupAccountSecret>> exportAccounts() async {
    _requireUnlocked();
    return _vault.exportForBackup();
  }

  @override
  Future<bool> identityExists({
    required String issuer,
    required String accountName,
  }) async {
    _requireUnlocked();
    final hmac = await _hasher.identity(
      issuer: issuer,
      accountName: accountName,
    );
    final row = await _database.selectAccountByIdentityHmac(hmac);
    return row != null;
  }

  @override
  Future<RestoreResult> importAccounts({
    required List<BackupAccountSecret> accounts,
    required DuplicateStrategy strategy,
  }) async {
    _requireUnlocked();
    var added = 0;
    var updated = 0;
    var skipped = 0;
    try {
      await _database.transaction(() async {
        for (final account in accounts) {
          final String issuer;
          final String accountName;
          try {
            issuer = _validateLabel(account.issuer);
            accountName = _validateLabel(account.accountName);
          } on InvalidAccountDataException {
            throw const BackupException(BackupError.invalidContent);
          }
          if (issuer.isEmpty && accountName.isEmpty) {
            throw const BackupException(BackupError.invalidContent);
          }
          if (!account.config.isValid) {
            throw const BackupException(BackupError.invalidContent);
          }
          final identityHmac = await _hasher.identity(
            issuer: issuer,
            accountName: accountName,
          );
          final secretHmac = await _hasher.secret(account.secret);
          final existing = await _database.selectAccountByIdentityHmac(
            identityHmac,
          );
          if (existing != null && strategy == DuplicateStrategy.skip) {
            skipped++;
            continue;
          }

          final now = _clock().toUtc();
          final payload = AccountPayload(
            issuer: issuer,
            accountName: accountName,
            config: account.config,
            secret: account.secret,
          );
          if (existing != null) {
            final encrypted = await _encryptPayload(existing.id, payload);
            await _database.updateAccount(
              existing.id,
              AccountRecordsCompanion(
                payload: Value<Uint8List>(encrypted.ciphertext),
                nonce: Value<Uint8List>(encrypted.nonce),
                mac: Value<Uint8List>(encrypted.mac),
                keyVersion: Value<int>(encrypted.keyVersion),
                identityHmac: Value<Uint8List>(identityHmac),
                secretHmac: Value<Uint8List>(secretHmac),
                updatedAt: Value<int>(now.millisecondsSinceEpoch),
              ),
            );
            updated++;
          } else {
            final id = _uuid.v4();
            final sortIndex = await _database.nextSortIndex();
            final encrypted = await _encryptPayload(id, payload);
            await _database.insertAccount(
              AccountRecordsCompanion.insert(
                id: id,
                payload: encrypted.ciphertext,
                nonce: encrypted.nonce,
                mac: encrypted.mac,
                keyVersion: encrypted.keyVersion,
                identityHmac: identityHmac,
                secretHmac: secretHmac,
                sortIndex: sortIndex,
                createdAt: now.millisecondsSinceEpoch,
                updatedAt: now.millisecondsSinceEpoch,
              ),
            );
            added++;
          }
        }
      });
    } finally {
      for (final account in accounts) {
        account.dispose();
      }
    }

    try {
      await _vault.refresh();
    } catch (_) {
      await _vault.lock();
    }
    return RestoreResult(added: added, updated: updated, skipped: skipped);
  }

  Future<void> _ensureNoDuplicate(
    Uint8List identityHmac,
    Uint8List secretHmac, {
    String? excludeAccountId,
  }) async {
    final identityRow = await _database.selectAccountByIdentityHmac(
      identityHmac,
    );
    if (identityRow != null && identityRow.id != excludeAccountId) {
      throw const DuplicateAccountException(DuplicateKind.identity);
    }
    final secretRow = await _database.selectAccountBySecretHmac(secretHmac);
    if (secretRow != null && secretRow.id != excludeAccountId) {
      throw const DuplicateAccountException(DuplicateKind.secret);
    }
  }

  Future<EncryptedRecord> _encryptPayload(
    String id,
    AccountPayload payload,
  ) async {
    final plaintext = _codec.encode(payload);
    try {
      return await _vault.cipher.encrypt(
        plaintext: plaintext,
        aad: accountAad(id, _vault.cipher.keyVersion),
      );
    } finally {
      plaintext.fillRange(0, plaintext.length, 0);
    }
  }

  Future<void> _resequence() async {
    final rows = await _database.selectAllAccounts();
    final ids = rows.map((row) => row.id).toList(growable: false);
    await _database.applyOrder(ids);
    _vault.applyOrder(ids);
  }

  String _validateLabel(String value) {
    final trimmed = value.trim();
    if (trimmed.length > maxLabelCharacters) {
      throw const InvalidAccountDataException('label_too_long');
    }
    if (utf8.encode(trimmed).length > maxLabelBytes) {
      throw const InvalidAccountDataException('label_too_long');
    }
    for (var index = 0; index < trimmed.length; index++) {
      final codeUnit = trimmed.codeUnitAt(index);
      if (codeUnit < 0x20 || codeUnit == 0x7F) {
        throw const InvalidAccountDataException('invalid_label');
      }
    }
    return trimmed;
  }

  bool _isUniqueConstraint(Object error) {
    return error.toString().toUpperCase().contains('UNIQUE');
  }

  void _requireUnlocked() {
    if (!_vault.isUnlocked) {
      throw const VaultLockedException();
    }
  }
}
