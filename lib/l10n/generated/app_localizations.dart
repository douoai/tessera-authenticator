import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Tessera'**
  String get appName;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get actionClearSearch;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionDeletePermanently.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get actionDeletePermanently;

  /// No description provided for @actionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// No description provided for @actionCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get actionCopy;

  /// No description provided for @actionShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get actionShowPassword;

  /// No description provided for @actionHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get actionHidePassword;

  /// No description provided for @copyCodeDone.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copyCodeDone;

  /// No description provided for @actionOpenDetails.
  ///
  /// In en, this message translates to:
  /// **'Open details'**
  String get actionOpenDetails;

  /// No description provided for @actionMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get actionMoveUp;

  /// No description provided for @actionMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get actionMoveDown;

  /// No description provided for @reorderHandle.
  ///
  /// In en, this message translates to:
  /// **'Reorder {title}'**
  String reorderHandle(String title);

  /// No description provided for @appLockedSemantics.
  ///
  /// In en, this message translates to:
  /// **'Tessera is locked'**
  String get appLockedSemantics;

  /// No description provided for @cardSemantics.
  ///
  /// In en, this message translates to:
  /// **'{title} code: {digits}. Tap to open details'**
  String cardSemantics(String title, String digits);

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get actionNotNow;

  /// No description provided for @actionEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get actionEnable;

  /// No description provided for @actionSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get actionSearch;

  /// No description provided for @actionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get actionSettings;

  /// No description provided for @actionAddAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get actionAddAccount;

  /// No description provided for @actionUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get actionUnlock;

  /// No description provided for @actionOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get actionOpenSettings;

  /// No description provided for @actionSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get actionSyncNow;

  /// No description provided for @actionChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get actionChooseFile;

  /// No description provided for @actionChangeFile.
  ///
  /// In en, this message translates to:
  /// **'Change file'**
  String get actionChangeFile;

  /// No description provided for @restoreStepFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get restoreStepFile;

  /// No description provided for @restoreStepPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get restoreStepPassword;

  /// No description provided for @restoreStepImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get restoreStepImport;

  /// No description provided for @actionShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get actionShare;

  /// No description provided for @actionSaveFile.
  ///
  /// In en, this message translates to:
  /// **'Save file'**
  String get actionSaveFile;

  /// No description provided for @actionStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get actionStart;

  /// No description provided for @actionVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get actionVerify;

  /// No description provided for @actionScanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get actionScanAgain;

  /// No description provided for @actionChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get actionChange;

  /// No description provided for @actionClearData.
  ///
  /// In en, this message translates to:
  /// **'Erase all data'**
  String get actionClearData;

  /// No description provided for @labelIssuer.
  ///
  /// In en, this message translates to:
  /// **'Issuer'**
  String get labelIssuer;

  /// No description provided for @labelAccountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get labelAccountName;

  /// No description provided for @labelAlgorithm.
  ///
  /// In en, this message translates to:
  /// **'Algorithm'**
  String get labelAlgorithm;

  /// No description provided for @labelDigits.
  ///
  /// In en, this message translates to:
  /// **'Digits'**
  String get labelDigits;

  /// No description provided for @labelPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get labelPeriod;

  /// No description provided for @labelT0.
  ///
  /// In en, this message translates to:
  /// **'T0'**
  String get labelT0;

  /// No description provided for @labelAddedAt.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get labelAddedAt;

  /// No description provided for @labelUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get labelUpdatedAt;

  /// No description provided for @labelVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get labelVersion;

  /// No description provided for @labelPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get labelPassword;

  /// No description provided for @labelConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get labelConfirmPassword;

  /// No description provided for @labelAccounts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No accounts} =1{1 account} other{{count} accounts}}'**
  String labelAccounts(int count);

  /// No description provided for @labelSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String labelSeconds(int seconds);

  /// No description provided for @labelSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get labelSkip;

  /// No description provided for @labelSecondsRemaining.
  ///
  /// In en, this message translates to:
  /// **'{seconds} seconds remaining'**
  String labelSecondsRemaining(int seconds);

  /// No description provided for @configDigitsChip.
  ///
  /// In en, this message translates to:
  /// **'{count} digits'**
  String configDigitsChip(int count);

  /// No description provided for @labelOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get labelOverwrite;

  /// No description provided for @labelNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get labelNever;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get copiedToClipboard;

  /// No description provided for @copiedToClipboardAutoClear.
  ///
  /// In en, this message translates to:
  /// **'Code copied · clipboard clears in 30s'**
  String get copiedToClipboardAutoClear;

  /// No description provided for @codeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get codeUnavailable;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get unknownError;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredField;

  /// No description provided for @passwordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters'**
  String get passwordMinLength;

  /// No description provided for @passwordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordMismatch;

  /// No description provided for @searchResults.
  ///
  /// In en, this message translates to:
  /// **'Results: {count}'**
  String searchResults(int count);

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search issuer or account'**
  String get searchHint;

  /// No description provided for @confirmDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get confirmDeleteTitle;

  /// No description provided for @confirmDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the account and its secret from this device. It cannot be undone.'**
  String get confirmDeleteBody;

  /// No description provided for @errVaultLocked.
  ///
  /// In en, this message translates to:
  /// **'Unlock the app to continue'**
  String get errVaultLocked;

  /// No description provided for @errDuplicateAccount.
  ///
  /// In en, this message translates to:
  /// **'An account with this issuer and name already exists'**
  String get errDuplicateAccount;

  /// No description provided for @errDuplicateSecret.
  ///
  /// In en, this message translates to:
  /// **'This secret is already used by another account'**
  String get errDuplicateSecret;

  /// No description provided for @errInvalidQr.
  ///
  /// In en, this message translates to:
  /// **'This QR code is not a valid TOTP account'**
  String get errInvalidQr;

  /// No description provided for @errInvalidSecret.
  ///
  /// In en, this message translates to:
  /// **'The secret is not valid Base32'**
  String get errInvalidSecret;

  /// No description provided for @errInvalidDigits.
  ///
  /// In en, this message translates to:
  /// **'Digits must be 6, 7 or 8'**
  String get errInvalidDigits;

  /// No description provided for @errInvalidPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period must be between 1 and 300 seconds'**
  String get errInvalidPeriod;

  /// No description provided for @errInvalidT0.
  ///
  /// In en, this message translates to:
  /// **'T0 must be between 0 and 4102444800 seconds'**
  String get errInvalidT0;

  /// No description provided for @errInvalidAlgorithm.
  ///
  /// In en, this message translates to:
  /// **'Unsupported algorithm'**
  String get errInvalidAlgorithm;

  /// No description provided for @errInvalidLabel.
  ///
  /// In en, this message translates to:
  /// **'Issuer or account name is invalid'**
  String get errInvalidLabel;

  /// No description provided for @errLabelTooLong.
  ///
  /// In en, this message translates to:
  /// **'Issuer or account name is too long'**
  String get errLabelTooLong;

  /// No description provided for @errCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access was denied'**
  String get errCameraDenied;

  /// No description provided for @errCameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Camera is unavailable'**
  String get errCameraUnavailable;

  /// No description provided for @errSecureStorage.
  ///
  /// In en, this message translates to:
  /// **'Secure storage is unavailable on this device'**
  String get errSecureStorage;

  /// No description provided for @errMasterKeyMissing.
  ///
  /// In en, this message translates to:
  /// **'The encryption key is missing'**
  String get errMasterKeyMissing;

  /// No description provided for @errMasterKeyMismatch.
  ///
  /// In en, this message translates to:
  /// **'The encryption key does not match this data'**
  String get errMasterKeyMismatch;

  /// No description provided for @errCrypto.
  ///
  /// In en, this message translates to:
  /// **'Decryption failed'**
  String get errCrypto;

  /// No description provided for @errBackupCorrupted.
  ///
  /// In en, this message translates to:
  /// **'The backup file is damaged'**
  String get errBackupCorrupted;

  /// No description provided for @errBackupWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password, or the file is damaged'**
  String get errBackupWrongPassword;

  /// No description provided for @errBackupUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This backup version is not supported'**
  String get errBackupUnsupported;

  /// No description provided for @errBackupTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The backup file is too large'**
  String get errBackupTooLarge;

  /// No description provided for @errBackupContent.
  ///
  /// In en, this message translates to:
  /// **'The backup contains invalid account data'**
  String get errBackupContent;

  /// No description provided for @errBiometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication is unavailable'**
  String get errBiometricUnavailable;

  /// No description provided for @errBiometricFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed'**
  String get errBiometricFailed;

  /// No description provided for @errBiometricLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again later'**
  String get errBiometricLockedOut;

  /// No description provided for @errBiometricNotEnrolled.
  ///
  /// In en, this message translates to:
  /// **'No fingerprint or face is enrolled'**
  String get errBiometricNotEnrolled;

  /// No description provided for @errBiometricCancelled.
  ///
  /// In en, this message translates to:
  /// **'Authentication cancelled'**
  String get errBiometricCancelled;

  /// No description provided for @errBiometricUiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Device authentication is not available in this app session'**
  String get errBiometricUiUnavailable;

  /// No description provided for @errTimeSync.
  ///
  /// In en, this message translates to:
  /// **'Could not reach a time server'**
  String get errTimeSync;

  /// No description provided for @errAccountMissing.
  ///
  /// In en, this message translates to:
  /// **'This account no longer exists'**
  String get errAccountMissing;

  /// No description provided for @errOtpUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A code cannot be generated for the current time'**
  String get errOtpUnavailable;

  /// No description provided for @errDatabase.
  ///
  /// In en, this message translates to:
  /// **'Local storage failed'**
  String get errDatabase;

  /// No description provided for @errInvalidAccountData.
  ///
  /// In en, this message translates to:
  /// **'Account data is invalid'**
  String get errInvalidAccountData;

  /// No description provided for @errDraftMissing.
  ///
  /// In en, this message translates to:
  /// **'The pending secret expired. Please start again'**
  String get errDraftMissing;

  /// No description provided for @errBackupCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get errBackupCancelled;

  /// No description provided for @homeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get homeEmptyTitle;

  /// No description provided for @homeEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add your first authenticator account by scanning a QR code or entering a setup key.'**
  String get homeEmptyBody;

  /// No description provided for @homeScanButton.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get homeScanButton;

  /// No description provided for @homeRestoreFromBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get homeRestoreFromBackup;

  /// No description provided for @homeManualButton.
  ///
  /// In en, this message translates to:
  /// **'Enter setup key'**
  String get homeManualButton;

  /// No description provided for @homeNoResults.
  ///
  /// In en, this message translates to:
  /// **'No accounts match your search'**
  String get homeNoResults;

  /// No description provided for @homeSortCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom order'**
  String get homeSortCustom;

  /// No description provided for @homeSortAlphabetical.
  ///
  /// In en, this message translates to:
  /// **'Alphabetical'**
  String get homeSortAlphabetical;

  /// No description provided for @homeSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort accounts'**
  String get homeSortTitle;

  /// No description provided for @homeReorderTitle.
  ///
  /// In en, this message translates to:
  /// **'Reorder accounts'**
  String get homeReorderTitle;

  /// No description provided for @homeReorderHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the handles to change the order.'**
  String get homeReorderHint;

  /// No description provided for @homeClockSuspect.
  ///
  /// In en, this message translates to:
  /// **'Device clock changed · using protected time'**
  String get homeClockSuspect;

  /// No description provided for @homeSyncSynced.
  ///
  /// In en, this message translates to:
  /// **'Time synced'**
  String get homeSyncSynced;

  /// No description provided for @homeSyncCached.
  ///
  /// In en, this message translates to:
  /// **'Cached time'**
  String get homeSyncCached;

  /// No description provided for @homeSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Offline · using device time'**
  String get homeSyncFailed;

  /// No description provided for @homeSyncNever.
  ///
  /// In en, this message translates to:
  /// **'Time not synced'**
  String get homeSyncNever;

  /// No description provided for @lockTitle.
  ///
  /// In en, this message translates to:
  /// **'Tessera is locked'**
  String get lockTitle;

  /// No description provided for @lockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock to view your verification codes.'**
  String get lockSubtitle;

  /// No description provided for @lockUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get lockUnlock;

  /// No description provided for @lockUseDeviceCredential.
  ///
  /// In en, this message translates to:
  /// **'Use device PIN'**
  String get lockUseDeviceCredential;

  /// No description provided for @lockBiometricFallbackNotice.
  ///
  /// In en, this message translates to:
  /// **'Biometrics are unavailable. Device PIN unlock has been restored.'**
  String get lockBiometricFallbackNotice;

  /// No description provided for @lockAuthenticating.
  ///
  /// In en, this message translates to:
  /// **'Authenticating…'**
  String get lockAuthenticating;

  /// No description provided for @lockFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not verify your identity'**
  String get lockFailed;

  /// No description provided for @lockPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Secrets stay on this device'**
  String get lockPrivacyNote;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Protect your codes'**
  String get setupTitle;

  /// No description provided for @setupBody.
  ///
  /// In en, this message translates to:
  /// **'Tessera keeps every account encrypted on this device. Add a lock so nobody can open the app and read your codes.'**
  String get setupBody;

  /// No description provided for @setupEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable app lock'**
  String get setupEnable;

  /// No description provided for @setupFeatureLocal.
  ///
  /// In en, this message translates to:
  /// **'Offline and local-only'**
  String get setupFeatureLocal;

  /// No description provided for @setupFeatureBiometric.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint or face unlock'**
  String get setupFeatureBiometric;

  /// No description provided for @setupFeatureBackup.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backups with your own password'**
  String get setupFeatureBackup;

  /// No description provided for @setupNoAuthTitle.
  ///
  /// In en, this message translates to:
  /// **'No device authentication'**
  String get setupNoAuthTitle;

  /// No description provided for @setupNoAuthBody.
  ///
  /// In en, this message translates to:
  /// **'Set up a fingerprint, face, or screen lock in your device settings, then return here to enable the app lock.'**
  String get setupNoAuthBody;

  /// No description provided for @detailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Account details'**
  String get detailsTitle;

  /// No description provided for @detailsCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get detailsCopyCode;

  /// No description provided for @detailsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this account?'**
  String get detailsDeleteTitle;

  /// No description provided for @detailsDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This account and its secret will be permanently removed from this device.'**
  String get detailsDeleteBody;

  /// No description provided for @editTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit account'**
  String get editTitle;

  /// No description provided for @editSecretOptional.
  ///
  /// In en, this message translates to:
  /// **'New setup key (optional)'**
  String get editSecretOptional;

  /// No description provided for @editSecretHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to keep the current secret.'**
  String get editSecretHelper;

  /// No description provided for @editShowSecret.
  ///
  /// In en, this message translates to:
  /// **'Show secret'**
  String get editShowSecret;

  /// No description provided for @editHideSecret.
  ///
  /// In en, this message translates to:
  /// **'Hide secret'**
  String get editHideSecret;

  /// No description provided for @editReplaceWarning.
  ///
  /// In en, this message translates to:
  /// **'Replacing the secret immediately invalidates the old one for this account.'**
  String get editReplaceWarning;

  /// No description provided for @editReplaceConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace this account\'s secret?'**
  String get editReplaceConfirmTitle;

  /// No description provided for @editReplaceConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This immediately replaces the setup key for {account}.'**
  String editReplaceConfirmBody(String account);

  /// No description provided for @editReplaceConfirmCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'New code from this key'**
  String get editReplaceConfirmCodeLabel;

  /// No description provided for @editReplaceConfirmWarning.
  ///
  /// In en, this message translates to:
  /// **'The old key stops working at once. If you cancel, nothing changes.'**
  String get editReplaceConfirmWarning;

  /// No description provided for @editReplaceConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Replace key'**
  String get editReplaceConfirmAction;

  /// No description provided for @addTitle.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addTitle;

  /// No description provided for @addManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter setup key'**
  String get addManualTitle;

  /// No description provided for @addManualSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Type the Base32 setup key by hand'**
  String get addManualSubtitle;

  /// No description provided for @addPasteLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste setup link'**
  String get addPasteLinkTitle;

  /// No description provided for @addPasteLinkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import an otpauth:// link copied from a service'**
  String get addPasteLinkSubtitle;

  /// No description provided for @addPasteLinkHint.
  ///
  /// In en, this message translates to:
  /// **'otpauth://totp/...'**
  String get addPasteLinkHint;

  /// No description provided for @addPasteLinkHelper.
  ///
  /// In en, this message translates to:
  /// **'The link is parsed on this device and never sent anywhere. It contains your setup key.'**
  String get addPasteLinkHelper;

  /// No description provided for @addPasteLinkEmpty.
  ///
  /// In en, this message translates to:
  /// **'Paste a setup link first'**
  String get addPasteLinkEmpty;

  /// No description provided for @addT0Helper.
  ///
  /// In en, this message translates to:
  /// **'Unix time origin in seconds; 0 is the standard value.'**
  String get addT0Helper;

  /// No description provided for @addScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get addScanTitle;

  /// No description provided for @addScanHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the QR code shown by the service you are adding.'**
  String get addScanHint;

  /// No description provided for @addScanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get addScanAgain;

  /// No description provided for @addTorchOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on flashlight'**
  String get addTorchOn;

  /// No description provided for @addTorchOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off flashlight'**
  String get addTorchOff;

  /// No description provided for @addGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get addGallery;

  /// No description provided for @addPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review account'**
  String get addPreviewTitle;

  /// No description provided for @addSaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addSaveAccount;

  /// No description provided for @addIssuerHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Microsoft'**
  String get addIssuerHint;

  /// No description provided for @addAccountHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. alice@example.com'**
  String get addAccountHint;

  /// No description provided for @addSecretHint.
  ///
  /// In en, this message translates to:
  /// **'Base32 setup key'**
  String get addSecretHint;

  /// No description provided for @addSecretHelper.
  ///
  /// In en, this message translates to:
  /// **'Spaces and dashes are ignored. The key is stored encrypted.'**
  String get addSecretHelper;

  /// No description provided for @addAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get addAdvanced;

  /// No description provided for @addPreviewCode.
  ///
  /// In en, this message translates to:
  /// **'Live preview'**
  String get addPreviewCode;

  /// No description provided for @addPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable at the current time'**
  String get addPreviewUnavailable;

  /// No description provided for @addIssuerConflict.
  ///
  /// In en, this message translates to:
  /// **'The QR label issuer differs from the issuer parameter. Using the parameter value.'**
  String get addIssuerConflict;

  /// No description provided for @addInvalidIssuer.
  ///
  /// In en, this message translates to:
  /// **'Issuer is too long or contains control characters'**
  String get addInvalidIssuer;

  /// No description provided for @addInvalidAccount.
  ///
  /// In en, this message translates to:
  /// **'Account name is too long or contains control characters'**
  String get addInvalidAccount;

  /// No description provided for @addCameraPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera permission needed'**
  String get addCameraPermissionTitle;

  /// No description provided for @addCameraPermissionBody.
  ///
  /// In en, this message translates to:
  /// **'Tessera needs camera access only to scan QR codes. You can allow it in your device settings.'**
  String get addCameraPermissionBody;

  /// No description provided for @addDuplicateTitle.
  ///
  /// In en, this message translates to:
  /// **'Account already added'**
  String get addDuplicateTitle;

  /// No description provided for @addDuplicateBody.
  ///
  /// In en, this message translates to:
  /// **'An account with the same issuer and name exists. Edit the existing account instead.'**
  String get addDuplicateBody;

  /// No description provided for @addScanFromGalleryFailed.
  ///
  /// In en, this message translates to:
  /// **'No QR code was found in that image'**
  String get addScanFromGalleryFailed;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecurity;

  /// No description provided for @settingsAppLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get settingsAppLock;

  /// No description provided for @settingsAppLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask for authentication when opening Tessera'**
  String get settingsAppLockSubtitle;

  /// No description provided for @settingsBiometricOnly.
  ///
  /// In en, this message translates to:
  /// **'Biometrics only'**
  String get settingsBiometricOnly;

  /// No description provided for @settingsBiometricOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Do not allow the device PIN as a fallback'**
  String get settingsBiometricOnlySubtitle;

  /// No description provided for @settingsBiometricOnlyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Set up a fingerprint or face in device settings first'**
  String get settingsBiometricOnlyUnavailable;

  /// No description provided for @settingsBiometricOnlyWarning.
  ///
  /// In en, this message translates to:
  /// **'If biometrics become unavailable, Tessera restores device PIN unlock to avoid locking you out'**
  String get settingsBiometricOnlyWarning;

  /// No description provided for @settingsAutoLock.
  ///
  /// In en, this message translates to:
  /// **'Lock after leaving the app'**
  String get settingsAutoLock;

  /// No description provided for @settingsAutoLockImmediate.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get settingsAutoLockImmediate;

  /// No description provided for @settingsAutoLock30s.
  ///
  /// In en, this message translates to:
  /// **'After 30 seconds'**
  String get settingsAutoLock30s;

  /// No description provided for @settingsAutoLock1m.
  ///
  /// In en, this message translates to:
  /// **'After 1 minute'**
  String get settingsAutoLock1m;

  /// No description provided for @settingsAutoLock5m.
  ///
  /// In en, this message translates to:
  /// **'After 5 minutes'**
  String get settingsAutoLock5m;

  /// No description provided for @settingsAutoLockNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get settingsAutoLockNever;

  /// No description provided for @settingsScreenProtection.
  ///
  /// In en, this message translates to:
  /// **'Block screenshots'**
  String get settingsScreenProtection;

  /// No description provided for @settingsScreenProtectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prevents screenshots and recents previews'**
  String get settingsScreenProtectionSubtitle;

  /// No description provided for @settingsScreenProtectionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not supported on this device'**
  String get settingsScreenProtectionUnavailable;

  /// No description provided for @settingsScreenProtectionIos.
  ///
  /// In en, this message translates to:
  /// **'Protect screen'**
  String get settingsScreenProtectionIos;

  /// No description provided for @settingsScreenProtectionSubtitleIos.
  ///
  /// In en, this message translates to:
  /// **'Hides codes in the task switcher and screen recordings. iOS does not let apps block screenshots.'**
  String get settingsScreenProtectionSubtitleIos;

  /// No description provided for @settingsClipboardClear.
  ///
  /// In en, this message translates to:
  /// **'Clear clipboard'**
  String get settingsClipboardClear;

  /// No description provided for @settingsClipboardClearSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clear a copied code after 30 seconds'**
  String get settingsClipboardClearSubtitle;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// No description provided for @settingsLanguageChinese.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get settingsLanguageChinese;

  /// No description provided for @settingsData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get settingsData;

  /// No description provided for @settingsBackup.
  ///
  /// In en, this message translates to:
  /// **'Create encrypted backup'**
  String get settingsBackup;

  /// No description provided for @settingsBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protect every account with a password'**
  String get settingsBackupSubtitle;

  /// No description provided for @settingsRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get settingsRestore;

  /// No description provided for @settingsRestoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import accounts from a Tessera backup'**
  String get settingsRestoreSubtitle;

  /// No description provided for @settingsTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get settingsTime;

  /// No description provided for @settingsTimeSync.
  ///
  /// In en, this message translates to:
  /// **'Time synchronization'**
  String get settingsTimeSync;

  /// No description provided for @settingsTimeOffset.
  ///
  /// In en, this message translates to:
  /// **'Offset: {milliseconds} ms'**
  String settingsTimeOffset(int milliseconds);

  /// No description provided for @settingsTimeLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {time}'**
  String settingsTimeLastSync(String time);

  /// No description provided for @settingsTimeServer.
  ///
  /// In en, this message translates to:
  /// **'Server: {server}'**
  String settingsTimeServer(String server);

  /// No description provided for @settingsTimeNever.
  ///
  /// In en, this message translates to:
  /// **'Never synced'**
  String get settingsTimeNever;

  /// No description provided for @settingsTimeSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get settingsTimeSynced;

  /// No description provided for @settingsTimeCached.
  ///
  /// In en, this message translates to:
  /// **'Using cached offset'**
  String get settingsTimeCached;

  /// No description provided for @settingsTimeFailed.
  ///
  /// In en, this message translates to:
  /// **'Last sync failed'**
  String get settingsTimeFailed;

  /// No description provided for @settingsClockSuspect.
  ///
  /// In en, this message translates to:
  /// **'The device clock changed unexpectedly. Tessera is using its own monotonic time.'**
  String get settingsClockSuspect;

  /// No description provided for @settingsSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get settingsSyncing;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacy;

  /// No description provided for @settingsPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'Tessera has no accounts, no servers, no analytics, and no network calls for codes. Everything stays on this device.'**
  String get settingsPrivacyBody;

  /// No description provided for @settingsLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open source licenses'**
  String get settingsLicenses;

  /// No description provided for @settingsClearData.
  ///
  /// In en, this message translates to:
  /// **'Erase all data'**
  String get settingsClearData;

  /// No description provided for @settingsClearDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Delete accounts and the encryption key'**
  String get settingsClearDataSubtitle;

  /// No description provided for @settingsClearDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Erase everything?'**
  String get settingsClearDataTitle;

  /// No description provided for @settingsClearDataBody.
  ///
  /// In en, this message translates to:
  /// **'All accounts, secrets, and the master key will be deleted from this device. This cannot be undone. Make sure you have a backup.'**
  String get settingsClearDataBody;

  /// No description provided for @settingsClearDataConfirm.
  ///
  /// In en, this message translates to:
  /// **'Erase permanently'**
  String get settingsClearDataConfirm;

  /// No description provided for @settingsDangerZone.
  ///
  /// In en, this message translates to:
  /// **'Danger zone'**
  String get settingsDangerZone;

  /// No description provided for @settingsCleared.
  ///
  /// In en, this message translates to:
  /// **'All local data was erased'**
  String get settingsCleared;

  /// No description provided for @settingsBiometricEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to continue'**
  String get settingsBiometricEnableTitle;

  /// No description provided for @settingsBiometricEnableBody.
  ///
  /// In en, this message translates to:
  /// **'Confirm your identity before changing app lock settings.'**
  String get settingsBiometricEnableBody;

  /// No description provided for @settingsLockDisableTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off app lock?'**
  String get settingsLockDisableTitle;

  /// No description provided for @settingsLockDisableBody.
  ///
  /// In en, this message translates to:
  /// **'Anyone with this unlocked device will be able to open Tessera and read your codes.'**
  String get settingsLockDisableBody;

  /// No description provided for @settingsNoAuthWarning.
  ///
  /// In en, this message translates to:
  /// **'Set up device authentication before enabling the app lock.'**
  String get settingsNoAuthWarning;

  /// No description provided for @backupTitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup'**
  String get backupTitle;

  /// No description provided for @backupIntro.
  ///
  /// In en, this message translates to:
  /// **'Create a single file containing every account. It is encrypted with Argon2id and AES-256-GCM using the password you choose.'**
  String get backupIntro;

  /// No description provided for @backupPassword.
  ///
  /// In en, this message translates to:
  /// **'Backup password'**
  String get backupPassword;

  /// No description provided for @backupPasswordConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get backupPasswordConfirm;

  /// No description provided for @backupPasswordHelper.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters. Tessera cannot recover this password.'**
  String get backupPasswordHelper;

  /// No description provided for @backupNoAccounts.
  ///
  /// In en, this message translates to:
  /// **'Add an account before creating a backup'**
  String get backupNoAccounts;

  /// No description provided for @backupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get backupCreate;

  /// No description provided for @backupProgress.
  ///
  /// In en, this message translates to:
  /// **'Encrypting accounts…'**
  String get backupProgress;

  /// No description provided for @backupReady.
  ///
  /// In en, this message translates to:
  /// **'Backup ready'**
  String get backupReady;

  /// No description provided for @backupSave.
  ///
  /// In en, this message translates to:
  /// **'Save backup file'**
  String get backupSave;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// No description provided for @backupCancelled.
  ///
  /// In en, this message translates to:
  /// **'Save cancelled'**
  String get backupCancelled;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup could not be created'**
  String get backupFailed;

  /// No description provided for @backupSecurityNote.
  ///
  /// In en, this message translates to:
  /// **'The file contains your secrets, encrypted. Keep it somewhere safe and remember the password.'**
  String get backupSecurityNote;

  /// No description provided for @backupStepPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get backupStepPassword;

  /// No description provided for @backupStepReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get backupStepReady;

  /// No description provided for @backupStepSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get backupStepSave;

  /// No description provided for @backupChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get backupChangePassword;

  /// No description provided for @backupShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the share sheet'**
  String get backupShareFailed;

  /// No description provided for @backupStrengthWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak password'**
  String get backupStrengthWeak;

  /// No description provided for @backupStrengthGood.
  ///
  /// In en, this message translates to:
  /// **'Reasonable password'**
  String get backupStrengthGood;

  /// No description provided for @backupStrengthStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong password'**
  String get backupStrengthStrong;

  /// No description provided for @restoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get restoreTitle;

  /// No description provided for @restoreIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose a Tessera backup file. Nothing is imported until you enter its password and confirm.'**
  String get restoreIntro;

  /// No description provided for @restorePick.
  ///
  /// In en, this message translates to:
  /// **'Choose backup file'**
  String get restorePick;

  /// No description provided for @restorePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter backup password'**
  String get restorePasswordTitle;

  /// No description provided for @restoreVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get restoreVerify;

  /// No description provided for @restorePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review restore'**
  String get restorePreviewTitle;

  /// No description provided for @restoreCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created: {date}'**
  String restoreCreatedAt(String date);

  /// No description provided for @restoreAccountCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 account} other{{count} accounts}}'**
  String restoreAccountCount(int count);

  /// No description provided for @restoreDuplicates.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No duplicates} =1{1 duplicate} other{{count} duplicates}}'**
  String restoreDuplicates(int count);

  /// No description provided for @restoreSkipSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep the accounts already on this device'**
  String get restoreSkipSubtitle;

  /// No description provided for @restoreOverwriteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Replace matching accounts with backup data'**
  String get restoreOverwriteSubtitle;

  /// No description provided for @restoreOverwriteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Overwrite existing accounts?'**
  String get restoreOverwriteConfirmTitle;

  /// No description provided for @restoreOverwriteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This adds {added} new accounts and replaces {overwritten} existing ones. Replaced secrets cannot be recovered.'**
  String restoreOverwriteConfirmBody(int added, int overwritten);

  /// No description provided for @restoreOverwriteConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get restoreOverwriteConfirmAction;

  /// No description provided for @restoreStart.
  ///
  /// In en, this message translates to:
  /// **'Restore accounts'**
  String get restoreStart;

  /// No description provided for @restoreProgress.
  ///
  /// In en, this message translates to:
  /// **'Decrypting and importing…'**
  String get restoreProgress;

  /// No description provided for @restoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'{added} added · {updated} replaced · {skipped} skipped'**
  String restoreSuccess(int added, int updated, int skipped);

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed. No changes were saved.'**
  String get restoreFailed;

  /// No description provided for @restoreFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is too large to be a Tessera backup'**
  String get restoreFileTooLarge;

  /// No description provided for @restoreCorrupted.
  ///
  /// In en, this message translates to:
  /// **'This file is damaged or is not a Tessera backup'**
  String get restoreCorrupted;

  /// No description provided for @restoreWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password'**
  String get restoreWrongPassword;

  /// No description provided for @restoreUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This backup was created by a newer version'**
  String get restoreUnsupported;

  /// No description provided for @restoreInvalid.
  ///
  /// In en, this message translates to:
  /// **'The backup contains invalid accounts'**
  String get restoreInvalid;

  /// No description provided for @restoreNoFile.
  ///
  /// In en, this message translates to:
  /// **'No file selected'**
  String get restoreNoFile;

  /// No description provided for @restoreDone.
  ///
  /// In en, this message translates to:
  /// **'Restore complete'**
  String get restoreDone;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About Tessera'**
  String get aboutTitle;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'A standalone, offline TOTP authenticator. No account, no cloud, no telemetry. Your secrets are encrypted with a key held by the device keystore.'**
  String get aboutBody;

  /// No description provided for @aboutPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get aboutPrivacy;

  /// No description provided for @aboutPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'Tessera never sends account data or secrets over the network. The only optional network use is time synchronization, which exchanges timestamps with public NTP servers.'**
  String get aboutPrivacyBody;

  /// No description provided for @aboutLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open source licenses'**
  String get aboutLicenses;

  /// No description provided for @aboutRfc.
  ///
  /// In en, this message translates to:
  /// **'TOTP follows RFC 6238 and HOTP follows RFC 4226.'**
  String get aboutRfc;

  /// No description provided for @lockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get lockNow;

  /// No description provided for @settingsTimeSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Uses NTP when online; codes always work offline'**
  String get settingsTimeSyncSubtitle;

  /// No description provided for @restoreStrategy.
  ///
  /// In en, this message translates to:
  /// **'If an account already exists'**
  String get restoreStrategy;

  /// No description provided for @labelCode.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get labelCode;

  /// No description provided for @addPreviewDoneEditing.
  ///
  /// In en, this message translates to:
  /// **'Done editing'**
  String get addPreviewDoneEditing;

  /// No description provided for @addPreviewDefaultConfig.
  ///
  /// In en, this message translates to:
  /// **'Standard: SHA1 · 6 digits · 30s'**
  String get addPreviewDefaultConfig;

  /// No description provided for @addPreviewDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get addPreviewDiscardTitle;

  /// No description provided for @addPreviewDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'Your edits to this account have not been saved.'**
  String get addPreviewDiscardBody;

  /// No description provided for @actionKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get actionKeepEditing;

  /// No description provided for @actionDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get actionDiscard;

  /// No description provided for @addPreviewEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get addPreviewEdit;

  /// No description provided for @actionLockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get actionLockNow;

  /// No description provided for @accountAdded.
  ///
  /// In en, this message translates to:
  /// **'Account added'**
  String get accountAdded;

  /// No description provided for @accountUpdated.
  ///
  /// In en, this message translates to:
  /// **'Account updated'**
  String get accountUpdated;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
