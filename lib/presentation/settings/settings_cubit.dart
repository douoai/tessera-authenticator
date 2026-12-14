import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/platform/screen_security.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';

/// Holds non-sensitive settings and applies their side effects.
final class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit({
    required SettingsRepository repository,
    required ScreenSecurity screenSecurity,
    required AppSettings initial,
  }) : _repository = repository,
       _screenSecurity = screenSecurity,
       super(initial);

  final SettingsRepository _repository;
  final ScreenSecurity _screenSecurity;

  /// Re-applies platform side effects after startup.
  Future<void> initialize() async {
    await _screenSecurity.setSecure(state.screenProtection);
  }

  /// Re-reads settings from storage (used after a full local erase).
  Future<void> reload() async {
    final settings = await _repository.load();
    await _screenSecurity.setSecure(settings.screenProtection);
    if (!isClosed) {
      emit(settings);
    }
  }

  /// Persists [next], then applies side effects and publishes it.
  ///
  /// Throws when persistence fails; the previous state is kept.
  Future<void> save(AppSettings next) async {
    await _repository.save(next);
    await _screenSecurity.setSecure(next.screenProtection);
    if (!isClosed) {
      emit(next);
    }
  }

  Future<void> setLockEnabled(bool value) {
    // Removing the lock must also drop the stricter biometric-only preference;
    // otherwise re-enabling the lock later would silently skip the PIN fallback
    // without a fresh biometric confirmation.
    return save(
      value
          ? state.copyWith(lockEnabled: true)
          : state.copyWith(lockEnabled: false, biometricOnly: false),
    );
  }

  Future<void> setBiometricOnly(bool value) {
    return save(state.copyWith(biometricOnly: value));
  }

  Future<void> setAutoLock(AutoLockDelay value) {
    return save(state.copyWith(autoLock: value));
  }

  Future<void> setScreenProtection(bool value) {
    return save(state.copyWith(screenProtection: value));
  }

  Future<void> setClipboardAutoClear(bool value) {
    return save(state.copyWith(clipboardAutoClear: value));
  }

  Future<void> setThemeMode(AppThemeMode value) {
    return save(state.copyWith(themeMode: value));
  }

  Future<void> setLanguage(AppLanguage value) {
    return save(state.copyWith(language: value));
  }

  Future<void> setSortOrder(AccountSortOrder value) {
    return save(state.copyWith(sortOrder: value));
  }

  Future<void> completeSecurityPrompt() {
    return save(state.copyWith(securityPromptCompleted: true));
  }
}
