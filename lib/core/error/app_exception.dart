/// Base type for all expected application failures.
///
/// Exceptions never carry secret material, passwords, or OTP URIs in their
/// message or [Object.toString]. Logging code relies on [code] only.
sealed class AppException implements Exception {
  const AppException(this.code);

  /// Stable, non-sensitive identifier used for localized user messages.
  final String code;

  @override
  String toString() => '$runtimeType($code)';
}

/// Secure storage (Keystore / Keychain) is unavailable or failed.
final class SecureStorageException extends AppException {
  const SecureStorageException(super.code);
}

/// No master key exists although encrypted accounts are present.
final class MasterKeyMissingException extends AppException {
  const MasterKeyMissingException() : super('master_key_missing');
}

/// The stored master key is malformed or fails its integrity check.
final class MasterKeyMismatchException extends AppException {
  const MasterKeyMismatchException() : super('master_key_mismatch');
}

/// AES-GCM authentication failed, or a cryptographic operation failed.
final class CryptoOperationException extends AppException {
  const CryptoOperationException([super.code = 'crypto_failure']);
}

/// An operation requiring decrypted secrets was attempted while locked.
final class VaultLockedException extends AppException {
  const VaultLockedException() : super('vault_locked');
}

/// The requested account does not exist (or was removed concurrently).
final class AccountNotFoundException extends AppException {
  const AccountNotFoundException() : super('account_not_found');
}

/// Which duplicate rule was violated.
enum DuplicateKind { identity, secret }

/// Adding or updating an account would duplicate an existing one.
///
/// The exception deliberately carries no issuer, account name, or secret.
final class DuplicateAccountException extends AppException {
  const DuplicateAccountException(this.kind)
    : super(
        kind == DuplicateKind.identity
            ? 'duplicate_account'
            : 'duplicate_secret',
      );

  final DuplicateKind kind;
}

/// Account metadata (issuer, name, or OTP parameters) is invalid.
final class InvalidAccountDataException extends AppException {
  const InvalidAccountDataException([super.code = 'invalid_account_data']);
}

/// A code cannot be produced for this account at the supplied time (for
/// example, the current time precedes a custom T0).
final class OtpUnavailableException extends AppException {
  const OtpUnavailableException([super.code = 'otp_unavailable']);
}

/// A QR code or URI was not a supported `otpauth://totp/` payload.
///
/// Reasons are stable enum values; the raw URI must never be attached.
final class InvalidOtpAuthUriException extends AppException {
  const InvalidOtpAuthUriException(this.reason) : super('invalid_otpauth_uri');

  final OtpAuthError reason;
}

/// Reasons an `otpauth://` payload can be rejected.
enum OtpAuthError {
  malformed,
  unsupportedScheme,
  unsupportedType,
  missingSecret,
  invalidSecret,
  secretTooLong,
  invalidAlgorithm,
  invalidDigits,
  invalidPeriod,
  invalidT0,
  invalidLabel,
  labelTooLong,
}

/// Backup parsing, verification, or decryption failed.
final class BackupException extends AppException {
  const BackupException(this.reason) : super('backup_error');

  final BackupError reason;
}

/// Reasons a backup can be rejected.
enum BackupError {
  tooLarge,
  corrupted,
  unsupportedVersion,
  wrongPassword,
  invalidContent,
  writeFailed,
  cancelled,
}

/// The database is unavailable or a query failed.
final class DatabaseException extends AppException {
  const DatabaseException([super.code = 'database_failure']);
}

/// NTP synchronization failed.
final class TimeSyncException extends AppException {
  const TimeSyncException([super.code = 'time_sync_failed']);
}

/// Device authentication could not be used or was rejected.
final class BiometricException extends AppException {
  const BiometricException(this.reason) : super('biometric_error');

  final BiometricError reason;
}

/// Reasons device authentication failed.
enum BiometricError {
  unsupported,
  notEnrolled,
  lockedOut,
  permanentlyLockedOut,
  cancelled,
  failed,
  unavailable,
}
