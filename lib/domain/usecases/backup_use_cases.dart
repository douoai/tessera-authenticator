import 'package:tessera_authenticator/domain/repositories/backup_service.dart';

/// Creates a password-encrypted backup of every account.
final class CreateBackupUseCase {
  CreateBackupUseCase({required BackupService backup}) : _backup = backup;

  final BackupService _backup;

  Future<List<int>> call({
    required String password,
    required String appVersion,
  }) {
    return _backup.createBackup(password: password, appVersion: appVersion);
  }
}

/// Validates and decrypts a backup without importing it.
final class InspectBackupUseCase {
  InspectBackupUseCase({required BackupService backup}) : _backup = backup;

  final BackupService _backup;

  Future<RestorePreview> call({
    required List<int> bytes,
    required String password,
  }) {
    return _backup.inspectBackup(bytes: bytes, password: password);
  }
}

/// Imports a previously inspected backup atomically.
final class RestoreBackupUseCase {
  RestoreBackupUseCase({required BackupService backup}) : _backup = backup;

  final BackupService _backup;

  Future<RestoreResult> call({
    required String token,
    required DuplicateStrategy strategy,
  }) {
    return _backup.applyRestore(restoreToken: token, strategy: strategy);
  }
}
