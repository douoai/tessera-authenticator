import 'dart:async';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:tessera_authenticator/app_dependencies.dart';
import 'package:tessera_authenticator/core/logging/secure_logger.dart';
import 'package:tessera_authenticator/core/platform/biometric_service_impl.dart';
import 'package:tessera_authenticator/core/platform/clipboard_service_impl.dart';
import 'package:tessera_authenticator/core/platform/screen_security_impl.dart';
import 'package:tessera_authenticator/core/time/monotonic_clock.dart';
import 'package:tessera_authenticator/core/time/sntp_client.dart';
import 'package:tessera_authenticator/core/time/time_source.dart';
import 'package:tessera_authenticator/data/backup/backup_service_impl.dart';
import 'package:tessera_authenticator/data/db/database_opener.dart';
import 'package:tessera_authenticator/data/repositories/account_repository_impl.dart';
import 'package:tessera_authenticator/data/repositories/local_data_eraser.dart';
import 'package:tessera_authenticator/data/repositories/vault_controller_impl.dart';
import 'package:tessera_authenticator/data/security/identity_hasher.dart';
import 'package:tessera_authenticator/data/security/key_manager.dart';
import 'package:tessera_authenticator/data/security/secret_draft_store.dart';
import 'package:tessera_authenticator/data/security/secret_vault.dart';
import 'package:tessera_authenticator/data/settings/settings_repository_impl.dart';
import 'package:tessera_authenticator/data/settings/time_offset_store_impl.dart';
import 'package:tessera_authenticator/di/service_locator.dart';
import 'package:tessera_authenticator/domain/usecases/backup_use_cases.dart';
import 'package:tessera_authenticator/domain/usecases/prepare_account_use_case.dart';
import 'package:tessera_authenticator/domain/usecases/preview_draft_code_use_case.dart';

/// Opens storage, wires repositories, and returns the immutable dependency graph.
///
/// Network time synchronization is deliberately not awaited here; the app starts
/// instantly and keeps working offline with the cached or device time.
Future<AppDependencies> bootstrapDependencies() async {
  final logger = SecureLogger();
  final database = openAppDatabase();
  final settingsRepository = SettingsRepositoryImpl(database: database);
  final initialSettings = await settingsRepository.load();

  final keyStore = FlutterSecureKeyValueStore();
  final keyManager = KeyManager(store: keyStore);
  final vault = SecretVault(database: database, keyManager: keyManager);
  final drafts = SecretDraftStore();
  final hasher = IdentityHasher(keyManager: keyManager);
  final repository = AccountRepositoryImpl(
    database: database,
    vault: vault,
    drafts: drafts,
    hasher: hasher,
  );
  final vaultController = VaultControllerImpl(vault: vault);
  final backupService = BackupServiceImpl(port: repository);
  final eraser = LocalDataEraser(
    database: database,
    keyManager: keyManager,
    vault: vault,
    drafts: drafts,
  );

  final monotonicClock = StopwatchMonotonicClock();
  final timeSource = TimeSource(
    monotonic: monotonicClock,
    sntp: SntpClient(transport: const UdpSntpTransport()),
    store: TimeOffsetStoreImpl(database: database),
  );
  await timeSource.initialize();

  final appVersion = await _readAppVersion();

  final dependencies = AppDependencies(
    database: database,
    accounts: repository,
    settingsRepository: settingsRepository,
    vault: vaultController,
    backup: backupService,
    timeSource: timeSource,
    biometrics: LocalAuthBiometricService(),
    screenSecurity: MethodChannelScreenSecurity(),
    clipboard: ClipboardServiceImpl(),
    logger: logger,
    monotonicClock: monotonicClock,
    prepareAccount: PrepareAccountUseCase(accounts: repository),
    previewDraftCode: PreviewDraftCodeUseCase(accounts: repository),
    createBackup: CreateBackupUseCase(backup: backupService),
    inspectBackup: InspectBackupUseCase(backup: backupService),
    restoreBackup: RestoreBackupUseCase(backup: backupService),
    eraser: eraser,
    appVersion: appVersion,
    initialSettings: initialSettings,
  );
  registerAppDependencies(dependencies);
  return resolveAppDependencies();
}

Future<String> _readAppVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return info.version.isEmpty ? '1.0.0' : info.version;
  } catch (_) {
    return '1.0.0';
  }
}
