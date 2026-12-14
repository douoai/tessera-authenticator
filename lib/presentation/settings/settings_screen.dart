import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/backup/backup_screen.dart';
import 'package:tessera_authenticator/presentation/backup/restore_screen.dart';
import 'package:tessera_authenticator/presentation/home/accounts_cubit.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/settings/about_screen.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';
import 'package:tessera_authenticator/presentation/settings/widgets/settings_section.dart';
import 'package:tessera_authenticator/presentation/settings/widgets/time_status_card.dart';
import 'package:tessera_authenticator/presentation/shared/error_text.dart';

/// All user preferences, live time status, and local data management.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _lockBusy = false;
  bool _biometricBusy = false;
  bool _clearBusy = false;

  /// Prompts for device authentication.
  ///
  /// Returns `true` only after a successful authentication. Every failure is
  /// reported locally and never enables a protected setting.
  Future<bool> _authenticate(
    AppLocalizations l10n, {
    bool biometricOnly = false,
  }) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final deps = AppScope.of(context).dependencies;
    try {
      await deps.biometrics.authenticate(
        reason: l10n.settingsBiometricEnableBody,
        biometricOnly: biometricOnly,
      );
      return true;
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
      return false;
    }
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  Future<void> _setLock(bool value) async {
    if (_lockBusy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SettingsCubit settingsCubit = context.read<SettingsCubit>();
    setState(() => _lockBusy = true);
    try {
      if (!await _authenticate(l10n)) {
        return;
      }
      if (!value) {
        if (!mounted) {
          return;
        }
        final bool confirmed = await _confirm(
          title: l10n.settingsLockDisableTitle,
          body: l10n.settingsLockDisableBody,
          confirmLabel: l10n.actionContinue,
        );
        if (!confirmed) {
          return;
        }
      }
      await settingsCubit.setLockEnabled(value);
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    } finally {
      if (mounted) {
        setState(() => _lockBusy = false);
      }
    }
  }

  Future<void> _setBiometricOnly(bool value) async {
    if (_biometricBusy || _lockBusy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SettingsCubit settingsCubit = context.read<SettingsCubit>();
    final AuthCubit authCubit = context.read<AuthCubit>();
    if (value && !authCubit.state.availability.hasBiometrics) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.settingsBiometricOnlyUnavailable)),
      );
      return;
    }
    setState(() => _biometricBusy = true);
    try {
      // Enabling the stricter mode proves that biometrics actually work on
      // this device; otherwise a PIN-only device could lock itself out.
      if (!await _authenticate(l10n, biometricOnly: value)) {
        return;
      }
      await settingsCubit.setBiometricOnly(value);
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    } finally {
      if (mounted) {
        setState(() => _biometricBusy = false);
      }
    }
  }

  Future<void> _setScreenProtection(bool value) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SettingsCubit settingsCubit = context.read<SettingsCubit>();
    final deps = AppScope.of(context).dependencies;
    try {
      await settingsCubit.setScreenProtection(value);
      if (deps.screenSecurity.appliedValue == null) {
        await settingsCubit.setScreenProtection(!value);
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text(l10n.settingsScreenProtectionUnavailable)),
          );
        }
      }
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    }
  }

  /// Runs a persistence action and reports any failure without crashing.
  Future<void> _guard(Future<void> Function() action) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    }
  }

  Future<void> _clearData() async {
    if (_clearBusy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SettingsCubit settingsCubit = context.read<SettingsCubit>();
    final AuthCubit authCubit = context.read<AuthCubit>();
    final AccountsCubit accountsCubit = context.read<AccountsCubit>();
    final deps = AppScope.of(context).dependencies;
    setState(() => _clearBusy = true);
    try {
      if (settingsCubit.state.lockEnabled) {
        if (!await _authenticate(l10n)) {
          return;
        }
      }
      if (!mounted) {
        return;
      }
      final bool confirmed = await _confirm(
        title: l10n.settingsClearDataTitle,
        body: l10n.settingsClearDataBody,
        confirmLabel: l10n.settingsClearDataConfirm,
      );
      if (!confirmed) {
        return;
      }
      await deps.eraser.eraseAll();
      await authCubit.initialize();
      await settingsCubit.reload();
      try {
        await accountsCubit.reload();
      } catch (_) {
        // The vault is locked after a full erase; the next unlock reloads the
        // empty account list. Nothing else depends on this call succeeding.
      }
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(l10n.settingsCleared)));
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    } finally {
      if (mounted) {
        setState(() => _clearBusy = false);
      }
    }
  }

  void _openBackup() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return const BackupScreen();
          },
        ),
      ),
    );
  }

  void _openRestore() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return const RestoreScreen();
          },
        ),
      ),
    );
  }

  void _openAbout() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return const AboutScreen();
          },
        ),
      ),
    );
  }

  List<DropdownMenuItem<AutoLockDelay>> _autoLockItems(AppLocalizations l10n) {
    return <DropdownMenuItem<AutoLockDelay>>[
      DropdownMenuItem<AutoLockDelay>(
        value: AutoLockDelay.immediately,
        child: Text(l10n.settingsAutoLockImmediate),
      ),
      DropdownMenuItem<AutoLockDelay>(
        value: AutoLockDelay.thirtySeconds,
        child: Text(l10n.settingsAutoLock30s),
      ),
      DropdownMenuItem<AutoLockDelay>(
        value: AutoLockDelay.oneMinute,
        child: Text(l10n.settingsAutoLock1m),
      ),
      DropdownMenuItem<AutoLockDelay>(
        value: AutoLockDelay.fiveMinutes,
        child: Text(l10n.settingsAutoLock5m),
      ),
      DropdownMenuItem<AutoLockDelay>(
        value: AutoLockDelay.never,
        child: Text(l10n.settingsAutoLockNever),
      ),
    ];
  }

  List<DropdownMenuItem<AppThemeMode>> _themeItems(AppLocalizations l10n) {
    return <DropdownMenuItem<AppThemeMode>>[
      DropdownMenuItem<AppThemeMode>(
        value: AppThemeMode.system,
        child: Text(l10n.settingsThemeSystem),
      ),
      DropdownMenuItem<AppThemeMode>(
        value: AppThemeMode.light,
        child: Text(l10n.settingsThemeLight),
      ),
      DropdownMenuItem<AppThemeMode>(
        value: AppThemeMode.dark,
        child: Text(l10n.settingsThemeDark),
      ),
    ];
  }

  List<DropdownMenuItem<AppLanguage>> _languageItems(AppLocalizations l10n) {
    return <DropdownMenuItem<AppLanguage>>[
      DropdownMenuItem<AppLanguage>(
        value: AppLanguage.system,
        child: Text(l10n.settingsLanguageSystem),
      ),
      DropdownMenuItem<AppLanguage>(
        value: AppLanguage.english,
        child: Text(l10n.settingsLanguageEnglish),
      ),
      DropdownMenuItem<AppLanguage>(
        value: AppLanguage.chinese,
        child: Text(l10n.settingsLanguageChinese),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppSettings settings = context.watch<SettingsCubit>().state;
    final authAvailability = context.watch<AuthCubit>().state.availability;
    final bool canAuthenticate = authAvailability.canAuthenticate;
    final bool hasBiometrics = authAvailability.hasBiometrics;
    final deps = AppScope.of(context).dependencies;
    final SettingsCubit settingsCubit = context.read<SettingsCubit>();
    final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SettingsSection(
                title: l10n.settingsSecurity,
                children: <Widget>[
                  SwitchListTile(
                    key: const ValueKey<String>('settings_app_lock_switch'),
                    secondary: const Icon(Icons.lock_outline_rounded),
                    title: Text(l10n.settingsAppLock),
                    subtitle: Text(l10n.settingsAppLockSubtitle),
                    value: settings.lockEnabled,
                    onChanged: canAuthenticate && !_lockBusy
                        ? (bool value) {
                            unawaited(_setLock(value));
                          }
                        : null,
                  ),
                  if (!canAuthenticate)
                    ListTile(
                      leading: Icon(
                        Icons.warning_amber_rounded,
                        color: scheme.error,
                      ),
                      title: Text(
                        l10n.settingsNoAuthWarning,
                        style: TextStyle(color: scheme.error),
                      ),
                    ),
                  if (settings.lockEnabled)
                    SwitchListTile(
                      key: const ValueKey<String>(
                        'settings_biometric_only_switch',
                      ),
                      secondary: const Icon(Icons.fingerprint_rounded),
                      title: Text(l10n.settingsBiometricOnly),
                      subtitle: Text(
                        !hasBiometrics
                            ? l10n.settingsBiometricOnlyUnavailable
                            : settings.biometricOnly
                            ? l10n.settingsBiometricOnlyWarning
                            : l10n.settingsBiometricOnlySubtitle,
                      ),
                      value: settings.biometricOnly,
                      onChanged: _biometricBusy || _lockBusy || !hasBiometrics
                          ? null
                          : (bool value) {
                              unawaited(_setBiometricOnly(value));
                            },
                    ),
                  if (settings.lockEnabled)
                    SettingsDropdownRow<AutoLockDelay>(
                      dropdownKey: const ValueKey<String>(
                        'settings_auto_lock_dropdown',
                      ),
                      icon: Icons.timer_outlined,
                      label: l10n.settingsAutoLock,
                      value: settings.autoLock,
                      items: _autoLockItems(l10n),
                      onChanged: (AutoLockDelay? value) {
                        if (value == null) {
                          return;
                        }
                        unawaited(
                          _guard(() => settingsCubit.setAutoLock(value)),
                        );
                      },
                    ),
                  SwitchListTile(
                    key: const ValueKey<String>(
                      'settings_screen_protection_switch',
                    ),
                    secondary: const Icon(Icons.screenshot_monitor_rounded),
                    title: Text(
                      isIOS
                          ? l10n.settingsScreenProtectionIos
                          : l10n.settingsScreenProtection,
                    ),
                    subtitle: Text(
                      isIOS
                          ? l10n.settingsScreenProtectionSubtitleIos
                          : l10n.settingsScreenProtectionSubtitle,
                    ),
                    value: settings.screenProtection,
                    onChanged: (bool value) {
                      unawaited(_setScreenProtection(value));
                    },
                  ),
                  SwitchListTile(
                    key: const ValueKey<String>('settings_clipboard_switch'),
                    secondary: const Icon(Icons.content_paste_off_rounded),
                    title: Text(l10n.settingsClipboardClear),
                    subtitle: Text(l10n.settingsClipboardClearSubtitle),
                    value: settings.clipboardAutoClear,
                    onChanged: (bool value) {
                      unawaited(
                        _guard(
                          () => settingsCubit.setClipboardAutoClear(value),
                        ),
                      );
                    },
                  ),
                ],
              ),
              SettingsSection(
                title: l10n.settingsAppearance,
                children: <Widget>[
                  SettingsDropdownRow<AppThemeMode>(
                    dropdownKey: const ValueKey<String>(
                      'settings_theme_dropdown',
                    ),
                    icon: Icons.palette_outlined,
                    label: l10n.settingsTheme,
                    value: settings.themeMode,
                    items: _themeItems(l10n),
                    onChanged: (AppThemeMode? value) {
                      if (value == null) {
                        return;
                      }
                      unawaited(
                        _guard(() => settingsCubit.setThemeMode(value)),
                      );
                    },
                  ),
                  SettingsDropdownRow<AppLanguage>(
                    dropdownKey: const ValueKey<String>(
                      'settings_language_dropdown',
                    ),
                    icon: Icons.translate_rounded,
                    label: l10n.settingsLanguage,
                    value: settings.language,
                    items: _languageItems(l10n),
                    onChanged: (AppLanguage? value) {
                      if (value == null) {
                        return;
                      }
                      unawaited(_guard(() => settingsCubit.setLanguage(value)));
                    },
                  ),
                ],
              ),
              SettingsSection(
                title: l10n.settingsData,
                children: <Widget>[
                  ListTile(
                    key: const ValueKey<String>('settings_backup_tile'),
                    leading: const Icon(Icons.save_alt_rounded),
                    title: Text(l10n.settingsBackup),
                    subtitle: Text(l10n.settingsBackupSubtitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openBackup,
                  ),
                  ListTile(
                    key: const ValueKey<String>('settings_restore_tile'),
                    leading: const Icon(Icons.settings_backup_restore_rounded),
                    title: Text(l10n.settingsRestore),
                    subtitle: Text(l10n.settingsRestoreSubtitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openRestore,
                  ),
                ],
              ),
              SettingsSection(
                title: l10n.settingsDangerZone,
                children: <Widget>[
                  ListTile(
                    key: const ValueKey<String>('settings_clear_data_tile'),
                    leading: Icon(
                      Icons.delete_forever_outlined,
                      color: scheme.error,
                    ),
                    title: Text(
                      l10n.settingsClearData,
                      style: TextStyle(color: scheme.error),
                    ),
                    subtitle: Text(l10n.settingsClearDataSubtitle),
                    trailing: _clearBusy
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: _clearBusy ? null : () => unawaited(_clearData()),
                  ),
                ],
              ),
              SettingsSection(
                title: l10n.settingsTime,
                children: <Widget>[TimeStatusCard(timeSource: deps.timeSource)],
              ),
              SettingsSection(
                title: l10n.settingsAbout,
                children: <Widget>[
                  ListTile(
                    key: const ValueKey<String>('settings_about_tile'),
                    leading: const Icon(Icons.info_outline_rounded),
                    title: Text(l10n.settingsAbout),
                    subtitle: Text('${l10n.labelVersion} ${deps.appVersion}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openAbout,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
