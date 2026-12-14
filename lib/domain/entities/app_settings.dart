import 'package:equatable/equatable.dart';

/// UI theme preference, independent of Flutter types.
enum AppThemeMode { system, light, dark }

/// UI language preference.
enum AppLanguage { system, english, chinese }

/// How the home list is ordered.
enum AccountSortOrder {
  /// The order the user arranged by dragging.
  custom,

  /// Case-insensitive title order.
  alphabetical,
}

/// How long the app may stay backgrounded before it locks.
enum AutoLockDelay {
  immediately(0),
  thirtySeconds(30),
  oneMinute(60),
  fiveMinutes(300),
  never(null);

  const AutoLockDelay(this.seconds);

  /// `null` means "never lock on background".
  final int? seconds;
}

/// Non-sensitive application settings persisted in the local database.
final class AppSettings extends Equatable {
  const AppSettings({
    this.lockEnabled = false,
    this.biometricOnly = false,
    this.autoLock = AutoLockDelay.oneMinute,
    this.screenProtection = true,
    this.clipboardAutoClear = true,
    this.themeMode = AppThemeMode.system,
    this.language = AppLanguage.system,
    this.sortOrder = AccountSortOrder.custom,
    this.securityPromptCompleted = false,
  });

  final bool lockEnabled;

  /// When true, only biometrics may unlock the app (no device credential).
  final bool biometricOnly;

  final AutoLockDelay autoLock;

  /// Android FLAG_SECURE.
  final bool screenProtection;

  /// Best-effort clipboard wipe after copying a code.
  final bool clipboardAutoClear;

  final AppThemeMode themeMode;
  final AppLanguage language;

  /// Persisted home-list ordering, applied on the next launch.
  final AccountSortOrder sortOrder;

  /// Whether the first-run security primer has been shown.
  final bool securityPromptCompleted;

  bool get locksOnBackground => lockEnabled && autoLock != AutoLockDelay.never;

  AppSettings copyWith({
    bool? lockEnabled,
    bool? biometricOnly,
    AutoLockDelay? autoLock,
    bool? screenProtection,
    bool? clipboardAutoClear,
    AppThemeMode? themeMode,
    AppLanguage? language,
    AccountSortOrder? sortOrder,
    bool? securityPromptCompleted,
  }) {
    return AppSettings(
      lockEnabled: lockEnabled ?? this.lockEnabled,
      biometricOnly: biometricOnly ?? this.biometricOnly,
      autoLock: autoLock ?? this.autoLock,
      screenProtection: screenProtection ?? this.screenProtection,
      clipboardAutoClear: clipboardAutoClear ?? this.clipboardAutoClear,
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      sortOrder: sortOrder ?? this.sortOrder,
      securityPromptCompleted:
          securityPromptCompleted ?? this.securityPromptCompleted,
    );
  }

  @override
  List<Object> get props => <Object>[
    lockEnabled,
    biometricOnly,
    autoLock,
    screenProtection,
    clipboardAutoClear,
    themeMode,
    language,
    sortOrder,
    securityPromptCompleted,
  ];
}
