import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tessera_authenticator/app_dependencies.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/app_gate.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/home/accounts_cubit.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/lock/privacy_shield.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';
import 'package:tessera_authenticator/presentation/theme/app_theme.dart';

/// Root application widget. Owns the cubits for the process lifetime.
final class TesseraApp extends StatefulWidget {
  const TesseraApp({required this.dependencies, super.key});

  final AppDependencies dependencies;

  @override
  State<TesseraApp> createState() => _TesseraAppState();
}

class _TesseraAppState extends State<TesseraApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final SettingsCubit _settingsCubit;
  late final AuthCubit _authCubit;
  late final AccountsCubit _accountsCubit;

  @override
  void initState() {
    super.initState();
    final deps = widget.dependencies;
    _settingsCubit = SettingsCubit(
      repository: deps.settingsRepository,
      screenSecurity: deps.screenSecurity,
      initial: deps.initialSettings,
    );
    _authCubit = AuthCubit(
      vault: deps.vault,
      settingsRepository: deps.settingsRepository,
      biometrics: deps.biometrics,
      screenSecurity: deps.screenSecurity,
      monotonicClock: deps.monotonicClock,
      logger: deps.logger,
    );
    _accountsCubit = AccountsCubit(
      repository: deps.accounts,
      timeSource: deps.timeSource,
      initialSortOrder: deps.initialSettings.sortOrder,
    );
  }

  @override
  void dispose() {
    unawaited(_accountsCubit.close());
    unawaited(_authCubit.close());
    unawaited(_settingsCubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: widget.dependencies,
      navigatorKey: _navigatorKey,
      child: MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<SettingsCubit>.value(value: _settingsCubit),
          BlocProvider<AuthCubit>.value(value: _authCubit),
          BlocProvider<AccountsCubit>.value(value: _accountsCubit),
        ],
        child: BlocListener<SettingsCubit, AppSettings>(
          listener: (context, settings) {
            _authCubit.applySettings(settings);
            // Keeps the live list in step with the persisted preference, no
            // matter which surface changed it.
            _accountsCubit.setSortMode(settings.sortOrder);
          },
          child: BlocListener<AuthCubit, AuthState>(
            listenWhen: (previous, next) =>
                previous.status != next.status &&
                (next.status == AuthStatus.locked ||
                    next.status == AuthStatus.failed),
            listener: (context, state) {
              _navigatorKey.currentState?.popUntil((route) => route.isFirst);
            },
            child: BlocBuilder<SettingsCubit, AppSettings>(
              builder: (context, settings) {
                return MaterialApp(
                  navigatorKey: _navigatorKey,
                  debugShowCheckedModeBanner: false,
                  onGenerateTitle: (context) =>
                      AppLocalizations.of(context).appName,
                  locale: _localeFor(settings.language),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  theme: AppTheme.light(),
                  darkTheme: AppTheme.dark(),
                  themeMode: _themeModeFor(settings.themeMode),
                  themeAnimationDuration: const Duration(milliseconds: 320),
                  themeAnimationCurve: Curves.easeInOutCubic,
                  home: const AppGate(),
                  builder: (context, child) {
                    return BlocBuilder<AuthCubit, AuthState>(
                      buildWhen: (previous, next) =>
                          previous.privacyShield != next.privacyShield,
                      builder: (context, auth) {
                        return Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            child ?? const SizedBox.shrink(),
                            if (auth.privacyShield)
                              const Positioned.fill(child: PrivacyShield()),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Locale? _localeFor(AppLanguage language) {
    return switch (language) {
      AppLanguage.system => null,
      AppLanguage.english => const Locale('en'),
      AppLanguage.chinese => const Locale('zh'),
    };
  }

  ThemeMode _themeModeFor(AppThemeMode mode) {
    return switch (mode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    };
  }
}
