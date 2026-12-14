// ignore_for_file: prefer_initializing_formals

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../core/crypto/secret_bytes.dart';
import '../../core/error/app_exception.dart';
import '../../core/time/time_sample.dart';
import '../../domain/entities/account_summary.dart';
import '../../domain/entities/backup_account.dart';
import '../../domain/entities/otp_config.dart';
import '../../domain/services/totp_engine.dart';
import '../db/app_database.dart';
import 'account_mapping.dart';
import 'account_payload_codec.dart';
import 'key_manager.dart';
import 'secret_cipher.dart';

/// In-memory, decrypted view of all accounts.
///
/// Secrets live only here and are zeroized on lock. Every public API except
/// [summaries] is designed so secrets cannot escape the data layer.
final class SecretVault {
  SecretVault({
    required AppDatabase database,
    required KeyManager keyManager,
    AccountPayloadCodec codec = const AccountPayloadCodec(),
    TotpEngine engine = const TotpEngine(),
    SecretCipher Function(SecretKey key)? cipherFactory,
  }) : _database = database,
       _keyManager = keyManager,
       _codec = codec,
       _engine = engine,
       _cipherFactory =
           cipherFactory ??
           ((SecretKey key) =>
               SecretCipher(key: key, keyVersion: KeyManager.keyVersion));

  final AppDatabase _database;
  final KeyManager _keyManager;
  final AccountPayloadCodec _codec;
  final TotpEngine _engine;
  final SecretCipher Function(SecretKey key) _cipherFactory;

  final Map<String, _VaultEntry> _entries = <String, _VaultEntry>{};
  SecretCipher? _cipher;
  bool _loaded = false;

  bool get isUnlocked => _loaded && _cipher != null;

  int get accountCount => _entries.length;

  List<AccountSummary> get summaries {
    final result = _entries.values
        .map((entry) => entry.summary)
        .toList(growable: false);
    result.sort((first, second) {
      final byIndex = first.sortIndex.compareTo(second.sortIndex);
      if (byIndex != 0) {
        return byIndex;
      }
      return first.createdAt.compareTo(second.createdAt);
    });
    return List<AccountSummary>.unmodifiable(result);
  }

  /// Cipher for data-layer writers. Never expose this to presentation.
  SecretCipher get cipher {
    final value = _cipher;
    if (!_loaded || value == null) {
      throw const VaultLockedException();
    }
    return value;
  }

  AccountSummary? summaryFor(String id) => _entries[id]?.summary;

  bool contains(String id) => _entries.containsKey(id);

  /// Decrypts every account into memory. Safe to call more than once.
  Future<void> load() async {
    if (isUnlocked) {
      return;
    }
    await _keyManager.initialize();
    final cipher = _cipherFactory(_keyManager.masterKey);
    final rows = await _database.selectAllAccounts();
    final built = <String, _VaultEntry>{};
    try {
      for (final row in rows) {
        final clear = await cipher.decrypt(
          record: EncryptedRecord(
            nonce: row.nonce,
            ciphertext: row.payload,
            mac: row.mac,
            keyVersion: row.keyVersion,
          ),
          aad: accountAad(row.id, row.keyVersion),
        );
        try {
          final payload = _codec.decode(clear);
          built[row.id] = _VaultEntry(
            summary: buildAccountSummary(
              id: row.id,
              payload: payload,
              sortIndex: row.sortIndex,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                row.createdAt,
                isUtc: true,
              ),
              updatedAt: DateTime.fromMillisecondsSinceEpoch(
                row.updatedAt,
                isUtc: true,
              ),
            ),
            secret: payload.secret,
          );
        } finally {
          clear.fillRange(0, clear.length, 0);
        }
      }
    } catch (error) {
      for (final entry in built.values) {
        entry.secret.zeroize();
      }
      if (error is AppException) {
        rethrow;
      }
      throw const CryptoOperationException('account_decrypt_failed');
    }
    _entries
      ..clear()
      ..addAll(built);
    _cipher = cipher;
    _loaded = true;
  }

  Future<String> codeFor(String id, TimeSample sample) async {
    _requireUnlocked();
    final entry = _entries[id];
    if (entry == null) {
      throw const AccountNotFoundException();
    }
    return _engine.generateCode(
      secret: entry.secret,
      config: entry.summary.config,
      utcTime: sample.utcNow,
    );
  }

  String previewCode({
    required SecretBytes secret,
    required OtpConfig config,
    required TimeSample sample,
  }) {
    _requireUnlocked();
    return _engine.generateCode(
      secret: secret,
      config: config,
      utcTime: sample.utcNow,
    );
  }

  /// Adds or replaces an entry. Takes ownership of [secret].
  void put(AccountSummary summary, SecretBytes secret) {
    _requireUnlocked();
    final previous = _entries[summary.id];
    if (previous != null) {
      previous.secret.zeroize();
      _entries[summary.id] = _VaultEntry(summary: summary, secret: secret);
      return;
    }
    _entries[summary.id] = _VaultEntry(summary: summary, secret: secret);
  }

  void updateSummary(AccountSummary summary) {
    final entry = _entries[summary.id];
    if (entry == null) {
      return;
    }
    _entries[summary.id] = _VaultEntry(summary: summary, secret: entry.secret);
  }

  /// Replaces the secret for [id], taking ownership of [secret].
  void replaceSecret(String id, SecretBytes secret) {
    final entry = _entries[id];
    if (entry == null) {
      secret.zeroize();
      return;
    }
    entry.secret.zeroize();
    _entries[id] = _VaultEntry(summary: entry.summary, secret: secret);
  }

  /// Reference for repository updates. Callers must not zeroize or retain it.
  SecretBytes? secretFor(String id) => _entries[id]?.secret;

  void remove(String id) {
    _entries.remove(id)?.secret.zeroize();
  }

  void applyOrder(List<String> orderedIds) {
    for (var index = 0; index < orderedIds.length; index++) {
      final entry = _entries[orderedIds[index]];
      if (entry == null) {
        continue;
      }
      _entries[orderedIds[index]] = _VaultEntry(
        summary: entry.summary.copyWith(sortIndex: index),
        secret: entry.secret,
      );
    }
  }

  /// Copies every secret for backup export. The caller owns and must dispose the
  /// returned list.
  List<BackupAccountSecret> exportForBackup() {
    _requireUnlocked();
    final result = <BackupAccountSecret>[];
    try {
      for (final entry in _entries.values) {
        result.add(
          BackupAccountSecret(
            issuer: entry.summary.issuer,
            accountName: entry.summary.accountName,
            config: entry.summary.config,
            secret: SecretBytes(entry.secret.copy()),
            sortIndex: entry.summary.sortIndex,
          ),
        );
      }
      result.sort(
        (first, second) => first.sortIndex.compareTo(second.sortIndex),
      );
      return result;
    } catch (error) {
      for (final item in result) {
        item.dispose();
      }
      rethrow;
    }
  }

  /// Zeroizes secrets but keeps the vault unlocked (empty account set).
  void clearAccounts() {
    for (final entry in _entries.values) {
      entry.secret.zeroize();
    }
    _entries.clear();
  }

  /// Re-reads all rows after a bulk import, keeping the current key.
  Future<void> refresh() async {
    if (!_loaded) {
      return;
    }
    clearAccounts();
    _loaded = false;
    _cipher = null;
    await load();
  }

  Future<void> lock() async {
    clearAccounts();
    _cipher = null;
    _loaded = false;
    _keyManager.unload();
  }

  void _requireUnlocked() {
    if (!isUnlocked) {
      throw const VaultLockedException();
    }
  }
}

/// Associated data binding a ciphertext to its row and key version.
Uint8List accountAad(String id, int keyVersion) {
  return Uint8List.fromList(utf8.encode('tessera/account/v1|$id|$keyVersion'));
}

final class _VaultEntry {
  const _VaultEntry({required this.summary, required this.secret});

  final AccountSummary summary;
  final SecretBytes secret;
}
