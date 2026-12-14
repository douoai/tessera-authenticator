import 'package:flutter/material.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/lock/auth_cubit.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/app_logo.dart';

/// Maps a localizable authentication failure reason to text.
String authErrorText(AppLocalizations l10n, AuthErrorKind kind) {
  return switch (kind) {
    AuthErrorKind.none => '',
    AuthErrorKind.cancelled => l10n.errBiometricCancelled,
    AuthErrorKind.lockedOut => l10n.errBiometricLockedOut,
    AuthErrorKind.notEnrolled => l10n.errBiometricNotEnrolled,
    AuthErrorKind.biometricUnavailable => l10n.errBiometricUnavailable,
    AuthErrorKind.uiUnavailable => l10n.errBiometricUiUnavailable,
    AuthErrorKind.failed => l10n.lockFailed,
    AuthErrorKind.vaultLocked => l10n.errVaultLocked,
    AuthErrorKind.masterKeyMissing => l10n.errMasterKeyMissing,
    AuthErrorKind.masterKeyMismatch => l10n.errMasterKeyMismatch,
    AuthErrorKind.storageUnavailable => l10n.errSecureStorage,
    AuthErrorKind.unknown => l10n.unknownError,
  };
}

/// Simple splash shown while storage and the vault initialize.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0A1A2A),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const AppLogo(size: 88),
            const SizedBox(height: 24),
            Text(
              'Tessera',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: const Color(0xFFF4F7F5),
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 96,
              child: LinearProgressIndicator(
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                color: const Color(0xFF2DD4BF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
