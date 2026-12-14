import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/data/db/app_database.dart';
import 'package:tessera_authenticator/data/settings/settings_repository_impl.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';

void main() {
  late AppDatabase database;
  late SettingsRepositoryImpl repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = SettingsRepositoryImpl(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  group('load', () {
    test('returns defaults on an empty database', () async {
      expect(await repository.load(), const AppSettings());
    });

    test('ignores unrelated keys', () async {
      await database.writeSettings(<String, String>{'unrelated.key': 'value'});

      expect(await repository.load(), const AppSettings());
    });

    test('uses the default only for fields whose key is missing', () async {
      const AppSettings saved = AppSettings(
        lockEnabled: true,
        biometricOnly: true,
        autoLock: AutoLockDelay.thirtySeconds,
        screenProtection: false,
        clipboardAutoClear: false,
        themeMode: AppThemeMode.dark,
        language: AppLanguage.chinese,
        sortOrder: AccountSortOrder.alphabetical,
        securityPromptCompleted: true,
      );
      await repository.save(saved);
      await database.deleteSettingsByPrefix(SettingsRepositoryImpl.keyTheme);

      expect(
        await repository.load(),
        saved.copyWith(themeMode: AppThemeMode.system),
      );
    });
  });

  group('save', () {
    test('writes exactly the documented keys', () async {
      await repository.save(const AppSettings());

      final Map<String, String> raw = await database.selectAllSettings();
      expect(raw.keys.toSet(), SettingsRepositoryImpl.allKeys.toSet());
      expect(raw, hasLength(SettingsRepositoryImpl.allKeys.length));
    });

    test('encodes every field with the documented token', () async {
      await repository.save(
        const AppSettings(
          lockEnabled: true,
          biometricOnly: true,
          autoLock: AutoLockDelay.fiveMinutes,
          screenProtection: false,
          clipboardAutoClear: false,
          themeMode: AppThemeMode.dark,
          language: AppLanguage.chinese,
          sortOrder: AccountSortOrder.alphabetical,
          securityPromptCompleted: true,
        ),
      );

      expect(await database.selectAllSettings(), <String, String>{
        SettingsRepositoryImpl.keyLockEnabled: 'true',
        SettingsRepositoryImpl.keyBiometricOnly: 'true',
        SettingsRepositoryImpl.keyAutoLock: '300s',
        SettingsRepositoryImpl.keyScreenProtection: 'false',
        SettingsRepositoryImpl.keyClipboardClear: 'false',
        SettingsRepositoryImpl.keyTheme: 'dark',
        SettingsRepositoryImpl.keyLanguage: 'zh',
        SettingsRepositoryImpl.keySortOrder: 'alphabetical',
        SettingsRepositoryImpl.keyOnboardingSecurityPromptDone: 'true',
      });
    });

    test('encodes every auto-lock delay', () async {
      const Map<AutoLockDelay, String> expected = <AutoLockDelay, String>{
        AutoLockDelay.immediately: 'immediate',
        AutoLockDelay.thirtySeconds: '30s',
        AutoLockDelay.oneMinute: '60s',
        AutoLockDelay.fiveMinutes: '300s',
        AutoLockDelay.never: 'never',
      };

      for (final MapEntry<AutoLockDelay, String> entry in expected.entries) {
        await repository.save(AppSettings(autoLock: entry.key));
        expect(
          await database.selectSetting(SettingsRepositoryImpl.keyAutoLock),
          entry.value,
          reason: entry.key.name,
        );
      }
    });

    test('encodes both sort orders', () async {
      const Map<AccountSortOrder, String> orders = <AccountSortOrder, String>{
        AccountSortOrder.custom: 'custom',
        AccountSortOrder.alphabetical: 'alphabetical',
      };

      for (final MapEntry<AccountSortOrder, String> entry in orders.entries) {
        await repository.save(AppSettings(sortOrder: entry.key));
        expect(
          await database.selectSetting(SettingsRepositoryImpl.keySortOrder),
          entry.value,
          reason: entry.key.name,
        );
      }
    });

    test('encodes every theme and language', () async {
      const Map<AppThemeMode, String> themes = <AppThemeMode, String>{
        AppThemeMode.system: 'system',
        AppThemeMode.light: 'light',
        AppThemeMode.dark: 'dark',
      };
      const Map<AppLanguage, String> languages = <AppLanguage, String>{
        AppLanguage.system: 'system',
        AppLanguage.english: 'en',
        AppLanguage.chinese: 'zh',
      };

      for (final MapEntry<AppThemeMode, String> entry in themes.entries) {
        await repository.save(AppSettings(themeMode: entry.key));
        expect(
          await database.selectSetting(SettingsRepositoryImpl.keyTheme),
          entry.value,
          reason: entry.key.name,
        );
      }
      for (final MapEntry<AppLanguage, String> entry in languages.entries) {
        await repository.save(AppSettings(language: entry.key));
        expect(
          await database.selectSetting(SettingsRepositoryImpl.keyLanguage),
          entry.value,
          reason: entry.key.name,
        );
      }
    });
  });

  group('round trip', () {
    test('round-trips every boolean combination', () async {
      for (var mask = 0; mask < 32; mask++) {
        final AppSettings settings = AppSettings(
          lockEnabled: (mask & 1) != 0,
          biometricOnly: (mask & 2) != 0,
          screenProtection: (mask & 4) != 0,
          clipboardAutoClear: (mask & 8) != 0,
          securityPromptCompleted: (mask & 16) != 0,
        );

        await repository.save(settings);

        expect(await repository.load(), settings, reason: 'mask $mask');
      }
    });

    test('round-trips every auto-lock delay', () async {
      for (final AutoLockDelay value in AutoLockDelay.values) {
        final AppSettings settings = AppSettings(autoLock: value);

        await repository.save(settings);

        expect(await repository.load(), settings, reason: value.name);
      }
    });

    test('round-trips every theme mode', () async {
      for (final AppThemeMode value in AppThemeMode.values) {
        final AppSettings settings = AppSettings(themeMode: value);

        await repository.save(settings);

        expect(await repository.load(), settings, reason: value.name);
      }
    });

    test('round-trips every language', () async {
      for (final AppLanguage value in AppLanguage.values) {
        final AppSettings settings = AppSettings(language: value);

        await repository.save(settings);

        expect(await repository.load(), settings, reason: value.name);
      }
    });

    test('round-trips every sort order', () async {
      for (final AccountSortOrder value in AccountSortOrder.values) {
        final AppSettings settings = AppSettings(sortOrder: value);

        await repository.save(settings);

        expect(await repository.load(), settings, reason: value.name);
      }
    });

    test('round-trips a fully populated non-default settings object', () async {
      const AppSettings settings = AppSettings(
        lockEnabled: true,
        biometricOnly: true,
        autoLock: AutoLockDelay.fiveMinutes,
        screenProtection: false,
        clipboardAutoClear: false,
        themeMode: AppThemeMode.dark,
        language: AppLanguage.chinese,
        sortOrder: AccountSortOrder.alphabetical,
        securityPromptCompleted: true,
      );

      await repository.save(settings);

      expect(await repository.load(), settings);
    });
  });

  group('corrupted values', () {
    test('falls back to defaults for every invalid field', () async {
      await repository.save(
        const AppSettings(
          lockEnabled: true,
          biometricOnly: true,
          autoLock: AutoLockDelay.thirtySeconds,
          screenProtection: false,
          clipboardAutoClear: false,
          themeMode: AppThemeMode.light,
          language: AppLanguage.english,
          securityPromptCompleted: true,
        ),
      );
      await database.writeSettings(<String, String>{
        SettingsRepositoryImpl.keyLockEnabled: 'yes',
        SettingsRepositoryImpl.keyBiometricOnly: '',
        SettingsRepositoryImpl.keyAutoLock: '5m',
        SettingsRepositoryImpl.keyScreenProtection: 'TRUE',
        SettingsRepositoryImpl.keyClipboardClear: '0',
        SettingsRepositoryImpl.keyTheme: 'sepia',
        SettingsRepositoryImpl.keyLanguage: 'fr',
        SettingsRepositoryImpl.keyOnboardingSecurityPromptDone: 'done',
      });

      expect(await repository.load(), const AppSettings());
    });

    test('keeps valid sibling fields when one value is corrupted', () async {
      const AppSettings saved = AppSettings(
        lockEnabled: true,
        biometricOnly: true,
        autoLock: AutoLockDelay.thirtySeconds,
        screenProtection: false,
        clipboardAutoClear: false,
        themeMode: AppThemeMode.dark,
        language: AppLanguage.chinese,
        sortOrder: AccountSortOrder.alphabetical,
        securityPromptCompleted: true,
      );
      await repository.save(saved);
      await database.writeSettings(<String, String>{
        SettingsRepositoryImpl.keyTheme: 'not-a-theme',
        SettingsRepositoryImpl.keyAutoLock: 'sometimes',
      });

      expect(
        await repository.load(),
        saved.copyWith(
          themeMode: AppThemeMode.system,
          autoLock: AutoLockDelay.oneMinute,
        ),
      );
    });
  });

  group('persistence', () {
    test('a recreated repository reads previously saved settings', () async {
      const AppSettings settings = AppSettings(
        lockEnabled: true,
        autoLock: AutoLockDelay.never,
        themeMode: AppThemeMode.light,
        language: AppLanguage.english,
      );
      await repository.save(settings);

      final SettingsRepositoryImpl reopened = SettingsRepositoryImpl(
        database: database,
      );

      expect(await reopened.load(), settings);
    });

    test('overwrites previous values completely', () async {
      await repository.save(
        const AppSettings(
          lockEnabled: true,
          biometricOnly: true,
          securityPromptCompleted: true,
          themeMode: AppThemeMode.dark,
          language: AppLanguage.chinese,
          autoLock: AutoLockDelay.fiveMinutes,
        ),
      );
      await repository.save(const AppSettings());

      expect(await database.selectAllSettings(), <String, String>{
        SettingsRepositoryImpl.keyLockEnabled: 'false',
        SettingsRepositoryImpl.keyBiometricOnly: 'false',
        SettingsRepositoryImpl.keyAutoLock: '60s',
        SettingsRepositoryImpl.keyScreenProtection: 'true',
        SettingsRepositoryImpl.keyClipboardClear: 'true',
        SettingsRepositoryImpl.keyTheme: 'system',
        SettingsRepositoryImpl.keyLanguage: 'system',
        SettingsRepositoryImpl.keySortOrder: 'custom',
        SettingsRepositoryImpl.keyOnboardingSecurityPromptDone: 'false',
      });
      expect(await repository.load(), const AppSettings());
    });
  });
}
