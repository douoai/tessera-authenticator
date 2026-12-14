// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Tessera';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionClose => 'Close';

  @override
  String get actionClearSearch => 'Clear search';

  @override
  String get actionSave => 'Save';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionDeletePermanently => 'Delete permanently';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionCopy => 'Copy';

  @override
  String get actionShowPassword => 'Show password';

  @override
  String get actionHidePassword => 'Hide password';

  @override
  String get copyCodeDone => 'Copied';

  @override
  String get actionOpenDetails => 'Open details';

  @override
  String get actionMoveUp => 'Move up';

  @override
  String get actionMoveDown => 'Move down';

  @override
  String reorderHandle(String title) {
    return 'Reorder $title';
  }

  @override
  String get appLockedSemantics => 'Tessera is locked';

  @override
  String cardSemantics(String title, String digits) {
    return '$title code: $digits. Tap to open details';
  }

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionBack => 'Back';

  @override
  String get actionDone => 'Done';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionNotNow => 'Not now';

  @override
  String get actionEnable => 'Enable';

  @override
  String get actionSearch => 'Search';

  @override
  String get actionSettings => 'Settings';

  @override
  String get actionAddAccount => 'Add account';

  @override
  String get actionUnlock => 'Unlock';

  @override
  String get actionOpenSettings => 'Open settings';

  @override
  String get actionSyncNow => 'Sync now';

  @override
  String get actionChooseFile => 'Choose file';

  @override
  String get actionChangeFile => 'Change file';

  @override
  String get restoreStepFile => 'File';

  @override
  String get restoreStepPassword => 'Password';

  @override
  String get restoreStepImport => 'Import';

  @override
  String get actionShare => 'Share';

  @override
  String get actionSaveFile => 'Save file';

  @override
  String get actionStart => 'Start';

  @override
  String get actionVerify => 'Verify';

  @override
  String get actionScanAgain => 'Scan again';

  @override
  String get actionChange => 'Change';

  @override
  String get actionClearData => 'Erase all data';

  @override
  String get labelIssuer => 'Issuer';

  @override
  String get labelAccountName => 'Account name';

  @override
  String get labelAlgorithm => 'Algorithm';

  @override
  String get labelDigits => 'Digits';

  @override
  String get labelPeriod => 'Period';

  @override
  String get labelT0 => 'T0';

  @override
  String get labelAddedAt => 'Added';

  @override
  String get labelUpdatedAt => 'Updated';

  @override
  String get labelVersion => 'Version';

  @override
  String get labelPassword => 'Password';

  @override
  String get labelConfirmPassword => 'Confirm password';

  @override
  String labelAccounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
      zero: 'No accounts',
    );
    return '$_temp0';
  }

  @override
  String labelSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get labelSkip => 'Skip';

  @override
  String labelSecondsRemaining(int seconds) {
    return '$seconds seconds remaining';
  }

  @override
  String configDigitsChip(int count) {
    return '$count digits';
  }

  @override
  String get labelOverwrite => 'Overwrite';

  @override
  String get labelNever => 'Never';

  @override
  String get copiedToClipboard => 'Code copied';

  @override
  String get copiedToClipboardAutoClear =>
      'Code copied · clipboard clears in 30s';

  @override
  String get codeUnavailable => 'Unavailable';

  @override
  String get loading => 'Loading…';

  @override
  String get unknownError => 'Something went wrong';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get requiredField => 'Required';

  @override
  String get passwordMinLength => 'Use at least 8 characters';

  @override
  String get passwordMismatch => 'Passwords do not match';

  @override
  String searchResults(int count) {
    return 'Results: $count';
  }

  @override
  String get searchHint => 'Search issuer or account';

  @override
  String get confirmDeleteTitle => 'Delete account?';

  @override
  String get confirmDeleteBody =>
      'This removes the account and its secret from this device. It cannot be undone.';

  @override
  String get errVaultLocked => 'Unlock the app to continue';

  @override
  String get errDuplicateAccount =>
      'An account with this issuer and name already exists';

  @override
  String get errDuplicateSecret =>
      'This secret is already used by another account';

  @override
  String get errInvalidQr => 'This QR code is not a valid TOTP account';

  @override
  String get errInvalidSecret => 'The secret is not valid Base32';

  @override
  String get errInvalidDigits => 'Digits must be 6, 7 or 8';

  @override
  String get errInvalidPeriod => 'Period must be between 1 and 300 seconds';

  @override
  String get errInvalidT0 => 'T0 must be between 0 and 4102444800 seconds';

  @override
  String get errInvalidAlgorithm => 'Unsupported algorithm';

  @override
  String get errInvalidLabel => 'Issuer or account name is invalid';

  @override
  String get errLabelTooLong => 'Issuer or account name is too long';

  @override
  String get errCameraDenied => 'Camera access was denied';

  @override
  String get errCameraUnavailable => 'Camera is unavailable';

  @override
  String get errSecureStorage => 'Secure storage is unavailable on this device';

  @override
  String get errMasterKeyMissing => 'The encryption key is missing';

  @override
  String get errMasterKeyMismatch =>
      'The encryption key does not match this data';

  @override
  String get errCrypto => 'Decryption failed';

  @override
  String get errBackupCorrupted => 'The backup file is damaged';

  @override
  String get errBackupWrongPassword => 'Wrong password, or the file is damaged';

  @override
  String get errBackupUnsupported => 'This backup version is not supported';

  @override
  String get errBackupTooLarge => 'The backup file is too large';

  @override
  String get errBackupContent => 'The backup contains invalid account data';

  @override
  String get errBiometricUnavailable =>
      'Biometric authentication is unavailable';

  @override
  String get errBiometricFailed => 'Authentication failed';

  @override
  String get errBiometricLockedOut => 'Too many attempts. Try again later';

  @override
  String get errBiometricNotEnrolled => 'No fingerprint or face is enrolled';

  @override
  String get errBiometricCancelled => 'Authentication cancelled';

  @override
  String get errBiometricUiUnavailable =>
      'Device authentication is not available in this app session';

  @override
  String get errTimeSync => 'Could not reach a time server';

  @override
  String get errAccountMissing => 'This account no longer exists';

  @override
  String get errOtpUnavailable =>
      'A code cannot be generated for the current time';

  @override
  String get errDatabase => 'Local storage failed';

  @override
  String get errInvalidAccountData => 'Account data is invalid';

  @override
  String get errDraftMissing =>
      'The pending secret expired. Please start again';

  @override
  String get errBackupCancelled => 'Cancelled';

  @override
  String get homeEmptyTitle => 'No accounts yet';

  @override
  String get homeEmptyBody =>
      'Add your first authenticator account by scanning a QR code or entering a setup key.';

  @override
  String get homeScanButton => 'Scan QR code';

  @override
  String get homeRestoreFromBackup => 'Restore from backup';

  @override
  String get homeManualButton => 'Enter setup key';

  @override
  String get homeNoResults => 'No accounts match your search';

  @override
  String get homeSortCustom => 'Custom order';

  @override
  String get homeSortAlphabetical => 'Alphabetical';

  @override
  String get homeSortTitle => 'Sort accounts';

  @override
  String get homeReorderTitle => 'Reorder accounts';

  @override
  String get homeReorderHint => 'Drag the handles to change the order.';

  @override
  String get homeClockSuspect => 'Device clock changed · using protected time';

  @override
  String get homeSyncSynced => 'Time synced';

  @override
  String get homeSyncCached => 'Cached time';

  @override
  String get homeSyncFailed => 'Offline · using device time';

  @override
  String get homeSyncNever => 'Time not synced';

  @override
  String get lockTitle => 'Tessera is locked';

  @override
  String get lockSubtitle => 'Unlock to view your verification codes.';

  @override
  String get lockUnlock => 'Unlock';

  @override
  String get lockUseDeviceCredential => 'Use device PIN';

  @override
  String get lockBiometricFallbackNotice =>
      'Biometrics are unavailable. Device PIN unlock has been restored.';

  @override
  String get lockAuthenticating => 'Authenticating…';

  @override
  String get lockFailed => 'Could not verify your identity';

  @override
  String get lockPrivacyNote => 'Secrets stay on this device';

  @override
  String get setupTitle => 'Protect your codes';

  @override
  String get setupBody =>
      'Tessera keeps every account encrypted on this device. Add a lock so nobody can open the app and read your codes.';

  @override
  String get setupEnable => 'Enable app lock';

  @override
  String get setupFeatureLocal => 'Offline and local-only';

  @override
  String get setupFeatureBiometric => 'Fingerprint or face unlock';

  @override
  String get setupFeatureBackup => 'Encrypted backups with your own password';

  @override
  String get setupNoAuthTitle => 'No device authentication';

  @override
  String get setupNoAuthBody =>
      'Set up a fingerprint, face, or screen lock in your device settings, then return here to enable the app lock.';

  @override
  String get detailsTitle => 'Account details';

  @override
  String get detailsCopyCode => 'Copy code';

  @override
  String get detailsDeleteTitle => 'Delete this account?';

  @override
  String get detailsDeleteBody =>
      'This account and its secret will be permanently removed from this device.';

  @override
  String get editTitle => 'Edit account';

  @override
  String get editSecretOptional => 'New setup key (optional)';

  @override
  String get editSecretHelper => 'Leave empty to keep the current secret.';

  @override
  String get editShowSecret => 'Show secret';

  @override
  String get editHideSecret => 'Hide secret';

  @override
  String get editReplaceWarning =>
      'Replacing the secret immediately invalidates the old one for this account.';

  @override
  String get editReplaceConfirmTitle => 'Replace this account\'s secret?';

  @override
  String editReplaceConfirmBody(String account) {
    return 'This immediately replaces the setup key for $account.';
  }

  @override
  String get editReplaceConfirmCodeLabel => 'New code from this key';

  @override
  String get editReplaceConfirmWarning =>
      'The old key stops working at once. If you cancel, nothing changes.';

  @override
  String get editReplaceConfirmAction => 'Replace key';

  @override
  String get addTitle => 'Add account';

  @override
  String get addManualTitle => 'Enter setup key';

  @override
  String get addManualSubtitle => 'Type the Base32 setup key by hand';

  @override
  String get addPasteLinkTitle => 'Paste setup link';

  @override
  String get addPasteLinkSubtitle =>
      'Import an otpauth:// link copied from a service';

  @override
  String get addPasteLinkHint => 'otpauth://totp/...';

  @override
  String get addPasteLinkHelper =>
      'The link is parsed on this device and never sent anywhere. It contains your setup key.';

  @override
  String get addPasteLinkEmpty => 'Paste a setup link first';

  @override
  String get addT0Helper =>
      'Unix time origin in seconds; 0 is the standard value.';

  @override
  String get addScanTitle => 'Scan QR code';

  @override
  String get addScanHint =>
      'Point the camera at the QR code shown by the service you are adding.';

  @override
  String get addScanAgain => 'Scan again';

  @override
  String get addTorchOn => 'Turn on flashlight';

  @override
  String get addTorchOff => 'Turn off flashlight';

  @override
  String get addGallery => 'Choose from gallery';

  @override
  String get addPreviewTitle => 'Review account';

  @override
  String get addSaveAccount => 'Add account';

  @override
  String get addIssuerHint => 'e.g. Microsoft';

  @override
  String get addAccountHint => 'e.g. alice@example.com';

  @override
  String get addSecretHint => 'Base32 setup key';

  @override
  String get addSecretHelper =>
      'Spaces and dashes are ignored. The key is stored encrypted.';

  @override
  String get addAdvanced => 'Advanced options';

  @override
  String get addPreviewCode => 'Live preview';

  @override
  String get addPreviewUnavailable => 'Preview unavailable at the current time';

  @override
  String get addIssuerConflict =>
      'The QR label issuer differs from the issuer parameter. Using the parameter value.';

  @override
  String get addInvalidIssuer =>
      'Issuer is too long or contains control characters';

  @override
  String get addInvalidAccount =>
      'Account name is too long or contains control characters';

  @override
  String get addCameraPermissionTitle => 'Camera permission needed';

  @override
  String get addCameraPermissionBody =>
      'Tessera needs camera access only to scan QR codes. You can allow it in your device settings.';

  @override
  String get addDuplicateTitle => 'Account already added';

  @override
  String get addDuplicateBody =>
      'An account with the same issuer and name exists. Edit the existing account instead.';

  @override
  String get addScanFromGalleryFailed => 'No QR code was found in that image';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSecurity => 'Security';

  @override
  String get settingsAppLock => 'App lock';

  @override
  String get settingsAppLockSubtitle =>
      'Ask for authentication when opening Tessera';

  @override
  String get settingsBiometricOnly => 'Biometrics only';

  @override
  String get settingsBiometricOnlySubtitle =>
      'Do not allow the device PIN as a fallback';

  @override
  String get settingsBiometricOnlyUnavailable =>
      'Set up a fingerprint or face in device settings first';

  @override
  String get settingsBiometricOnlyWarning =>
      'If biometrics become unavailable, Tessera restores device PIN unlock to avoid locking you out';

  @override
  String get settingsAutoLock => 'Lock after leaving the app';

  @override
  String get settingsAutoLockImmediate => 'Immediately';

  @override
  String get settingsAutoLock30s => 'After 30 seconds';

  @override
  String get settingsAutoLock1m => 'After 1 minute';

  @override
  String get settingsAutoLock5m => 'After 5 minutes';

  @override
  String get settingsAutoLockNever => 'Never';

  @override
  String get settingsScreenProtection => 'Block screenshots';

  @override
  String get settingsScreenProtectionSubtitle =>
      'Prevents screenshots and recents previews';

  @override
  String get settingsScreenProtectionUnavailable =>
      'Not supported on this device';

  @override
  String get settingsScreenProtectionIos => 'Protect screen';

  @override
  String get settingsScreenProtectionSubtitleIos =>
      'Hides codes in the task switcher and screen recordings. iOS does not let apps block screenshots.';

  @override
  String get settingsClipboardClear => 'Clear clipboard';

  @override
  String get settingsClipboardClearSubtitle =>
      'Clear a copied code after 30 seconds';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsLanguageChinese => '中文';

  @override
  String get settingsData => 'Data';

  @override
  String get settingsBackup => 'Create encrypted backup';

  @override
  String get settingsBackupSubtitle => 'Protect every account with a password';

  @override
  String get settingsRestore => 'Restore backup';

  @override
  String get settingsRestoreSubtitle => 'Import accounts from a Tessera backup';

  @override
  String get settingsTime => 'Time';

  @override
  String get settingsTimeSync => 'Time synchronization';

  @override
  String settingsTimeOffset(int milliseconds) {
    return 'Offset: $milliseconds ms';
  }

  @override
  String settingsTimeLastSync(String time) {
    return 'Last sync: $time';
  }

  @override
  String settingsTimeServer(String server) {
    return 'Server: $server';
  }

  @override
  String get settingsTimeNever => 'Never synced';

  @override
  String get settingsTimeSynced => 'Synced';

  @override
  String get settingsTimeCached => 'Using cached offset';

  @override
  String get settingsTimeFailed => 'Last sync failed';

  @override
  String get settingsClockSuspect =>
      'The device clock changed unexpectedly. Tessera is using its own monotonic time.';

  @override
  String get settingsSyncing => 'Syncing…';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsPrivacy => 'Privacy';

  @override
  String get settingsPrivacyBody =>
      'Tessera has no accounts, no servers, no analytics, and no network calls for codes. Everything stays on this device.';

  @override
  String get settingsLicenses => 'Open source licenses';

  @override
  String get settingsClearData => 'Erase all data';

  @override
  String get settingsClearDataSubtitle =>
      'Delete accounts and the encryption key';

  @override
  String get settingsClearDataTitle => 'Erase everything?';

  @override
  String get settingsClearDataBody =>
      'All accounts, secrets, and the master key will be deleted from this device. This cannot be undone. Make sure you have a backup.';

  @override
  String get settingsClearDataConfirm => 'Erase permanently';

  @override
  String get settingsDangerZone => 'Danger zone';

  @override
  String get settingsCleared => 'All local data was erased';

  @override
  String get settingsBiometricEnableTitle => 'Authenticate to continue';

  @override
  String get settingsBiometricEnableBody =>
      'Confirm your identity before changing app lock settings.';

  @override
  String get settingsLockDisableTitle => 'Turn off app lock?';

  @override
  String get settingsLockDisableBody =>
      'Anyone with this unlocked device will be able to open Tessera and read your codes.';

  @override
  String get settingsNoAuthWarning =>
      'Set up device authentication before enabling the app lock.';

  @override
  String get backupTitle => 'Encrypted backup';

  @override
  String get backupIntro =>
      'Create a single file containing every account. It is encrypted with Argon2id and AES-256-GCM using the password you choose.';

  @override
  String get backupPassword => 'Backup password';

  @override
  String get backupPasswordConfirm => 'Confirm password';

  @override
  String get backupPasswordHelper =>
      'At least 8 characters. Tessera cannot recover this password.';

  @override
  String get backupNoAccounts => 'Add an account before creating a backup';

  @override
  String get backupCreate => 'Create backup';

  @override
  String get backupProgress => 'Encrypting accounts…';

  @override
  String get backupReady => 'Backup ready';

  @override
  String get backupSave => 'Save backup file';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String get backupCancelled => 'Save cancelled';

  @override
  String get backupFailed => 'Backup could not be created';

  @override
  String get backupSecurityNote =>
      'The file contains your secrets, encrypted. Keep it somewhere safe and remember the password.';

  @override
  String get backupStepPassword => 'Password';

  @override
  String get backupStepReady => 'Ready';

  @override
  String get backupStepSave => 'Save';

  @override
  String get backupChangePassword => 'Change password';

  @override
  String get backupShareFailed => 'Could not open the share sheet';

  @override
  String get backupStrengthWeak => 'Weak password';

  @override
  String get backupStrengthGood => 'Reasonable password';

  @override
  String get backupStrengthStrong => 'Strong password';

  @override
  String get restoreTitle => 'Restore backup';

  @override
  String get restoreIntro =>
      'Choose a Tessera backup file. Nothing is imported until you enter its password and confirm.';

  @override
  String get restorePick => 'Choose backup file';

  @override
  String get restorePasswordTitle => 'Enter backup password';

  @override
  String get restoreVerify => 'Verify';

  @override
  String get restorePreviewTitle => 'Review restore';

  @override
  String restoreCreatedAt(String date) {
    return 'Created: $date';
  }

  @override
  String restoreAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String restoreDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicates',
      one: '1 duplicate',
      zero: 'No duplicates',
    );
    return '$_temp0';
  }

  @override
  String get restoreSkipSubtitle => 'Keep the accounts already on this device';

  @override
  String get restoreOverwriteSubtitle =>
      'Replace matching accounts with backup data';

  @override
  String get restoreOverwriteConfirmTitle => 'Overwrite existing accounts?';

  @override
  String restoreOverwriteConfirmBody(int added, int overwritten) {
    return 'This adds $added new accounts and replaces $overwritten existing ones. Replaced secrets cannot be recovered.';
  }

  @override
  String get restoreOverwriteConfirmAction => 'Overwrite';

  @override
  String get restoreStart => 'Restore accounts';

  @override
  String get restoreProgress => 'Decrypting and importing…';

  @override
  String restoreSuccess(int added, int updated, int skipped) {
    return '$added added · $updated replaced · $skipped skipped';
  }

  @override
  String get restoreFailed => 'Restore failed. No changes were saved.';

  @override
  String get restoreFileTooLarge =>
      'This file is too large to be a Tessera backup';

  @override
  String get restoreCorrupted =>
      'This file is damaged or is not a Tessera backup';

  @override
  String get restoreWrongPassword => 'Wrong password';

  @override
  String get restoreUnsupported => 'This backup was created by a newer version';

  @override
  String get restoreInvalid => 'The backup contains invalid accounts';

  @override
  String get restoreNoFile => 'No file selected';

  @override
  String get restoreDone => 'Restore complete';

  @override
  String get aboutTitle => 'About Tessera';

  @override
  String get aboutBody =>
      'A standalone, offline TOTP authenticator. No account, no cloud, no telemetry. Your secrets are encrypted with a key held by the device keystore.';

  @override
  String get aboutPrivacy => 'Privacy';

  @override
  String get aboutPrivacyBody =>
      'Tessera never sends account data or secrets over the network. The only optional network use is time synchronization, which exchanges timestamps with public NTP servers.';

  @override
  String get aboutLicenses => 'Open source licenses';

  @override
  String get aboutRfc => 'TOTP follows RFC 6238 and HOTP follows RFC 4226.';

  @override
  String get lockNow => 'Lock now';

  @override
  String get settingsTimeSyncSubtitle =>
      'Uses NTP when online; codes always work offline';

  @override
  String get restoreStrategy => 'If an account already exists';

  @override
  String get labelCode => 'Verification code';

  @override
  String get addPreviewDoneEditing => 'Done editing';

  @override
  String get addPreviewDefaultConfig => 'Standard: SHA1 · 6 digits · 30s';

  @override
  String get addPreviewDiscardTitle => 'Discard changes?';

  @override
  String get addPreviewDiscardBody =>
      'Your edits to this account have not been saved.';

  @override
  String get actionKeepEditing => 'Keep editing';

  @override
  String get actionDiscard => 'Discard';

  @override
  String get addPreviewEdit => 'Edit details';

  @override
  String get actionLockNow => 'Lock now';

  @override
  String get accountAdded => 'Account added';

  @override
  String get accountUpdated => 'Account updated';

  @override
  String get moreActions => 'More actions';
}
