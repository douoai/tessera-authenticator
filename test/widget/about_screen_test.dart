import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations_en.dart';
import 'package:tessera_authenticator/presentation/settings/about_screen.dart';

import '../helpers/test_harness.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

Future<void> _pumpAbout(
  WidgetTester tester,
  TestHarness harness, {
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  await harness.pump(
    tester,
    const AboutScreen(),
    textScale: textScale,
    themeMode: themeMode,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

void main() {
  late TestHarness harness;

  setUp(() async {
    harness = await TestHarness.create();
  });

  tearDown(() async {
    await harness.dispose();
  });

  group('AboutScreen', () {
    testWidgets('shows version, privacy, and license information', (
      WidgetTester tester,
    ) async {
      await _pumpAbout(tester, harness);

      expect(find.text(_l10n.aboutTitle), findsOneWidget);
      expect(find.text('${_l10n.labelVersion} 1.0.0-test'), findsOneWidget);
      expect(find.text(_l10n.aboutBody), findsOneWidget);
      expect(find.text(_l10n.aboutPrivacy), findsOneWidget);
      expect(find.text(_l10n.aboutPrivacyBody), findsOneWidget);
      expect(find.text(_l10n.aboutRfc), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('about_licenses_tile')),
        findsOneWidget,
      );
      expect(find.text(_l10n.aboutLicenses), findsOneWidget);
    });

    testWidgets('licenses tile opens the standard license page', (
      WidgetTester tester,
    ) async {
      await _pumpAbout(tester, harness);

      final Finder tile = find.byKey(
        const ValueKey<String>('about_licenses_tile'),
      );
      await tester.ensureVisible(tile);
      await tester.pump();
      await tester.tap(tile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.byType(LicensePage), findsOneWidget);
    });

    testWidgets('renders at 2.0 text scale in dark theme without overflow', (
      WidgetTester tester,
    ) async {
      await _pumpAbout(
        tester,
        harness,
        textScale: 2,
        themeMode: ThemeMode.dark,
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.text(_l10n.aboutPrivacyBody), findsOneWidget);
    });
  });
}
