import 'dart:isolate';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../../core/error/app_exception.dart';
import '../../domain/entities/backup_account.dart';
import '../../domain/repositories/backup_import_port.dart';
import '../../domain/repositories/backup_service.dart';
import 'backup_codec.dart';
import 'pending_restore_store.dart';

/// Production [BackupService].
///
/// Export, encryption, decryption, and import stay in the data layer:
/// [inspectBackup] exposes only [RestoreAccountPreview] metadata and keeps the
/// decrypted material in a [PendingRestoreStore] until [applyRestore] or
/// [discardRestore]. Argon2id and AES-GCM run in a background isolate so the UI
/// isolate never blocks on key derivation.
///
/// An empty account set produces a valid empty backup; rejecting zero-account
/// exports is a presentation policy, not a data-layer rule.
final class BackupServiceImpl implements BackupService {
  /// Creates a service.
  ///
  /// [codec] defaults to production Argon2id parameters, [restores] to a fresh
  /// single-entry store, and [clock] to [DateTime.now] (used for the backup
  /// creation timestamp).
  BackupServiceImpl({
    required BackupImportPort port,
    BackupCodec? codec,
    PendingRestoreStore? restores,
    DateTime Function()? clock,
  })
    // ignore: prefer_initializing_formals
    : _port = port,
       _codec = codec ?? BackupCodec(),
       _restores = restores ?? PendingRestoreStore(),
       _clock = clock ?? DateTime.now;

  static const Uuid _uuid = Uuid();

  final BackupImportPort _port;
  final BackupCodec _codec;
  final PendingRestoreStore _restores;
  final DateTime Function() _clock;

  @override
  Future<List<int>> createBackup({
    required String password,
    required String appVersion,
  }) async {
    BackupCodec.validatePassword(password);
    final accounts = await _port.exportAccounts();
    final secretCopies = <Uint8List>[];
    try {
      final transferableAccounts = <Map<String, Object?>>[];
      for (final account in accounts) {
        final secret = account.secret.copy();
        secretCopies.add(secret);
        transferableAccounts.add(<String, Object?>{
          'issuer': account.issuer,
          'accountName': account.accountName,
          'algorithm': account.config.algorithm.index,
          'digits': account.config.digits,
          'period': account.config.period,
          't0': account.config.t0Seconds,
          'sortIndex': account.sortIndex,
          'secret': secret,
        });
      }
      final request = <String, Object?>{
        'password': password,
        'appVersion': appVersion,
        'params': _codec.params.toJson(),
        'accounts': transferableAccounts,
        'nowMicros': _clock().toUtc().microsecondsSinceEpoch,
      };
      return await Isolate.run(() => encodeBackupInIsolate(request));
    } finally {
      for (final secret in secretCopies) {
        secret.fillRange(0, secret.length, 0);
      }
      for (final account in accounts) {
        account.dispose();
      }
    }
  }

  @override
  Future<RestorePreview> inspectBackup({
    required List<int> bytes,
    required String password,
  }) async {
    if (bytes.length > BackupCodec.maxFileBytes) {
      throw const BackupException(BackupError.tooLarge);
    }
    BackupCodec.validatePassword(password);
    final request = <String, Object?>{
      'fileBytes': Uint8List.fromList(bytes),
      'password': password,
      'params': _codec.params.toJson(),
    };
    final decoded = await Isolate.run(() => decodeBackupInIsolate(request));
    final accounts = decoded.accounts;
    String? token;
    try {
      token = _restores.put(accounts);
      final previews = <RestoreAccountPreview>[];
      for (final account in accounts) {
        final duplicate = await _port.identityExists(
          issuer: account.issuer,
          accountName: account.accountName,
        );
        previews.add(
          RestoreAccountPreview(
            previewId: _uuid.v4(),
            issuer: account.issuer,
            accountName: account.accountName,
            config: account.config,
            duplicate: duplicate,
          ),
        );
      }
      return RestorePreview(
        token: token,
        createdAt: decoded.createdAt,
        accounts: previews,
      );
    } catch (_) {
      if (token != null) {
        _restores.discard(token);
      } else {
        for (final account in accounts) {
          account.dispose();
        }
      }
      rethrow;
    }
  }

  @override
  Future<RestoreResult> applyRestore({
    required String restoreToken,
    required DuplicateStrategy strategy,
  }) async {
    final List<BackupAccountSecret>? accounts = _restores.take(restoreToken);
    if (accounts == null) {
      throw const BackupException(BackupError.invalidContent);
    }
    try {
      return await _port.importAccounts(accounts: accounts, strategy: strategy);
    } finally {
      for (final account in accounts) {
        account.dispose();
      }
    }
  }

  @override
  void discardRestore(String restoreToken) {
    _restores.discard(restoreToken);
  }
}
