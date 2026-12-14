import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';
import 'package:tessera_authenticator/presentation/shared/error_text.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/app_logo.dart';

/// First-run security primer. It can be skipped, but the choice is recorded.
class SecuritySetupScreen extends StatefulWidget {
  const SecuritySetupScreen({super.key});

  @override
  State<SecuritySetupScreen> createState() => _SecuritySetupScreenState();
}

class _SecuritySetupScreenState extends State<SecuritySetupScreen> {
  bool _busy = false;

  Future<void> _enableLock() async {
    if (_busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final settingsCubit = context.read<SettingsCubit>();
    final deps = AppScope.of(context).dependencies;
    setState(() => _busy = true);
    try {
      await deps.biometrics.authenticate(
        reason: l10n.settingsBiometricEnableBody,
        biometricOnly: false,
      );
      await settingsCubit.save(
        settingsCubit.state.copyWith(
          lockEnabled: true,
          securityPromptCompleted: true,
        ),
      );
    } on BiometricException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _skip() async {
    if (_busy) {
      return;
    }
    final settingsCubit = context.read<SettingsCubit>();
    setState(() => _busy = true);
    try {
      await settingsCubit.completeSecurityPrompt();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final availability = context.watch<AuthCubit>().state.availability;
    final canEnable = availability.canAuthenticate;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Center(child: AppLogo(size: 80)),
                  const SizedBox(height: 24),
                  Text(
                    l10n.setupTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.setupBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _FeatureRow(
                    icon: Icons.cloud_off_rounded,
                    text: l10n.setupFeatureLocal,
                  ),
                  _FeatureRow(
                    icon: Icons.fingerprint_rounded,
                    text: l10n.setupFeatureBiometric,
                  ),
                  _FeatureRow(
                    icon: Icons.lock_outline_rounded,
                    text: l10n.setupFeatureBackup,
                  ),
                  if (!canEnable) ...<Widget>[
                    const SizedBox(height: 16),
                    Material(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.setupNoAuthTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: theme.colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.setupNoAuthBody,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () => unawaited(openAppSettings()),
                                icon: const Icon(Icons.settings_outlined),
                                label: Text(l10n.actionOpenSettings),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: canEnable && !_busy ? _enableLock : null,
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_rounded),
                    label: Text(l10n.setupEnable),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    key: const Key('setup-skip-button'),
                    onPressed: _busy ? null : _skip,
                    child: Text(l10n.actionNotNow),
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

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
