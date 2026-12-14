import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/app_logo.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/empty_state_illustration.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/monogram.dart';
import 'package:tessera_authenticator/presentation/theme/app_colors.dart';
import 'package:tessera_authenticator/presentation/theme/app_theme.dart';

double _contrastRatio(Color a, Color b) {
  final double lumA = a.computeLuminance();
  final double lumB = b.computeLuminance();
  final double lighter = math.max(lumA, lumB);
  final double darker = math.min(lumA, lumB);
  return (lighter + 0.05) / (darker + 0.05);
}

Future<BuildContext> _captureContext(
  WidgetTester tester,
  ThemeData theme,
) async {
  late BuildContext captured;
  await tester.pumpWidget(
    Theme(
      data: theme,
      child: Builder(
        builder: (BuildContext context) {
          captured = context;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  group('AppTheme', () {
    test('light and dark themes expose Material 3 schemes and components', () {
      final ThemeData light = AppTheme.light();
      final ThemeData dark = AppTheme.dark();

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(light.colorScheme.brightness, Brightness.light);
      expect(dark.colorScheme.brightness, Brightness.dark);
      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.visualDensity, VisualDensity.standard);
      expect(dark.visualDensity, VisualDensity.standard);

      expect(light.cardTheme, isA<CardThemeData>());
      expect(dark.cardTheme, isA<CardThemeData>());
      expect(light.appBarTheme.backgroundColor, isNotNull);
      expect(light.navigationBarTheme.indicatorColor, isNotNull);
      expect(light.filledButtonTheme.style, isNotNull);
      expect(light.inputDecorationTheme.filled, isTrue);
      expect(light.snackBarTheme.behavior, SnackBarBehavior.floating);
      expect(light.listTileTheme.shape, isNotNull);
      expect(light.popupMenuTheme.shape, isNotNull);

      expect(light.extension<AppColors>(), same(AppColors.light));
      expect(dark.extension<AppColors>(), same(AppColors.dark));
      expect(AppColors.light.monogramPalette, hasLength(6));
      expect(AppColors.dark.monogramPalette, hasLength(6));
    });

    test('AppColors lerp blends every monogram entry', () {
      final AppColors blended = AppColors.light.lerp(AppColors.dark, 0.5);

      expect(blended.monogramPalette, hasLength(6));
      expect(blended.codeText, isNot(equals(AppColors.light.codeText)));
      expect(
        AppColors.light.copyWith(codeText: const Color(0xFF000000)).codeText,
        const Color(0xFF000000),
      );
    });

    testWidgets('resolves the light extension and code style', (tester) async {
      final BuildContext context = await _captureContext(
        tester,
        AppTheme.light(),
      );
      final ThemeData theme = Theme.of(context);

      expect(AppColors.of(context), same(AppColors.light));

      final TextStyle style = AppTheme.codeStyle(context);
      expect(style.fontFamily, AppTheme.codeFontFamily);
      expect(style.fontFamilyFallback, contains('monospace'));
      expect(style.letterSpacing, greaterThan(0));
      expect(style.color, AppColors.light.codeText);

      final List<FontFeature> features =
          style.fontFeatures ?? const <FontFeature>[];
      expect(
        features.any(
          (FontFeature feature) =>
              feature.feature == 'tnum' && feature.value == 1,
        ),
        isTrue,
      );

      expect(
        _contrastRatio(AppColors.light.codeText, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(theme.colorScheme.onSurface, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('resolves the dark extension with code contrast', (
      tester,
    ) async {
      final BuildContext context = await _captureContext(
        tester,
        AppTheme.dark(),
      );
      final ThemeData theme = Theme.of(context);

      expect(AppColors.of(context), same(AppColors.dark));
      final TextStyle style = AppTheme.codeStyle(context);
      expect(style.color, AppColors.dark.codeText);
      expect(
        _contrastRatio(AppColors.dark.codeText, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(theme.colorScheme.onSurface, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('falls back to brightness when the extension is absent', (
      tester,
    ) async {
      final BuildContext darkContext = await _captureContext(
        tester,
        ThemeData(brightness: Brightness.dark),
      );
      expect(AppColors.of(darkContext), same(AppColors.dark));

      final BuildContext lightContext = await _captureContext(
        tester,
        ThemeData(brightness: Brightness.light),
      );
      expect(AppColors.of(lightContext), same(AppColors.light));
    });
  });

  group('decorative artwork', () {
    testWidgets('logo, illustration and monogram paint at fixed sizes', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                AppLogo(),
                EmptyStateIllustration(),
                Monogram(
                  text: 'Tessera',
                  background: Color(0xFF9EE8DD),
                  foreground: Color(0xFF0A1A2A),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AppLogo)), const Size(56, 56));
      expect(
        tester.getSize(find.byType(EmptyStateIllustration)),
        const Size(180, 180),
      );
      expect(tester.getSize(find.byType(Monogram)), const Size(44, 44));
      expect(
        find.descendant(
          of: find.byType(AppLogo),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(EmptyStateIllustration),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );
      expect(find.text('T'), findsOneWidget);
    });

    testWidgets('monogram handles empty text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(
            body: Center(
              child: Monogram(
                text: '   ',
                background: Color(0xFF9EE8DD),
                foreground: Color(0xFF0A1A2A),
              ),
            ),
          ),
        ),
      );

      expect(find.text('?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
