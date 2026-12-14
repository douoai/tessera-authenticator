import '../../domain/entities/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';
import '../db/app_database.dart';

/// Drift-backed [SettingsRepository].
///
/// Each field is stored under the stable key exposed as a `static const` on
/// this class. Values are plain text:
///
/// * booleans: `true` / `false`
/// * [AutoLockDelay]: `immediate`, `30s`, `60s`, `300s`, `never`
/// * [AppThemeMode]: `system`, `light`, `dark`
/// * [AppLanguage]: `system`, `en`, `zh`
///
/// Reads are deliberately defensive. A missing row, an unknown token, or a
/// malformed value resolves to the [AppSettings] default for that single
/// field, so a corrupted preference can never prevent startup and never
/// affects unrelated settings.
final class SettingsRepositoryImpl implements SettingsRepository {
  /// Creates a repository over [database].
  SettingsRepositoryImpl({required AppDatabase database})
    // ignore: prefer_initializing_formals
    : _database = database;

  final AppDatabase _database;

  /// Whether the app lock is enabled (`true`/`false`).
  static const String keyLockEnabled = 'settings.lock.enabled';

  /// Whether unlocking is restricted to biometrics (`true`/`false`).
  static const String keyBiometricOnly = 'settings.lock.biometric_only';

  /// Background lock delay token.
  static const String keyAutoLock = 'settings.lock.auto_lock';

  /// Whether screen capture protection is requested (`true`/`false`).
  static const String keyScreenProtection =
      'settings.security.screen_protection';

  /// Whether the clipboard is cleared after copying (`true`/`false`).
  static const String keyClipboardClear = 'settings.security.clipboard_clear';

  /// Selected theme token.
  static const String keyTheme = 'settings.ui.theme';

  /// Selected language token.
  static const String keyLanguage = 'settings.ui.language';

  /// Home-list ordering token (`custom` / `alphabetical`).
  static const String keySortOrder = 'settings.ui.sort_order';

  /// Whether the first-run security primer was completed (`true`/`false`).
  static const String keyOnboardingSecurityPromptDone =
      'settings.onboarding.security_prompt_done';

  /// Every key written by [save], in a stable order.
  ///
  /// A successful [save] leaves exactly these nine keys present.
  static const List<String> allKeys = <String>[
    keyLockEnabled,
    keyBiometricOnly,
    keyAutoLock,
    keyScreenProtection,
    keyClipboardClear,
    keyTheme,
    keyLanguage,
    keySortOrder,
    keyOnboardingSecurityPromptDone,
  ];

  /// Loads the persisted settings in a single read.
  ///
  /// Fields are parsed independently; invalid values use the default from
  /// `const AppSettings()`.
  @override
  Future<AppSettings> load() async {
    final Map<String, String> raw = await _database.selectAllSettings();
    const AppSettings defaults = AppSettings();
    return AppSettings(
      lockEnabled: _decodeBool(raw[keyLockEnabled], defaults.lockEnabled),
      biometricOnly: _decodeBool(raw[keyBiometricOnly], defaults.biometricOnly),
      autoLock: _decodeAutoLock(raw[keyAutoLock], defaults.autoLock),
      screenProtection: _decodeBool(
        raw[keyScreenProtection],
        defaults.screenProtection,
      ),
      clipboardAutoClear: _decodeBool(
        raw[keyClipboardClear],
        defaults.clipboardAutoClear,
      ),
      themeMode: _decodeTheme(raw[keyTheme], defaults.themeMode),
      language: _decodeLanguage(raw[keyLanguage], defaults.language),
      sortOrder: _decodeSortOrder(raw[keySortOrder], defaults.sortOrder),
      securityPromptCompleted: _decodeBool(
        raw[keyOnboardingSecurityPromptDone],
        defaults.securityPromptCompleted,
      ),
    );
  }

  /// Writes every field in one transaction.
  ///
  /// [AppDatabase.writeSettings] wraps the eight upserts in a single
  /// transaction, so readers observe either the previous state or the
  /// complete new state.
  @override
  Future<void> save(AppSettings settings) {
    return _database.writeSettings(<String, String>{
      keyLockEnabled: _encodeBool(settings.lockEnabled),
      keyBiometricOnly: _encodeBool(settings.biometricOnly),
      keyAutoLock: _encodeAutoLock(settings.autoLock),
      keyScreenProtection: _encodeBool(settings.screenProtection),
      keyClipboardClear: _encodeBool(settings.clipboardAutoClear),
      keyTheme: _encodeTheme(settings.themeMode),
      keyLanguage: _encodeLanguage(settings.language),
      keySortOrder: _encodeSortOrder(settings.sortOrder),
      keyOnboardingSecurityPromptDone: _encodeBool(
        settings.securityPromptCompleted,
      ),
    });
  }

  static String _encodeBool(bool value) => value ? 'true' : 'false';

  static bool _decodeBool(String? raw, bool fallback) {
    return switch (raw) {
      'true' => true,
      'false' => false,
      _ => fallback,
    };
  }

  static String _encodeAutoLock(AutoLockDelay value) {
    return switch (value) {
      AutoLockDelay.immediately => 'immediate',
      AutoLockDelay.thirtySeconds => '30s',
      AutoLockDelay.oneMinute => '60s',
      AutoLockDelay.fiveMinutes => '300s',
      AutoLockDelay.never => 'never',
    };
  }

  static AutoLockDelay _decodeAutoLock(String? raw, AutoLockDelay fallback) {
    return switch (raw) {
      'immediate' => AutoLockDelay.immediately,
      '30s' => AutoLockDelay.thirtySeconds,
      '60s' => AutoLockDelay.oneMinute,
      '300s' => AutoLockDelay.fiveMinutes,
      'never' => AutoLockDelay.never,
      _ => fallback,
    };
  }

  static String _encodeTheme(AppThemeMode value) {
    return switch (value) {
      AppThemeMode.system => 'system',
      AppThemeMode.light => 'light',
      AppThemeMode.dark => 'dark',
    };
  }

  static AppThemeMode _decodeTheme(String? raw, AppThemeMode fallback) {
    return switch (raw) {
      'system' => AppThemeMode.system,
      'light' => AppThemeMode.light,
      'dark' => AppThemeMode.dark,
      _ => fallback,
    };
  }

  static String _encodeLanguage(AppLanguage value) {
    return switch (value) {
      AppLanguage.system => 'system',
      AppLanguage.english => 'en',
      AppLanguage.chinese => 'zh',
    };
  }

  static AppLanguage _decodeLanguage(String? raw, AppLanguage fallback) {
    return switch (raw) {
      'system' => AppLanguage.system,
      'en' => AppLanguage.english,
      'zh' => AppLanguage.chinese,
      _ => fallback,
    };
  }

  static String _encodeSortOrder(AccountSortOrder value) {
    return switch (value) {
      AccountSortOrder.custom => 'custom',
      AccountSortOrder.alphabetical => 'alphabetical',
    };
  }

  static AccountSortOrder _decodeSortOrder(
    String? raw,
    AccountSortOrder fallback,
  ) {
    return switch (raw) {
      'custom' => AccountSortOrder.custom,
      'alphabetical' => AccountSortOrder.alphabetical,
      _ => fallback,
    };
  }
}
