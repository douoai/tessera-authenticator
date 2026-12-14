import 'package:flutter/material.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

/// Maps the stable, secret-free error codes carried by the accounts state to
/// localized messages.
///
/// The home state stores only a code, so the mapping mirrors the `AppException`
/// branch of `errorText` without fabricating exception instances.
String homeErrorMessage(AppLocalizations l10n, String code) {
  return switch (code) {
    'vault_locked' => l10n.errVaultLocked,
    'secure_storage_unavailable' => l10n.errSecureStorage,
    'master_key_missing' => l10n.errMasterKeyMissing,
    'master_key_mismatch' => l10n.errMasterKeyMismatch,
    'crypto_failure' ||
    'crypto_auth_failed' ||
    'crypto_version_mismatch' ||
    'account_decrypt_failed' ||
    'payload_invalid' => l10n.errCrypto,
    'account_not_found' => l10n.errAccountMissing,
    'otp_unavailable' || 'time_before_t0' => l10n.errOtpUnavailable,
    'database_failure' => l10n.errDatabase,
    'invalid_account_data' ||
    'invalid_config' ||
    'invalid_label' ||
    'invalid_order' => l10n.errInvalidAccountData,
    'label_too_long' => l10n.errLabelTooLong,
    'draft_missing' => l10n.errDraftMissing,
    'time_sync_failed' ||
    'sntp_unreachable' ||
    'sntp_invalid_response' => l10n.errTimeSync,
    _ => l10n.unknownError,
  };
}

/// Inline error banner with a retry action.
class HomeErrorBanner extends StatelessWidget {
  /// Creates the banner.
  const HomeErrorBanner({
    required this.message,
    required this.onRetry,
    super.key,
  });

  /// Already localized message.
  final String message;

  /// Reloads the account list.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Material(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: scheme.onErrorContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: scheme.onErrorContainer,
              ),
              child: Text(l10n.actionRetry),
            ),
          ],
        ),
      ),
    );
  }
}
