import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/app_dependencies.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/logging/secure_logger.dart';
import 'package:tessera_authenticator/core/platform/biometric_service.dart';
import 'package:tessera_authenticator/core/platform/clipboard_service.dart';
import 'package:tessera_authenticator/core/platform/screen_security.dart';
import 'package:tessera_authenticator/core/time/monotonic_clock.dart';
import 'package:tessera_authenticator/core/time/sntp_client.dart';
import 'package:tessera_authenticator/core/time/time_source.dart';
import 'package:tessera_authenticator/data/backup/backup_service_impl.dart';
import 'package:tessera_authenticator/data/db/app_database.dart';
import 'package:tessera_authenticator/data/repositories/account_repository_impl.dart';
import 'package:tessera_authenticator/data/repositories/local_data_eraser.dart';
import 'package:tessera_authenticator/data/repositories/vault_controller_impl.dart';
import 'package:tessera_authenticator/data/security/identity_hasher.dart';
import 'package:tessera_authenticator/data/security/key_manager.dart';
import 'package:tessera_authenticator/data/security/secret_draft_store.dart';
import 'package:tessera_authenticator/data/security/secret_vault.dart';
import 'package:tessera_authenticator/data/settings/settings_repository_impl.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/entities/pending_account.dart';
import 'package:tessera_authenticator/domain/usecases/backup_use_cases.dart';
import 'package:tessera_authenticator/domain/usecases/prepare_account_use_case.dart';
import 'package:tessera_authenticator/domain/usecases/preview_draft_code_use_case.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/home/accounts_cubit.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';
import 'package:tessera_authenticator/presentation/theme/app_theme.dart';

import 'in_memory_secure_store.dart';

final class FakeBiometricService implements BiometricService {
  BiometricAvailability availabilityResult = const BiometricAvailability(
    deviceSupported: true,
    biometrics: <BiometricKind>[BiometricKind.fingerprint],
    canUseDeviceCredential: true,
  );
  BiometricError? failWith;
  int authenticateCalls = 0;
  bool lastBiometricOnly = false;

  @override
  Future<BiometricAvailability> availability() async => availabilityResult;

  @override
  Future<void> authenticate({
    required String reason,
    required bool biometricOnly,
  }) async {
    authenticateCalls++;
    lastBiometricOnly = biometricOnly;
    final failure = failWith;
    if (failure != null) {
      throw BiometricException(failure);
    }
  }
}

final class FakeScreenSecurity implements ScreenSecurity {
  @override
  bool? appliedValue;

  @override
  Future<void> setSecure(bool enabled) async {
    appliedValue = enabled;
  }
}

final class FakeClipboardService implements ClipboardService {
  final List<String> copied = <String>[];
  final List<bool> autoClearPolicies = <bool>[];

  /// When set, every copy throws this instead of recording a value.
  Object? throwOnCopy;

  @override
  Future<void> copySensitive(
    String value, {
    Duration? autoClearAfter,
    bool autoClear = true,
  }) async {
    final Object? failure = throwOnCopy;
    if (failure != null) {
      throw failure;
    }
    copied.add(value);
    autoClearPolicies.add(autoClear);
  }
}

final class FakeTimeSyncProvider implements TimeSyncProvider {
  @override
  Future<SntpResponse> fetch() async {
    throw const TimeSyncException('sntp_unreachable');
  }
}

final class FakeMonotonicClock implements MonotonicClock {
  @override
  Duration elapsed = Duration.zero;

  void advance(Duration delta) {
    elapsed += delta;
  }
}

/// Small end-to-end test harness with real crypto, an in-memory database, and
/// fake platform services.
final class TestHarness {
  TestHarness._();

  static const String defaultSecretAscii = '12345678901234567890';
  static final DateTime fixedNow = DateTime.utc(2026, 3, 1, 12, 0, 15);

  late final AppDatabase database;
  late final InMemorySecureKeyValueStore secureStore;
  late final KeyManager keyManager;
  late final SecretVault vault;
  late final SecretDraftStore drafts;
  late final AccountRepositoryImpl repository;
  late final BackupServiceImpl backup;
  late final SettingsRepositoryImpl settingsRepository;
  late final FakeMonotonicClock monotonic;
  late final TimeSource timeSource;
  late final FakeBiometricService biometrics;
  late final FakeScreenSecurity screenSecurity;
  late final FakeClipboardService clipboard;
  late final LocalDataEraser eraser;
  late final AppDependencies dependencies;
  late final SettingsCubit settingsCubit;
  late final AuthCubit authCubit;
  late final AccountsCubit accountsCubit;
  late final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static Future<TestHarness> create({AppSettings? settings}) async {
    final harness = TestHarness._();
    final initialSettings = settings ?? const AppSettings();
    harness.database = AppDatabase(NativeDatabase.memory());
    harness.secureStore = InMemorySecureKeyValueStore();
    harness.keyManager = KeyManager(store: harness.secureStore);
    harness.vault = SecretVault(
      database: harness.database,
      keyManager: harness.keyManager,
    );
    harness.drafts = SecretDraftStore();
    harness.repository = AccountRepositoryImpl(
      database: harness.database,
      vault: harness.vault,
      drafts: harness.drafts,
      hasher: IdentityHasher(keyManager: harness.keyManager),
      clock: () => fixedNow,
    );
    harness.backup = BackupServiceImpl(port: harness.repository);
    harness.settingsRepository = SettingsRepositoryImpl(
      database: harness.database,
    );
    await harness.settingsRepository.save(initialSettings);
    await harness.vault.load();
    harness.monotonic = FakeMonotonicClock();
    harness.timeSource = TimeSource(
      monotonic: harness.monotonic,
      sntp: FakeTimeSyncProvider(),
      wallClock: () => fixedNow,
      tickInterval: const Duration(milliseconds: 250),
    );
    harness.biometrics = FakeBiometricService();
    harness.screenSecurity = FakeScreenSecurity();
    harness.clipboard = FakeClipboardService();
    harness.eraser = LocalDataEraser(
      database: harness.database,
      keyManager: harness.keyManager,
      vault: harness.vault,
      drafts: harness.drafts,
    );
    final prepare = PrepareAccountUseCase(accounts: harness.repository);
    harness.dependencies = AppDependencies(
      database: harness.database,
      accounts: harness.repository,
      settingsRepository: harness.settingsRepository,
      vault: VaultControllerImpl(vault: harness.vault),
      backup: harness.backup,
      timeSource: harness.timeSource,
      biometrics: harness.biometrics,
      screenSecurity: harness.screenSecurity,
      clipboard: harness.clipboard,
      logger: SecureLogger(enabled: false),
      monotonicClock: harness.monotonic,
      prepareAccount: prepare,
      previewDraftCode: PreviewDraftCodeUseCase(accounts: harness.repository),
      createBackup: CreateBackupUseCase(backup: harness.backup),
      inspectBackup: InspectBackupUseCase(backup: harness.backup),
      restoreBackup: RestoreBackupUseCase(backup: harness.backup),
      eraser: harness.eraser,
      appVersion: '1.0.0-test',
      initialSettings: initialSettings,
    );
    harness.settingsCubit = SettingsCubit(
      repository: harness.settingsRepository,
      screenSecurity: harness.screenSecurity,
      initial: initialSettings,
    );
    harness.authCubit = AuthCubit(
      vault: harness.dependencies.vault,
      settingsRepository: harness.settingsRepository,
      biometrics: harness.biometrics,
      screenSecurity: harness.screenSecurity,
      monotonicClock: harness.monotonic,
      logger: SecureLogger(enabled: false),
    );
    harness.accountsCubit = AccountsCubit(
      repository: harness.repository,
      timeSource: harness.timeSource,
      initialSortOrder: initialSettings.sortOrder,
    );
    return harness;
  }

  Future<AccountSummary> seedAccount({
    String issuer = 'Example',
    String accountName = 'alice@example.com',
    String secretAscii = defaultSecretAscii,
    OtpConfig config = const OtpConfig(),
  }) async {
    final draftId = await repository.putSecretDraft(
      SecretBytes(utf8.encode(secretAscii)),
    );
    final summary = await repository.addFromDraft(
      PendingAccount(
        draftId: draftId,
        issuer: issuer,
        accountName: accountName,
        config: config,
        source: AccountSource.manual,
      ),
    );
    await accountsCubit.reload();
    return summary;
  }

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    Locale locale = const Locale('en'),
    double textScale = 1,
    ThemeMode themeMode = ThemeMode.light,
    bool settle = false,
  }) async {
    final mediaQuery = MediaQueryData(
      size: const Size(400, 800),
      textScaler: TextScaler.linear(textScale),
      devicePixelRatio: 1,
    );
    await tester.pumpWidget(
      AppScope(
        dependencies: dependencies,
        navigatorKey: navigatorKey,
        child: MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<SettingsCubit>.value(value: settingsCubit),
            BlocProvider<AuthCubit>.value(value: authCubit),
            BlocProvider<AccountsCubit>.value(value: accountsCubit),
          ],
          child: MaterialApp(
            navigatorKey: navigatorKey,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeMode,
            home: MediaQuery(data: mediaQuery, child: screen),
          ),
        ),
      ),
    );
    await tester.pump();
    if (settle) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> dispose() async {
    await accountsCubit.stop();
    await authCubit.close();
    await settingsCubit.close();
    await accountsCubit.close();
    await timeSource.dispose();
    await vault.lock();
    await database.close();
  }
}

/// Asserts a grouped one-time code is on screen.
///
/// Codes are rendered as one [Text] per group, so callers pass the grouped
/// form (for example `123 456`) rather than the raw digits.
void expectGroupedCode(WidgetTester tester, String grouped) {
  for (final String group in grouped.split(' ')) {
    expect(find.text(group), findsOneWidget);
  }
}
