import 'package:tessera_authenticator/core/logging/secure_logger.dart';
import 'package:tessera_authenticator/core/platform/biometric_service.dart';
import 'package:tessera_authenticator/core/platform/clipboard_service.dart';
import 'package:tessera_authenticator/core/platform/screen_security.dart';
import 'package:tessera_authenticator/core/time/monotonic_clock.dart';
import 'package:tessera_authenticator/core/time/time_source.dart';
import 'package:tessera_authenticator/data/db/app_database.dart';
import 'package:tessera_authenticator/data/repositories/local_data_eraser.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/domain/repositories/account_repository.dart';
import 'package:tessera_authenticator/domain/repositories/backup_service.dart';
import 'package:tessera_authenticator/domain/repositories/settings_repository.dart';
import 'package:tessera_authenticator/domain/services/vault_controller.dart';
import 'package:tessera_authenticator/domain/usecases/backup_use_cases.dart';
import 'package:tessera_authenticator/domain/usecases/prepare_account_use_case.dart';
import 'package:tessera_authenticator/domain/usecases/preview_draft_code_use_case.dart';

/// Immutable composition root handed to the widget tree.
final class AppDependencies {
  const AppDependencies({
    required this.database,
    required this.accounts,
    required this.settingsRepository,
    required this.vault,
    required this.backup,
    required this.timeSource,
    required this.biometrics,
    required this.screenSecurity,
    required this.clipboard,
    required this.logger,
    required this.monotonicClock,
    required this.prepareAccount,
    required this.previewDraftCode,
    required this.createBackup,
    required this.inspectBackup,
    required this.restoreBackup,
    required this.eraser,
    required this.appVersion,
    required this.initialSettings,
  });

  final AppDatabase database;
  final AccountRepository accounts;
  final SettingsRepository settingsRepository;
  final VaultController vault;
  final BackupService backup;
  final TimeSource timeSource;
  final BiometricService biometrics;
  final ScreenSecurity screenSecurity;
  final ClipboardService clipboard;
  final SecureLogger logger;
  final MonotonicClock monotonicClock;
  final PrepareAccountUseCase prepareAccount;
  final PreviewDraftCodeUseCase previewDraftCode;
  final CreateBackupUseCase createBackup;
  final InspectBackupUseCase inspectBackup;
  final RestoreBackupUseCase restoreBackup;
  final LocalDataEraser eraser;
  final String appVersion;
  final AppSettings initialSettings;
}
