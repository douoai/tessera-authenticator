import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/home/home_screen.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/lock/auth_error_text.dart';
import 'package:tessera_authenticator/presentation/lock/lock_screen.dart';
import 'package:tessera_authenticator/presentation/lock/recovery_screen.dart';
import 'package:tessera_authenticator/presentation/lock/security_setup_screen.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';

/// Chooses the root screen from authentication and onboarding state, and wires
/// app lifecycle events to the lock controller.
class AppGate extends StatefulWidget {
  const AppGate({super.key});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  AppLifecycleListener? _lifecycleListener;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _initialize();
    });
    _lifecycleListener = AppLifecycleListener(
      onHide: _handleHidden,
      onPause: _handleHidden,
      onResume: _handleResumed,
    );
  }

  void _initialize() {
    if (_initialized) {
      return;
    }
    _initialized = true;
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    final auth = context.read<AuthCubit>();
    final settings = context.read<SettingsCubit>();
    await auth.initialize();
    if (!mounted) {
      return;
    }
    await _reconcileBiometricOnly();
    unawaited(settings.initialize());
    _syncTimeIfStale(force: true);
  }

  void _handleHidden() {
    if (!mounted) {
      return;
    }
    context.read<AuthCubit>().onHidden();
  }

  void _handleResumed() {
    if (!mounted) {
      return;
    }
    unawaited(_resume());
  }

  Future<void> _resume() async {
    final auth = context.read<AuthCubit>();
    await auth.refreshAvailability();
    if (!mounted) {
      return;
    }
    await _reconcileBiometricOnly();
    if (!mounted) {
      return;
    }
    unawaited(auth.onResumed());
    _syncTimeIfStale();
  }

  /// Mirrors an automatic biometric fallback into [SettingsCubit] so the
  /// settings switch and the persisted preference never disagree.
  Future<void> _reconcileBiometricOnly() async {
    if (!mounted) {
      return;
    }
    final authState = context.read<AuthCubit>().state;
    final settingsCubit = context.read<SettingsCubit>();
    if (!settingsCubit.state.biometricOnly) {
      return;
    }
    if (authState.availability.hasBiometrics) {
      return;
    }
    try {
      await settingsCubit.setBiometricOnly(false);
    } catch (_) {
      // The vault still falls back to device credentials because AuthCubit
      // persisted the same change independently.
    }
  }

  void _syncTimeIfStale({bool force = false}) {
    if (!mounted) {
      return;
    }
    final timeSource = AppScope.of(context).dependencies.timeSource;
    final syncedAt = timeSource.current.syncedAt;
    final stale =
        syncedAt == null ||
        DateTime.now().toUtc().difference(syncedAt) > const Duration(hours: 6);
    if (force || stale) {
      unawaited(timeSource.sync());
    }
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, auth) {
        return switch (auth.status) {
          AuthStatus.initializing => const SplashScreen(),
          AuthStatus.failed => RecoveryScreen(error: auth.error),
          AuthStatus.locked => const LockScreen(),
          AuthStatus.unlocked => BlocBuilder<SettingsCubit, AppSettings>(
            builder: (context, settings) {
              if (!settings.securityPromptCompleted) {
                return const SecuritySetupScreen();
              }
              return const HomeScreen();
            },
          ),
        };
      },
    );
  }
}
