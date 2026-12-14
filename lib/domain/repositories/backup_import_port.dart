import '../entities/backup_account.dart';
import '../repositories/backup_service.dart';

/// Data-layer port used by the backup codec to export and import secrets
/// without exposing them to the presentation layer.
abstract interface class BackupImportPort {
  /// Returns decrypted accounts, ordered by sort index.
  ///
  /// The caller takes ownership and must dispose every entry.
  Future<List<BackupAccountSecret>> exportAccounts();

  /// Whether an account with the same normalized issuer + name exists.
  Future<bool> identityExists({
    required String issuer,
    required String accountName,
  });

  /// Applies a validated backup in a single transaction.
  ///
  /// Takes ownership of [accounts] and disposes them even on failure. Returns
  /// counts; throws on any failure after rolling back.
  Future<RestoreResult> importAccounts({
    required List<BackupAccountSecret> accounts,
    required DuplicateStrategy strategy,
  });
}
