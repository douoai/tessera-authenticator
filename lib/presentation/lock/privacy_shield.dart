import 'package:flutter/material.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/app_logo.dart';

/// Opaque cover shown whenever the app is not in the foreground.
///
/// Combined with Android FLAG_SECURE this prevents codes from appearing in the
/// recents thumbnail or during the brief transition to the lock screen.
class PrivacyShield extends StatelessWidget {
  const PrivacyShield({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Semantics(
      label: l10n.appLockedSemantics,
      container: true,
      child: Material(
        color: theme.colorScheme.surface,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const AppLogo(size: 72),
              const SizedBox(height: 16),
              Icon(
                Icons.lock_outline_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
