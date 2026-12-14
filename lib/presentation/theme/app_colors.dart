import 'package:flutter/material.dart';

/// Brand-aware semantic colors that the Material [ColorScheme] does not carry.
///
/// Register an instance through [ThemeData.extensions] (see `AppTheme`) and
/// read it with [AppColors.of]. The light and dark variants are designed to
/// keep body and one-time-code text at or above a 4.5:1 contrast ratio against
/// their respective surfaces.
@immutable
final class AppColors extends ThemeExtension<AppColors> {
  /// Creates a semantic color set.
  const AppColors({
    required this.codeText,
    required this.success,
    required this.warning,
    required this.danger,
    required this.ringTrack,
    required this.ringProgress,
    required this.cardTint,
    required this.cardBorder,
    required this.monogramPalette,
  });

  /// Light-theme values: white scaffold, cool-gray cards, deep navy ink.
  static const AppColors light = AppColors(
    codeText: Color(0xFF0B2E29),
    success: Color(0xFF14764A),
    warning: Color(0xFF8A5300),
    danger: Color(0xFFB3261E),
    ringTrack: Color(0xFF7E948F),
    ringProgress: Color(0xFF0F766E),
    cardTint: Color(0xFFF7F8F9),
    cardBorder: Color(0xFF829198),
    monogramPalette: <Color>[
      Color(0xFF9EE8DD),
      Color(0xFFB6D6F5),
      Color(0xFFD8C9F7),
      Color(0xFFF6D6AE),
      Color(0xFFBFE3B4),
      Color(0xFFF5C2C7),
    ],
  );

  /// Dark-theme values: iOS-style graphite surfaces with brightened teal.
  static const AppColors dark = AppColors(
    codeText: Color(0xFFE6E6EB),
    success: Color(0xFF7CE0B3),
    warning: Color(0xFFFFC66D),
    danger: Color(0xFFFFB4AB),
    ringTrack: Color(0xFF636366),
    ringProgress: Color(0xFF3CB9AC),
    cardTint: Color(0xFF2C2C2E),
    cardBorder: Color(0xFF7A7A7E),
    monogramPalette: <Color>[
      Color(0xFF9EE8DD),
      Color(0xFFB6D6F5),
      Color(0xFFD8C9F7),
      Color(0xFFF6D6AE),
      Color(0xFFBFE3B4),
      Color(0xFFF5C2C7),
    ],
  );

  /// Ink used for one-time codes.
  final Color codeText;

  /// Positive confirmation (copy feedback, healthy state).
  final Color success;

  /// Expiry warning (for example a countdown in its final seconds).
  final Color warning;

  /// Destructive action ink that still passes text contrast.
  final Color danger;

  /// Unfilled portion of a countdown ring.
  final Color ringTrack;

  /// Filled portion of a countdown ring.
  final Color ringProgress;

  /// Card surface layered over the scaffold.
  final Color cardTint;

  /// Hairline separating cards and inputs from the scaffold.
  ///
  /// Chosen to keep at least a 3:1 contrast ratio against [cardTint] so the
  /// boundary survives glare and low-quality displays.
  final Color cardBorder;

  /// Six stable monogram backgrounds; pair with a dark ink such as the brand
  /// navy for legible initials in both brightness modes.
  final List<Color> monogramPalette;

  /// Returns the registered [AppColors] for [context].
  ///
  /// Falls back to [light] or [dark] based on the active [ThemeData.brightness]
  /// so widgets still render when a host theme forgets the extension.
  static AppColors of(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
  }

  @override
  AppColors copyWith({
    Color? codeText,
    Color? success,
    Color? warning,
    Color? danger,
    Color? ringTrack,
    Color? ringProgress,
    Color? cardTint,
    Color? cardBorder,
    List<Color>? monogramPalette,
  }) {
    return AppColors(
      codeText: codeText ?? this.codeText,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      ringTrack: ringTrack ?? this.ringTrack,
      ringProgress: ringProgress ?? this.ringProgress,
      cardTint: cardTint ?? this.cardTint,
      cardBorder: cardBorder ?? this.cardBorder,
      monogramPalette: monogramPalette ?? this.monogramPalette,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) {
      return this;
    }
    final int sharedLength =
        monogramPalette.length < other.monogramPalette.length
        ? monogramPalette.length
        : other.monogramPalette.length;
    return AppColors(
      codeText: Color.lerp(codeText, other.codeText, t) ?? codeText,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      ringTrack: Color.lerp(ringTrack, other.ringTrack, t) ?? ringTrack,
      ringProgress:
          Color.lerp(ringProgress, other.ringProgress, t) ?? ringProgress,
      cardTint: Color.lerp(cardTint, other.cardTint, t) ?? cardTint,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t) ?? cardBorder,
      monogramPalette: <Color>[
        for (int i = 0; i < sharedLength; i++)
          Color.lerp(monogramPalette[i], other.monogramPalette[i], t) ??
              monogramPalette[i],
      ],
    );
  }
}
