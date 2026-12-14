import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/lock/auth_error_text.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/app_logo.dart';

/// Full-screen lock. No account data is loaded behind it.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _autoPrompted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_autoPrompted) {
      return;
    }
    _autoPrompted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final auth = context.read<AuthCubit>();
      if (auth.state.error == AuthErrorKind.none &&
          auth.state.status == AuthStatus.locked) {
        unawaited(
          auth.unlock(reason: AppLocalizations.of(context).lockSubtitle),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final authState = context.watch<AuthCubit>().state;
    final settings = context.watch<SettingsCubit>().state;
    final authenticating = authState.authenticating;
    final canFallback =
        settings.lockEnabled &&
        authState.availability.canUseDeviceCredential &&
        (!settings.biometricOnly || !authState.availability.hasBiometrics);
    final errorText = authErrorText(l10n, authState.error);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Center(child: AppLogo(size: 88)),
                  const SizedBox(height: 28),
                  Text(
                    l10n.lockTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.lockSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (errorText.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 20),
                    Semantics(
                      liveRegion: true,
                      child: Material(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.error_outline_rounded,
                                color: theme.colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  errorText,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (authState.biometricOnlyAutoDisabled) ...<Widget>[
                    const SizedBox(height: 20),
                    Material(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.info_outline_rounded,
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l10n.lockBiometricFallbackNotice,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: authenticating
                        ? null
                        : () =>
                              authState.availability.canAuthenticate &&
                                  settings.lockEnabled
                              ? unawaited(
                                  context.read<AuthCubit>().unlock(
                                    reason: l10n.lockSubtitle,
                                  ),
                                )
                              : unawaited(
                                  context.read<AuthCubit>().unlock(
                                    reason: l10n.lockSubtitle,
                                  ),
                                ),
                    icon: authenticating
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.fingerprint_rounded),
                    label: Text(
                      authenticating
                          ? l10n.lockAuthenticating
                          : l10n.lockUnlock,
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                  if (canFallback) ...<Widget>[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: authenticating
                          ? null
                          : () => unawaited(
                              context.read<AuthCubit>().unlock(
                                reason: l10n.lockUseDeviceCredential,
                                biometricOnlyOverride: false,
                              ),
                            ),
                      icon: const Icon(Icons.pin_outlined),
                      label: Text(l10n.lockUseDeviceCredential),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          l10n.lockPrivacyNote,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
