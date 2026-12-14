import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/base32.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/services/totp_engine.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/add_account/account_preview_screen.dart';
import 'package:tessera_authenticator/presentation/add_account/manual_entry_screen.dart';
import 'package:tessera_authenticator/presentation/add_account/widgets/scan_problem_panel.dart';
import 'package:tessera_authenticator/presentation/shared/otp_code_format.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/countdown_ring.dart';

import '../helpers/test_harness.dart';

final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

// The harness exposes the raw secret bytes as ASCII; manual entry expects the
// Base32 text that decodes to those bytes.
final String manualSecret = Base32.encode(
  utf8.encode(TestHarness.defaultSecretAscii),
);

String _expectedCode({OtpConfig config = const OtpConfig()}) {
  final SecretBytes secret = SecretBytes(
    utf8.encode(TestHarness.defaultSecretAscii),
  );
  try {
    return const TotpEngine().generateCode(
      secret: secret,
      config: config,
      utcTime: TestHarness.fixedNow,
    );
  } finally {
    secret.zeroize();
  }
}

Future<void> _pumpManual(
  WidgetTester tester,
  TestHarness harness, {
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  await harness.pump(
    tester,
    const ManualEntryScreen(),
    textScale: textScale,
    themeMode: themeMode,
  );
}

Future<void> _enter(
  WidgetTester tester,
  Key key,
  String value, {
  bool scroll = false,
}) async {
  if (scroll) {
    await tester.scrollUntilVisible(
      find.byKey(key),
      120,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await tester.ensureVisible(find.byKey(key));
  }
  await tester.pump();
  await tester.enterText(find.byKey(key), value);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pump();
  await tester.tap(find.byKey(key));
  await tester.pump();
}

Future<void> _continueToPreview(WidgetTester tester) async {
  await _tap(tester, const Key('add-continue-button'));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> _tapSave(WidgetTester tester) async {
  await _tap(tester, const Key('add-save-button'));
  for (var index = 0; index < 8; index++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  testWidgets('manual entry saves a valid account and shows a live code', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness);

    await _enter(tester, const Key('add-issuer-field'), 'Acme');
    await _enter(tester, const Key('add-account-field'), 'alice@example.com');
    await _enter(tester, const Key('add-secret-field'), manualSecret);

    await _continueToPreview(tester);

    expect(find.byType(AccountPreviewScreen), findsOneWidget);
    expectGroupedCode(tester, formatOtpCode(_expectedCode()));
    expect(find.byType(CountdownRing), findsOneWidget);

    await _tapSave(tester);

    expect(await harness.dependencies.accounts.count(), 1);
    final accounts = await harness.dependencies.accounts.getAll();
    expect(accounts.single.issuer, 'Acme');
    expect(accounts.single.accountName, 'alice@example.com');
    expect(accounts.single.config.digits, 6);
    expect(accounts.single.config.period, 30);
    expect(find.text(en.accountAdded), findsOneWidget);
    final TextField secretField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('add-secret-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(secretField.controller?.text, isEmpty);

    await _unmount(tester);
  });

  testWidgets('empty secret is rejected without navigating', (tester) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness);

    await _enter(tester, const Key('add-issuer-field'), 'Acme');
    await _tap(tester, const Key('add-continue-button'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(en.requiredField), findsOneWidget);
    expect(find.byType(AccountPreviewScreen), findsNothing);
    expect(harness.drafts.length, 0);
    expect(await harness.dependencies.accounts.count(), 0);

    await _unmount(tester);
  });

  testWidgets('invalid Base32 shows the localized error and keeps the form', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness);

    await _enter(tester, const Key('add-issuer-field'), 'Acme');
    await _enter(tester, const Key('add-secret-field'), 'not base32!');
    await _tap(tester, const Key('add-continue-button'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(en.errInvalidSecret), findsOneWidget);
    expect(find.byType(AccountPreviewScreen), findsNothing);
    expect(harness.drafts.length, 0);
    expect(await harness.dependencies.accounts.count(), 0);

    await _unmount(tester);
  });

  testWidgets('a mistyped secret survives validation so it can be fixed', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness);

    final String mistyped =
        '${manualSecret.substring(0, manualSecret.length - 1)}1';
    await _enter(tester, const Key('add-issuer-field'), 'Acme');
    await _enter(tester, const Key('add-secret-field'), mistyped);
    await _tap(tester, const Key('add-continue-button'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(en.errInvalidSecret), findsOneWidget);
    final TextField rejected = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('add-secret-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(rejected.controller?.text, mistyped);

    await _enter(tester, const Key('add-secret-field'), manualSecret);
    await _continueToPreview(tester);

    expect(find.byType(AccountPreviewScreen), findsOneWidget);
    expect(harness.drafts.length, 1);
    final TextField transferred = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('add-secret-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(transferred.controller?.text, isEmpty);

    await _tapSave(tester);
    expect(await harness.dependencies.accounts.count(), 1);

    await _unmount(tester);
  });

  testWidgets('advanced digits and period are persisted', (tester) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness);

    await _enter(tester, const Key('add-issuer-field'), 'Advanced');
    await _enter(tester, const Key('add-account-field'), 'alice@example.com');
    await _enter(tester, const Key('add-secret-field'), manualSecret);

    await _tap(tester, const Key('add-advanced-tile'));
    await tester.pump(const Duration(milliseconds: 350));

    await tester.ensureVisible(find.byKey(const Key('add-digits-segment')));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('add-digits-segment')),
        matching: find.text('8'),
      ),
    );
    await tester.pump();

    await _enter(tester, const Key('add-period-field'), '60');
    await _continueToPreview(tester);

    expect(find.byType(AccountPreviewScreen), findsOneWidget);
    await _tapSave(tester);

    final accounts = await harness.dependencies.accounts.getAll();
    expect(accounts.single.config.digits, 8);
    expect(accounts.single.config.period, 60);
    expect(await harness.dependencies.accounts.count(), 1);

    await _unmount(tester);
  });

  testWidgets('preview edit updates the saved metadata and config', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness);

    await _enter(tester, const Key('add-issuer-field'), 'Before');
    await _enter(tester, const Key('add-secret-field'), manualSecret);
    await _continueToPreview(tester);

    await _tap(tester, const Key('add-preview-edit-button'));
    await tester.pump(const Duration(milliseconds: 100));
    await _enter(tester, const Key('add-preview-issuer-field'), 'After');
    await _enter(
      tester,
      const Key('add-preview-account-field'),
      'edited@example.com',
    );
    await tester.ensureVisible(find.byKey(const Key('add-digits-segment')));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('add-digits-segment')),
        matching: find.text('8'),
      ),
    );
    await tester.pump();

    await _tapSave(tester);

    final accounts = await harness.dependencies.accounts.getAll();
    expect(accounts.single.issuer, 'After');
    expect(accounts.single.accountName, 'edited@example.com');
    expect(accounts.single.config.digits, 8);
    expect(await harness.dependencies.accounts.count(), 1);

    await _unmount(tester);
  });

  testWidgets('duplicate identity is reported and nothing is added', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await harness.seedAccount(issuer: 'Dupe', accountName: 'bob@example.com');

    await _pumpManual(tester, harness);
    await _enter(tester, const Key('add-issuer-field'), 'Dupe');
    await _enter(tester, const Key('add-account-field'), 'bob@example.com');
    await _enter(
      tester,
      const Key('add-secret-field'),
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567',
    );

    await _continueToPreview(tester);
    expect(find.byType(AccountPreviewScreen), findsOneWidget);

    await _tapSave(tester);

    expect(find.text(en.addDuplicateTitle), findsOneWidget);
    expect(find.text(en.addDuplicateBody), findsOneWidget);
    expect(await harness.dependencies.accounts.count(), 1);
    expect(harness.drafts.length, 1);

    await _unmount(tester);
  });

  testWidgets('cancelling the preview discards the pending draft', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness);

    await _enter(tester, const Key('add-issuer-field'), 'Abandon');
    await _enter(tester, const Key('add-secret-field'), manualSecret);

    await _continueToPreview(tester);
    expect(find.byType(AccountPreviewScreen), findsOneWidget);
    expect(harness.drafts.length, 1);

    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('add-preview-cancel')))
          .onPressed,
      isNotNull,
    );
    await _tap(tester, const Key('add-preview-cancel'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(harness.drafts.length, 0);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byType(AccountPreviewScreen), findsNothing);
    expect(harness.drafts.length, 0);
    expect(await harness.dependencies.accounts.count(), 0);

    await _unmount(tester);
  });

  testWidgets('secret field is obscured by default and 2x text does not '
      'overflow in dark theme', (tester) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pumpManual(tester, harness, textScale: 2, themeMode: ThemeMode.dark);

    await tester.scrollUntilVisible(
      find.byKey(const Key('add-secret-field')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    TextField secretField() => tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('add-secret-field')),
        matching: find.byType(TextField),
      ),
    );

    expect(secretField().obscureText, isTrue);
    expect(secretField().autocorrect, isFalse);
    expect(secretField().enableSuggestions, isFalse);
    expect(secretField().autofillHints, isNotNull);
    expect(secretField().autofillHints, isEmpty);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('add-secret-toggle')));
    await tester.pump();
    expect(secretField().obscureText, isFalse);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.byKey(const Key('add-advanced-tile')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('add-advanced-tile')));
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);

    await _unmount(tester);
  });

  testWidgets('camera permission panel offers a settings action', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.dispose);
    var opened = 0;

    await harness.pump(
      tester,
      ScanProblemPanel(permissionDenied: true, onOpenSettings: () => opened++),
    );

    expect(find.text(en.addCameraPermissionTitle), findsOneWidget);
    expect(find.text(en.addCameraPermissionBody), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-open-settings-button')));
    await tester.pump();
    expect(opened, 1);

    await _unmount(tester);
  });
}
