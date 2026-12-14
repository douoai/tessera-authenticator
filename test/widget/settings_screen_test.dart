import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/app_dependencies.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/core/platform/biometric_service.dart';
import 'package:tessera_authenticator/core/platform/screen_security.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations_en.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/home/accounts_cubit.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';
import 'package:tessera_authenticator/presentation/settings/settings_screen.dart';
import 'package:tessera_authenticator/presentation/settings/widgets/settings_section.dart';
import 'package:tessera_authenticator/presentation/theme/app_theme.dart';

import '../helpers/test_harness.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

/// A platform boundary that never reports a successfully applied value.
final class _UnsupportedScreenSecurity implements ScreenSecurity {
  @override
  bool? appliedValue;

  @override
  Future<void> setSecure(bool enabled) async {}
}

Future<void> _flush(WidgetTester tester) async {
  for (int index = 0; index < 6; index++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> _pumpSettings(
  WidgetTester tester,
  TestHarness harness, {
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  await harness.pump(
    tester,
    const SettingsScreen(),
    textScale: textScale,
    themeMode: themeMode,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

Future<void> _pumpWith(
  WidgetTester tester,
  TestHarness harness, {
  required AppDependencies dependencies,
  required SettingsCubit settingsCubit,
  required Widget screen,
}) async {
  const MediaQueryData mediaQuery = MediaQueryData(
    size: Size(400, 800),
    devicePixelRatio: 1,
  );
  await tester.pumpWidget(
    AppScope(
      dependencies: dependencies,
      navigatorKey: harness.navigatorKey,
      child: MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<SettingsCubit>.value(value: settingsCubit),
          BlocProvider<AuthCubit>.value(value: harness.authCubit),
          BlocProvider<AccountsCubit>.value(value: harness.accountsCubit),
        ],
        child: MaterialApp(
          navigatorKey: harness.navigatorKey,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: MediaQuery(data: mediaQuery, child: screen),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  late TestHarness harness;

  setUp(() async {
    harness = await TestHarness.create();
  });

  tearDown(() async {
    await harness.dispose();
  });

  group('SettingsScreen', () {
    testWidgets('renders every grouped section', (WidgetTester tester) async {
      await _pumpSettings(tester, harness);

      expect(find.byType(SettingsSection), findsNWidgets(6));
      expect(find.text(_l10n.settingsSecurity), findsOneWidget);
      expect(find.text(_l10n.settingsAppearance), findsOneWidget);
      expect(find.text(_l10n.settingsData), findsOneWidget);
      expect(find.text(_l10n.settingsDangerZone), findsOneWidget);
      expect(find.text(_l10n.settingsTime), findsOneWidget);
      expect(find.text(_l10n.settingsAbout), findsWidgets);
      expect(find.text(_l10n.settingsAppLock), findsOneWidget);
      expect(find.text(_l10n.settingsTheme), findsOneWidget);
      expect(find.text(_l10n.settingsBackup), findsOneWidget);
      expect(find.text(_l10n.settingsTimeSync), findsOneWidget);
    });

    testWidgets('theme selection is persisted', (WidgetTester tester) async {
      await _pumpSettings(tester, harness);

      final Finder dropdown = find.byKey(
        const ValueKey<String>('settings_theme_dropdown'),
      );
      await tester.ensureVisible(dropdown);
      await tester.pump();
      await tester.tap(dropdown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(_l10n.settingsThemeDark).last);
      await _flush(tester);

      expect(harness.settingsCubit.state.themeMode, AppThemeMode.dark);
      final AppSettings saved = await harness.settingsRepository.load();
      expect(saved.themeMode, AppThemeMode.dark);
    });

    testWidgets('language selection updates state and storage', (
      WidgetTester tester,
    ) async {
      await _pumpSettings(tester, harness);

      final Finder dropdown = find.byKey(
        const ValueKey<String>('settings_language_dropdown'),
      );
      await tester.ensureVisible(dropdown);
      await tester.pump();
      await tester.tap(dropdown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(_l10n.settingsLanguageChinese).last);
      await _flush(tester);

      expect(harness.settingsCubit.state.language, AppLanguage.chinese);
      final AppSettings saved = await harness.settingsRepository.load();
      expect(saved.language, AppLanguage.chinese);
    });

    testWidgets('enabling app lock authenticates before persisting', (
      WidgetTester tester,
    ) async {
      await harness.authCubit.refreshAvailability();
      await _pumpSettings(tester, harness);

      await tester.tap(
        find.byKey(const ValueKey<String>('settings_app_lock_switch')),
      );
      await _flush(tester);

      expect(harness.biometrics.authenticateCalls, 1);
      expect(harness.biometrics.lastBiometricOnly, isFalse);
      expect(harness.settingsCubit.state.lockEnabled, isTrue);
      final SwitchListTile tile = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey<String>('settings_app_lock_switch')),
      );
      expect(tile.value, isTrue);
    });

    testWidgets('failed authentication keeps app lock disabled', (
      WidgetTester tester,
    ) async {
      await harness.authCubit.refreshAvailability();
      harness.biometrics.failWith = BiometricError.cancelled;
      await _pumpSettings(tester, harness);

      await tester.tap(
        find.byKey(const ValueKey<String>('settings_app_lock_switch')),
      );
      await _flush(tester);

      expect(harness.biometrics.authenticateCalls, 1);
      expect(harness.settingsCubit.state.lockEnabled, isFalse);
      final SwitchListTile tile = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey<String>('settings_app_lock_switch')),
      );
      expect(tile.value, isFalse);
      expect(find.text(_l10n.errBiometricCancelled), findsOneWidget);
    });

    testWidgets('unavailable device authentication disables the switch', (
      WidgetTester tester,
    ) async {
      harness.biometrics.availabilityResult =
          const BiometricAvailability.unavailable();
      await harness.authCubit.refreshAvailability();
      await _pumpSettings(tester, harness);

      final SwitchListTile tile = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey<String>('settings_app_lock_switch')),
      );
      expect(tile.onChanged, isNull);
      expect(find.text(_l10n.settingsNoAuthWarning), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('settings_app_lock_switch')),
        warnIfMissed: false,
      );
      await _flush(tester);
      expect(harness.biometrics.authenticateCalls, 0);
      expect(harness.settingsCubit.state.lockEnabled, isFalse);
    });

    testWidgets(
      'biometrics-only cannot be enabled without enrolled biometrics',
      (WidgetTester tester) async {
        harness.biometrics.availabilityResult = const BiometricAvailability(
          deviceSupported: true,
          biometrics: <BiometricKind>[],
          canUseDeviceCredential: true,
        );
        await harness.settingsCubit.setLockEnabled(true);
        await harness.authCubit.refreshAvailability();
        await _pumpSettings(tester, harness);

        final Finder tileFinder = find.byKey(
          const ValueKey<String>('settings_biometric_only_switch'),
        );
        final SwitchListTile tile = tester.widget<SwitchListTile>(tileFinder);
        expect(tile.onChanged, isNull);
        expect(
          find.text(_l10n.settingsBiometricOnlyUnavailable),
          findsOneWidget,
        );

        await tester.tap(tileFinder, warnIfMissed: false);
        await _flush(tester);

        expect(harness.biometrics.authenticateCalls, 0);
        expect(harness.settingsCubit.state.biometricOnly, isFalse);
        final AppSettings saved = await harness.settingsRepository.load();
        expect(saved.biometricOnly, isFalse);
        expect(saved.lockEnabled, isTrue);
      },
    );

    testWidgets('auto-lock selection is persisted', (
      WidgetTester tester,
    ) async {
      await harness.settingsCubit.setLockEnabled(true);
      await _pumpSettings(tester, harness);

      final Finder dropdown = find.byKey(
        const ValueKey<String>('settings_auto_lock_dropdown'),
      );
      await tester.ensureVisible(dropdown);
      await tester.pump();
      await tester.tap(dropdown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(_l10n.settingsAutoLockNever).last);
      await _flush(tester);

      expect(harness.settingsCubit.state.autoLock, AutoLockDelay.never);
      final AppSettings saved = await harness.settingsRepository.load();
      expect(saved.autoLock, AutoLockDelay.never);
    });

    testWidgets('screen protection applies through the platform boundary', (
      WidgetTester tester,
    ) async {
      await _pumpSettings(tester, harness);

      await tester.tap(
        find.byKey(const ValueKey<String>('settings_screen_protection_switch')),
      );
      await _flush(tester);

      expect(harness.settingsCubit.state.screenProtection, isFalse);
      expect(harness.screenSecurity.appliedValue, isFalse);
      expect(
        find.text(_l10n.settingsScreenProtectionUnavailable),
        findsNothing,
      );
    });

    testWidgets('unsupported screen protection reverts the setting', (
      WidgetTester tester,
    ) async {
      final _UnsupportedScreenSecurity screenSecurity =
          _UnsupportedScreenSecurity();
      final AppDependencies base = harness.dependencies;
      final AppDependencies dependencies = AppDependencies(
        database: base.database,
        accounts: base.accounts,
        settingsRepository: base.settingsRepository,
        vault: base.vault,
        backup: base.backup,
        timeSource: base.timeSource,
        biometrics: base.biometrics,
        screenSecurity: screenSecurity,
        clipboard: base.clipboard,
        logger: base.logger,
        monotonicClock: base.monotonicClock,
        prepareAccount: base.prepareAccount,
        previewDraftCode: base.previewDraftCode,
        createBackup: base.createBackup,
        inspectBackup: base.inspectBackup,
        restoreBackup: base.restoreBackup,
        eraser: base.eraser,
        appVersion: base.appVersion,
        initialSettings: base.initialSettings,
      );
      final SettingsCubit settingsCubit = SettingsCubit(
        repository: harness.settingsRepository,
        screenSecurity: screenSecurity,
        initial: harness.settingsCubit.state,
      );
      addTearDown(settingsCubit.close);
      await _pumpWith(
        tester,
        harness,
        dependencies: dependencies,
        settingsCubit: settingsCubit,
        screen: const SettingsScreen(),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      expect(settingsCubit.state.screenProtection, isTrue);
      await tester.tap(
        find.byKey(const ValueKey<String>('settings_screen_protection_switch')),
      );
      await _flush(tester);

      expect(settingsCubit.state.screenProtection, isTrue);
      expect(screenSecurity.appliedValue, isNull);
      expect(
        find.text(_l10n.settingsScreenProtectionUnavailable),
        findsOneWidget,
      );
    });

    testWidgets('clipboard auto-clear toggle is persisted', (
      WidgetTester tester,
    ) async {
      await _pumpSettings(tester, harness);

      await tester.tap(
        find.byKey(const ValueKey<String>('settings_clipboard_switch')),
      );
      await _flush(tester);

      expect(harness.settingsCubit.state.clipboardAutoClear, isFalse);
      final AppSettings saved = await harness.settingsRepository.load();
      expect(saved.clipboardAutoClear, isFalse);
    });

    testWidgets('time card shows status and offset and reports sync failures', (
      WidgetTester tester,
    ) async {
      await _pumpSettings(tester, harness);

      expect(find.text(_l10n.settingsTimeNever), findsOneWidget);

      final Finder syncButton = find.byKey(
        const ValueKey<String>('settings_time_sync_button'),
      );
      await tester.ensureVisible(syncButton);
      await tester.pump();
      await tester.tap(syncButton);
      await _flush(tester);

      expect(tester.takeException(), isNull);
      expect(find.text(_l10n.errTimeSync), findsOneWidget);
      expect(find.text(_l10n.settingsTimeFailed), findsOneWidget);
      expect(find.text(_l10n.settingsTimeOffset(0)), findsOneWidget);
    });

    testWidgets('clearing data erases accounts and resets settings', (
      WidgetTester tester,
    ) async {
      await harness.seedAccount();
      await harness.settingsCubit.setClipboardAutoClear(false);
      await _pumpSettings(tester, harness);

      final Finder clearTile = find.byKey(
        const ValueKey<String>('settings_clear_data_tile'),
      );
      await tester.ensureVisible(clearTile);
      await tester.pump();
      await tester.tap(clearTile);
      await _flush(tester);

      expect(find.text(_l10n.settingsClearDataTitle), findsOneWidget);
      expect(harness.biometrics.authenticateCalls, 0);

      await tester.tap(find.text(_l10n.settingsClearDataConfirm));
      await _flush(tester);

      expect(tester.takeException(), isNull);
      expect(await harness.repository.getAll(), isEmpty);
      expect(harness.settingsCubit.state, const AppSettings());
      final AppSettings saved = await harness.settingsRepository.load();
      expect(saved, const AppSettings());
      expect(find.text(_l10n.settingsCleared), findsOneWidget);
    });

    testWidgets('loads at 2.0 text scale in dark theme without overflow', (
      WidgetTester tester,
    ) async {
      await harness.authCubit.refreshAvailability();
      await _pumpSettings(
        tester,
        harness,
        textScale: 2,
        themeMode: ThemeMode.dark,
      );
      await _flush(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(SettingsSection), findsNWidgets(6));
    });
  });
}
