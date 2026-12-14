import 'package:equatable/equatable.dart';

import '../entities/otp_config.dart';

/// How restore handles an account whose identity already exists.
enum DuplicateStrategy { skip, overwrite }

/// Public, secret-free description of one backup entry.
final class RestoreAccountPreview extends Equatable {
  const RestoreAccountPreview({
    required this.previewId,
    required this.issuer,
    required this.accountName,
    required this.config,
    required this.duplicate,
  });

  final String previewId;
  final String issuer;
  final String accountName;
  final OtpConfig config;

  /// Whether an account with the same issuer + account name already exists.
  final bool duplicate;

  @override
  List<Object> get props => <Object>[
    previewId,
    issuer,
    accountName,
    config,
    duplicate,
  ];
}

/// Result of validating and decrypting a backup, without importing it.
final class RestorePreview extends Equatable {
  const RestorePreview({
    required this.token,
    required this.createdAt,
    required this.accounts,
  });

  /// Opaque handle to decrypted-but-not-imported accounts; never a secret.
  final String token;
  final DateTime? createdAt;
  final List<RestoreAccountPreview> accounts;

  int get totalCount => accounts.length;
  int get duplicateCount => accounts.where((entry) => entry.duplicate).length;

  @override
  List<Object?> get props => <Object?>[token, createdAt, accounts];
}

/// Outcome of a transactional restore.
final class RestoreResult extends Equatable {
  const RestoreResult({
    required this.added,
    required this.updated,
    required this.skipped,
  });

  final int added;
  final int updated;
  final int skipped;

  int get total => added + updated + skipped;

  @override
  List<Object> get props => <Object>[added, updated, skipped];
}

/// Password-protected, authenticated backup boundary.
///
/// Implementations must never return plaintext secrets to callers. The preview
/// exposes only secret-free metadata; imported material stays in the data layer.
abstract interface class BackupService {
  /// Encrypts every account into a versioned backup file.
  Future<List<int>> createBackup({
    required String password,
    required String appVersion,
  });

  /// Parses, verifies, and decrypts [bytes].
  ///
  /// Throws [BackupException] with a precise reason for corrupted files,
  /// unsupported versions, or a wrong password.
  Future<RestorePreview> inspectBackup({
    required List<int> bytes,
    required String password,
  });

  /// Imports a previously inspected backup atomically.
  Future<RestoreResult> applyRestore({
    required String restoreToken,
    required DuplicateStrategy strategy,
  });

  /// Drops an inspected backup and zeroizes its material.
  void discardRestore(String restoreToken);
}
