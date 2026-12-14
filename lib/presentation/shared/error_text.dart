import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

/// Maps typed, secret-free exceptions to localized user messages.
String errorText(AppLocalizations l10n, Object? error) {
  if (error == null) {
    return l10n.unknownError;
  }
  if (error is DuplicateAccountException) {
    return error.kind == DuplicateKind.identity
        ? l10n.errDuplicateAccount
        : l10n.errDuplicateSecret;
  }
  if (error is InvalidOtpAuthUriException) {
    return switch (error.reason) {
      OtpAuthError.invalidSecret => l10n.errInvalidSecret,
      OtpAuthError.invalidDigits => l10n.errInvalidDigits,
      OtpAuthError.invalidPeriod => l10n.errInvalidPeriod,
      OtpAuthError.invalidAlgorithm => l10n.errInvalidAlgorithm,
      OtpAuthError.invalidLabel => l10n.errInvalidLabel,
      OtpAuthError.labelTooLong => l10n.errLabelTooLong,
      _ => l10n.errInvalidQr,
    };
  }
  if (error is BackupException) {
    return switch (error.reason) {
      BackupError.tooLarge => l10n.errBackupTooLarge,
      BackupError.corrupted => l10n.errBackupCorrupted,
      BackupError.unsupportedVersion => l10n.errBackupUnsupported,
      BackupError.wrongPassword => l10n.errBackupWrongPassword,
      BackupError.invalidContent => l10n.errBackupContent,
      BackupError.cancelled => l10n.errBackupCancelled,
      BackupError.writeFailed => l10n.backupFailed,
    };
  }
  if (error is BiometricException) {
    return switch (error.reason) {
      BiometricError.notEnrolled => l10n.errBiometricNotEnrolled,
      BiometricError.lockedOut => l10n.errBiometricLockedOut,
      BiometricError.permanentlyLockedOut => l10n.errBiometricLockedOut,
      BiometricError.cancelled => l10n.errBiometricCancelled,
      BiometricError.unsupported => l10n.errBiometricUnavailable,
      BiometricError.unavailable => l10n.errBiometricUiUnavailable,
      BiometricError.failed => l10n.errBiometricFailed,
    };
  }
  if (error is AppException) {
    return switch (error.code) {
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
      'otp_unavailable' => l10n.errOtpUnavailable,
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
      'time_before_t0' => l10n.errOtpUnavailable,
      _ => l10n.unknownError,
    };
  }
  return l10n.unknownError;
}
