import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error/app_exception.dart';
import '../../core/logging/secure_logger.dart';
import '../../core/platform/biometric_service.dart';
import '../../core/platform/screen_security.dart';
import '../../core/time/monotonic_clock.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/services/vault_controller.dart';

/// High-level authentication state for the app gate.
enum AuthStatus { initializing, locked, unlocked, failed }

/// Localizable authentication failure reasons.
enum AuthErrorKind {
  none,
  cancelled,
  lockedOut,
  notEnrolled,
  biometricUnavailable,
  uiUnavailable,
  failed,
  vaultLocked,
  masterKeyMissing,
  masterKeyMismatch,
  storageUnavailable,
  unknown,
}

/// Immutable authentication state. It never contains secrets or codes.
final class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.initializing,
    this.authenticating = false,
    this.availability = const BiometricAvailability.unavailable(),
    this.error = AuthErrorKind.none,
    this.privacyShield = false,
    this.biometricOnlyAutoDisabled = false,
  });

  final AuthStatus status;
  final bool authenticating;
  final BiometricAvailability availability;
  final AuthErrorKind error;

  /// True while the app is hidden; the UI must cover all content.
  final bool privacyShield;

  /// True when "biometrics only" was turned off automatically because the
  /// device no longer reports an enrolled biometric.
  final bool biometricOnlyAutoDisabled;

  bool get isUnlocked => status == AuthStatus.unlocked;
  bool get isLocked => status == AuthStatus.locked;

  AuthState copyWith({
    AuthStatus? status,
    bool? authenticating,
    BiometricAvailability? availability,
    AuthErrorKind? error,
    bool? privacyShield,
    bool? biometricOnlyAutoDisabled,
  }) {
    return AuthState(
      status: status ?? this.status,
      authenticating: authenticating ?? this.authenticating,
      availability: availability ?? this.availability,
      error: error ?? this.error,
      privacyShield: privacyShield ?? this.privacyShield,
      biometricOnlyAutoDisabled:
          biometricOnlyAutoDisabled ?? this.biometricOnlyAutoDisabled,
    );
  }

  @override
  List<Object> get props => <Object>[
    status,
    authenticating,
    availability,
    error,
    privacyShield,
    biometricOnlyAutoDisabled,
  ];
}

/// Owns the lock state machine, device authentication, and auto-lock timing.
final class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required VaultController vault,
    required SettingsRepository settingsRepository,
    required BiometricService biometrics,
    required ScreenSecurity screenSecurity,
    required MonotonicClock monotonicClock,
    SecureLogger? logger,
  }) : _vault = vault,
       _settingsRepository = settingsRepository,
       _biometrics = biometrics,
       _screenSecurity = screenSecurity,
       _monotonic = monotonicClock,
       _logger = logger ?? SecureLogger(),
       super(const AuthState());

  final VaultController _vault;
  final SettingsRepository _settingsRepository;
  final BiometricService _biometrics;
  final ScreenSecurity _screenSecurity;
  final MonotonicClock _monotonic;
  final SecureLogger _logger;

  AppSettings _settings = const AppSettings();
  Duration? _hiddenAt;

  /// Loads settings, checks device authentication, and unlocks the vault when no
  /// app lock is configured.
  Future<void> initialize() async {
    emit(
      state.copyWith(
        status: AuthStatus.initializing,
        error: AuthErrorKind.none,
        authenticating: false,
      ),
    );
    try {
      _settings = await _settingsRepository.load();
      final availability = await _biometrics.availability();
      final fallback = await _restoreDeviceCredentialIfNeeded(availability);
      await _screenSecurity.setSecure(_settings.screenProtection);

      if (_settings.lockEnabled) {
        await _vault.lock();
        emit(
          AuthState(
            status: AuthStatus.locked,
            availability: availability,
            privacyShield: state.privacyShield,
            biometricOnlyAutoDisabled: fallback,
          ),
        );
        return;
      }

      await _vault.unlock();
      emit(
        AuthState(
          status: AuthStatus.unlocked,
          availability: availability,
          privacyShield: state.privacyShield,
          biometricOnlyAutoDisabled: fallback,
        ),
      );
    } on AppException catch (error) {
      _logger.error('auth_initialize_failed', error: error);
      emit(
        AuthState(
          status: AuthStatus.failed,
          error: _errorKindFor(error),
          privacyShield: state.privacyShield,
        ),
      );
    } catch (error) {
      _logger.error('auth_initialize_failed', error: error);
      emit(
        AuthState(
          status: AuthStatus.failed,
          error: AuthErrorKind.unknown,
          privacyShield: state.privacyShield,
        ),
      );
    }
  }

  /// Authenticates (when required) and unlocks the vault.
  ///
  /// [reason] is shown inside the system authentication prompt.
  /// [biometricOnlyOverride] lets the lock screen offer an explicit device-PIN
  /// fallback without changing the saved preference.
  Future<void> unlock({
    required String reason,
    bool? biometricOnlyOverride,
  }) async {
    if (state.status == AuthStatus.unlocked || state.authenticating) {
      return;
    }
    emit(state.copyWith(authenticating: true, error: AuthErrorKind.none));
    try {
      _settings = await _settingsRepository.load();
      if (_settings.lockEnabled) {
        await _biometrics.authenticate(
          reason: reason,
          biometricOnly: biometricOnlyOverride ?? _settings.biometricOnly,
        );
      }
      await _vault.unlock();
      emit(
        AuthState(
          status: AuthStatus.unlocked,
          availability: state.availability,
          privacyShield: state.privacyShield,
        ),
      );
    } on BiometricException catch (error) {
      _logger.warn('auth_biometric_failed', <String, Object?>{
        'reason': error.reason.name,
      });
      emit(
        state.copyWith(
          authenticating: false,
          status: AuthStatus.locked,
          error: _errorKindForBiometric(error.reason),
        ),
      );
    } on AppException catch (error) {
      _logger.error('auth_unlock_failed', error: error);
      emit(
        state.copyWith(
          authenticating: false,
          status: AuthStatus.failed,
          error: _errorKindFor(error),
        ),
      );
    } catch (error) {
      _logger.error('auth_unlock_failed', error: error);
      emit(
        state.copyWith(
          authenticating: false,
          status: AuthStatus.failed,
          error: AuthErrorKind.unknown,
        ),
      );
    }
  }

  /// Called when settings change so auto-lock uses the latest values.
  void applySettings(AppSettings settings) {
    _settings = settings;
  }

  /// Called when the app is no longer visible.
  void onHidden() {
    emit(state.copyWith(privacyShield: true));
    if (_hiddenAt != null) {
      return;
    }
    _hiddenAt = _monotonic.elapsed;
    if (state.status == AuthStatus.unlocked &&
        _settings.lockEnabled &&
        _settings.autoLock == AutoLockDelay.immediately) {
      unawaited(lockNow());
    }
  }

  /// Called when the app becomes visible again.
  Future<void> onResumed() async {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    emit(state.copyWith(privacyShield: false));
    if (hiddenAt == null || state.status != AuthStatus.unlocked) {
      return;
    }
    try {
      _settings = await _settingsRepository.load();
    } catch (_) {
      _logger.warn('auth_settings_reload_failed');
    }
    final thresholdSeconds = _settings.autoLock.seconds;
    if (!_settings.lockEnabled || thresholdSeconds == null) {
      return;
    }
    final backgrounded = _monotonic.elapsed - hiddenAt;
    if (backgrounded.inSeconds >= thresholdSeconds) {
      await lockNow();
    }
  }

  /// Locks immediately and zeroizes decrypted secrets.
  Future<void> lockNow() async {
    try {
      await _vault.lock();
    } catch (error) {
      _logger.error('auth_lock_failed', error: error);
    }
    if (isClosed) {
      return;
    }
    emit(
      AuthState(
        status: AuthStatus.locked,
        availability: state.availability,
        privacyShield: state.privacyShield,
      ),
    );
  }

  Future<void> refreshAvailability() async {
    final availability = await _biometrics.availability();
    final fallback = await _restoreDeviceCredentialIfNeeded(availability);
    if (isClosed) {
      return;
    }
    emit(
      state.copyWith(
        availability: availability,
        biometricOnlyAutoDisabled: fallback || state.biometricOnlyAutoDisabled,
      ),
    );
  }

  /// Turns "biometrics only" off when the device no longer has an enrolled
  /// biometric. Without this, a removed fingerprint or face would leave the
  /// user with no unlock path at all.
  Future<bool> _restoreDeviceCredentialIfNeeded(
    BiometricAvailability availability,
  ) async {
    if (!_settings.biometricOnly || availability.hasBiometrics) {
      return false;
    }
    _settings = _settings.copyWith(biometricOnly: false);
    try {
      await _settingsRepository.save(_settings);
    } catch (error) {
      _logger.error('auth_biometric_fallback_save_failed', error: error);
    }
    return true;
  }

  /// Clears the one-shot notice shown after an automatic fallback.
  void dismissBiometricOnlyNotice() {
    if (!state.biometricOnlyAutoDisabled) {
      return;
    }
    emit(state.copyWith(biometricOnlyAutoDisabled: false));
  }

  void dismissError() {
    if (state.error == AuthErrorKind.none) {
      return;
    }
    emit(state.copyWith(error: AuthErrorKind.none));
  }

  AuthErrorKind _errorKindFor(AppException error) {
    return switch (error.code) {
      'vault_locked' => AuthErrorKind.vaultLocked,
      'master_key_missing' => AuthErrorKind.masterKeyMissing,
      'master_key_mismatch' => AuthErrorKind.masterKeyMismatch,
      'secure_storage_unavailable' => AuthErrorKind.storageUnavailable,
      'crypto_failure' || 'crypto_auth_failed' => AuthErrorKind.failed,
      'database_failure' => AuthErrorKind.failed,
      _ => AuthErrorKind.unknown,
    };
  }

  AuthErrorKind _errorKindForBiometric(BiometricError reason) {
    return switch (reason) {
      BiometricError.cancelled => AuthErrorKind.cancelled,
      BiometricError.lockedOut ||
      BiometricError.permanentlyLockedOut => AuthErrorKind.lockedOut,
      BiometricError.notEnrolled => AuthErrorKind.notEnrolled,
      BiometricError.unsupported => AuthErrorKind.biometricUnavailable,
      BiometricError.unavailable => AuthErrorKind.uiUnavailable,
      BiometricError.failed => AuthErrorKind.failed,
    };
  }
}
