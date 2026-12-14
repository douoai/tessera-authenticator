import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radii.dart';

/// Central Material 3 theme factory for Tessera.
///
/// Both variants share the same component shapes and typography so that widgets
/// can be moved between light and dark without layout changes.
abstract final class AppTheme {
  /// Fixed monospace family used for one-time codes.
  static const String codeFontFamily = 'monospace';

  /// Ordered fallbacks for hosts that do not expose a generic monospace family.
  static const List<String> codeFontFamilyFallback = <String>[
    'SF Mono',
    'Menlo',
    'Roboto Mono',
    'Droid Sans Mono',
    'DejaVu Sans Mono',
    'Courier New',
    'monospace',
  ];

  /// Font size of rendered one-time codes, before text scaling.
  static const double codeFontSize = 22;

  /// Extra spacing between code digits, before text scaling.
  static const double codeLetterSpacing = 2;

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0F766E),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFB2F0E6),
    onPrimaryContainer: Color(0xFF00201C),
    secondary: Color(0xFF5B4BD6),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE4E0FF),
    onSecondaryContainer: Color(0xFF1A1449),
    tertiary: Color(0xFF3A6073),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFCBE7F7),
    onTertiaryContainer: Color(0xFF001E2C),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF0F1E26),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7F8F9),
    surfaceContainer: Color(0xFFF1F3F4),
    surfaceContainerHigh: Color(0xFFE9ECEE),
    surfaceContainerHighest: Color(0xFFE1E6E8),
    onSurfaceVariant: Color(0xFF47565D),
    outline: Color(0xFF6E7C82),
    outlineVariant: Color(0xFFC6CFD2),
    inverseSurface: Color(0xFF26343C),
    onInverseSurface: Color(0xFFF0F5F7),
    inversePrimary: Color(0xFF6FE0D0),
    surfaceTint: Color(0xFF0F766E),
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF3CB9AC),
    onPrimary: Color(0xFF04221E),
    primaryContainer: Color(0xFF0C4A42),
    onPrimaryContainer: Color(0xFFA9F2E7),
    secondary: Color(0xFFC0B6FF),
    onSecondary: Color(0xFF20165E),
    secondaryContainer: Color(0xFF3A2F8F),
    onSecondaryContainer: Color(0xFFE7E0FF),
    tertiary: Color(0xFF8ECFE8),
    onTertiary: Color(0xFF003546),
    tertiaryContainer: Color(0xFF1F485C),
    onTertiaryContainer: Color(0xFFC9EAF7),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF1C1C1E),
    onSurface: Color(0xFFE6E6EB),
    surfaceContainerLowest: Color(0xFF141416),
    surfaceContainerLow: Color(0xFF2C2C2E),
    surfaceContainer: Color(0xFF2C2C2E),
    surfaceContainerHigh: Color(0xFF3A3A3C),
    surfaceContainerHighest: Color(0xFF48484A),
    onSurfaceVariant: Color(0xFFAEAEB2),
    outline: Color(0xFF8E8E93),
    outlineVariant: Color(0xFF48484A),
    inverseSurface: Color(0xFFE6E6EB),
    onInverseSurface: Color(0xFF1C1C1E),
    inversePrimary: Color(0xFF0F766E),
    surfaceTint: Color(0xFF3CB9AC),
  );

  /// White theme with deep navy ink, neutral gray containers and teal accents.
  static ThemeData light() =>
      _build(scheme: _lightScheme, colors: AppColors.light);

  /// Neutral graphite theme in the spirit of iOS dark mode, with brightened
  /// teal and violet accents.
  static ThemeData dark() =>
      _build(scheme: _darkScheme, colors: AppColors.dark);

  /// Monospace, tabular-figure code style used by every OTP display.
  ///
  /// Equal digit widths keep codes from shifting horizontally between
  /// refreshes, and the letter spacing separates adjacent digits without
  /// word grouping.
  static TextStyle codeStyle(BuildContext context) {
    final AppColors colors = AppColors.of(context);
    final TextStyle base =
        Theme.of(context).textTheme.titleLarge ?? const TextStyle();
    return base.copyWith(
      color: colors.codeText,
      fontFamily: codeFontFamily,
      fontFamilyFallback: codeFontFamilyFallback,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      fontSize: codeFontSize,
      fontWeight: FontWeight.w600,
      letterSpacing: codeLetterSpacing,
      height: 1.15,
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required AppColors colors,
  }) {
    const BorderRadius inputRadius = AppRadii.smallRadius;
    final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
      borderRadius: AppRadii.largeRadius,
      // A visible hairline keeps the card edge readable against white.
      side: BorderSide(color: colors.cardBorder),
    );
    final Color cardShadow = scheme.brightness == Brightness.light
        ? const Color(0x1F0A1A2A)
        : const Color(0x66000000);
    final TextTheme baseText =
        (scheme.brightness == Brightness.light
                ? Typography.material2021().black
                : Typography.material2021().white)
            .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
    final TextTheme textTheme = baseText.copyWith(
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: baseText.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      cardColor: scheme.surfaceContainerLow,
      dividerColor: scheme.outlineVariant,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[colors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 2,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.cardTint,
        surfaceTintColor: Colors.transparent,
        shadowColor: cardShadow,
        elevation: 1,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: cardShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((
          Set<WidgetState> states,
        ) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((
          Set<WidgetState> states,
        ) {
          final bool selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          // A busy button disables itself; keep the brand tint so the action
          // does not look unavailable while its spinner runs.
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.45),
          disabledForegroundColor: scheme.onPrimary.withValues(alpha: 0.85),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.mediumRadius,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          foregroundColor: scheme.primary,
          disabledForegroundColor: scheme.primary.withValues(alpha: 0.5),
          side: BorderSide(color: scheme.outline),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.mediumRadius,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          foregroundColor: scheme.primary,
          disabledForegroundColor: scheme.primary.withValues(alpha: 0.5),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.smallRadius,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
          textStyle: const WidgetStatePropertyAll<TextStyle>(
            TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((
            Set<WidgetState> states,
          ) {
            return states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant;
          }),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((
            Set<WidgetState> states,
          ) {
            return states.contains(WidgetState.selected)
                ? scheme.primaryContainer
                : Colors.transparent;
          }),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: colors.cardBorder),
          ),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: AppRadii.smallRadius),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        side: BorderSide(color: colors.cardBorder),
        labelStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.smallRadius),
      ),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll<Size>(Size(48, 48)),
          tapTargetSize: MaterialTapTargetSize.padded,
          iconSize: WidgetStatePropertyAll<double>(22),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colors.cardBorder),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.35),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(
          color: scheme.onInverseSurface,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: scheme.inversePrimary,
        elevation: 2,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        minVerticalPadding: 8,
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 13,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.cardTint,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.largeRadius),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.cardTint,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
