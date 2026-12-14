import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/base32.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/add_account/account_preview_screen.dart';
import 'package:tessera_authenticator/presentation/add_account/paste_link_screen.dart';

import '../helpers/test_harness.dart';

final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

final String manualSecret = Base32.encode(
  utf8.encode(TestHarness.defaultSecretAscii),
);

String _link({String label = 'Acme:alice%40example.com'}) =>
    'otpauth://totp/$label?secret=$manualSecret&issuer=Acme';

Future<void> _pump(WidgetTester tester, TestHarness harness) async {
  await harness.pump(tester, const PasteLinkScreen());
  await tester.pump();
}

Future<void> _submit(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('add-paste-link-continue')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 20));
}

TextField _linkField(WidgetTester tester, {bool skipOffstage = true}) {
  return tester.widget<TextField>(
    find.byKey(const Key('add-paste-link-field'), skipOffstage: skipOffstage),
  );
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  testWidgets('an empty field is rejected without preparing a draft', (
    tester,
  ) async {
    final TestHarness harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pump(tester, harness);

    await _submit(tester);

    expect(find.text(en.addPasteLinkEmpty), findsOneWidget);
    expect(find.byType(AccountPreviewScreen), findsNothing);
    expect(harness.drafts.length, 0);

    await _unmount(tester);
  });

  testWidgets('an invalid link keeps the text so it can be corrected', (
    tester,
  ) async {
    final TestHarness harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pump(tester, harness);

    await tester.enterText(
      find.byKey(const Key('add-paste-link-field')),
      'https://example.com/not-an-otpauth-link',
    );
    await _submit(tester);

    expect(find.text(en.errInvalidQr), findsOneWidget);
    expect(find.byType(AccountPreviewScreen), findsNothing);
    expect(harness.drafts.length, 0);
    expect(
      _linkField(tester).controller?.text,
      'https://example.com/not-an-otpauth-link',
    );

    await _unmount(tester);
  });

  testWidgets('a valid link opens the preview and clears the pasted text', (
    tester,
  ) async {
    final TestHarness harness = await TestHarness.create();
    addTearDown(harness.dispose);
    await _pump(tester, harness);

    await tester.enterText(
      find.byKey(const Key('add-paste-link-field')),
      _link(),
    );
    await _submit(tester);

    expect(find.byType(AccountPreviewScreen), findsOneWidget);
    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('alice@example.com'), findsOneWidget);
    expect(harness.drafts.length, 1);
    // The data layer owns the secret now, so the screen must not keep it.
    expect(_linkField(tester, skipOffstage: false).controller?.text, isEmpty);

    await _unmount(tester);
  });
}
