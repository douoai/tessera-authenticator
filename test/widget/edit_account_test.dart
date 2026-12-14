import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/base32.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/core/time/time_sample.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/services/totp_engine.dart';
import 'package:tessera_authenticator/presentation/account/edit_account_screen.dart';
import 'package:tessera_authenticator/presentation/shared/otp_code_format.dart';

import '../helpers/test_harness.dart';

Future<TestHarness> _createHarness(WidgetTester tester) async {
  final TestHarness harness = await TestHarness.create();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await harness.dispose();
  });
  return harness;
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 4}) async {
  for (var index = 0; index < frames; index++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pumpUntilText(WidgetTester tester, String text) async {
  for (var attempt = 0; attempt < 80; attempt++) {
    if (find.text(text).evaluate().isNotEmpty) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<AccountSummary?> _waitForAccount(
  WidgetTester tester,
  TestHarness harness,
  String id,
  bool Function(AccountSummary account) predicate,
) async {
  AccountSummary? current;
  for (var attempt = 0; attempt < 80; attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    current = await harness.repository.findById(id);
    if (current != null && predicate(current)) {
      return current;
    }
  }
  return current;
}

void main() {
  testWidgets('saves metadata changes and reloads the code', (tester) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount();
    await harness.pump(tester, EditAccountScreen(accountId: account.id));
    await _pumpFrames(tester);

    expect(find.byKey(const Key('edit-issuer')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('edit-issuer')), 'New Issuer');
    await tester.enterText(
      find.byKey(const Key('edit-account-name')),
      'new@example.com',
    );
    await tester.tap(find.text('8'));
    await _pumpFrames(tester);
    await tester.enterText(find.byKey(const Key('edit-period')), '60');
    await _pumpFrames(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('edit-t0')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byKey(const Key('edit-t0')), '120');
    await _pumpFrames(tester);

    await tester.tap(find.text('Save'));
    final AccountSummary? updated = await _waitForAccount(
      tester,
      harness,
      account.id,
      (AccountSummary value) =>
          value.issuer == 'New Issuer' &&
          value.accountName == 'new@example.com' &&
          value.config.digits == 8 &&
          value.config.period == 60 &&
          value.config.t0Seconds == 120,
    );

    expect(updated, isNotNull);
    expect(updated!.issuer, 'New Issuer');
    expect(updated.accountName, 'new@example.com');
    expect(updated.config.algorithm, OtpAlgorithm.sha1);
    expect(updated.config.digits, 8);
    expect(updated.config.period, 60);
    expect(updated.config.t0Seconds, 120);

    await _pumpUntilText(tester, 'Account updated');
    expect(find.text('Account updated'), findsOneWidget);

    final TimeSample sample = harness.timeSource.current;
    final String expected = const TotpEngine().generateCode(
      secret: SecretBytes(utf8.encode(TestHarness.defaultSecretAscii)),
      config: updated.config,
      utcTime: sample.utcNow,
    );
    final Map<String, String> codes = await harness.repository.generateCodes(
      accounts: <AccountSummary>[updated],
      sample: sample,
    );
    expect(codes[updated.id], expected);
    expect(expected.length, 8);
  });

  testWidgets('replaces the secret and the new code wins', (tester) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount();
    const String newSecretAscii = 'abcdefghijklmnopqrst';
    final String newSecretBase32 = Base32.encode(utf8.encode(newSecretAscii));

    await harness.pump(tester, EditAccountScreen(accountId: account.id));
    await _pumpFrames(tester);

    await tester.enterText(
      find.byKey(const Key('edit-secret')),
      newSecretBase32,
    );
    await _pumpFrames(tester);

    await tester.tap(find.text('Save'));
    await _pumpUntilText(tester, "Replace this account's secret?");
    expect(find.text("Replace this account's secret?"), findsOneWidget);
    expect(
      find.text(
        'This immediately replaces the setup key for Example · '
        'alice@example.com.',
      ),
      findsOneWidget,
    );

    final DateTime previewTime = harness.timeSource.current.utcNow;
    const TotpEngine previewEngine = TotpEngine();
    final String previewCode = previewEngine.generateCode(
      secret: SecretBytes(utf8.encode(newSecretAscii)),
      config: account.config,
      utcTime: previewTime,
    );
    expect(find.text(formatOtpCode(previewCode)), findsOneWidget);

    await tester.tap(find.byKey(const Key('edit-replace-confirm')));
    await _pumpUntilText(tester, 'Account updated');
    expect(find.text('Account updated'), findsOneWidget);

    final AccountSummary updated = (await harness.repository.findById(
      account.id,
    ))!;
    expect(updated.issuer, account.issuer);
    expect(updated.accountName, account.accountName);
    expect(updated.config, account.config);

    final TimeSample sample = harness.timeSource.current;
    const TotpEngine engine = TotpEngine();
    final String oldCode = engine.generateCode(
      secret: SecretBytes(utf8.encode(TestHarness.defaultSecretAscii)),
      config: account.config,
      utcTime: sample.utcNow,
    );
    final String newCode = engine.generateCode(
      secret: SecretBytes(utf8.encode(newSecretAscii)),
      config: updated.config,
      utcTime: sample.utcNow,
    );
    expect(newCode, isNot(oldCode));

    final Map<String, String> codes = await harness.repository.generateCodes(
      accounts: <AccountSummary>[updated],
      sample: sample,
    );
    expect(codes[updated.id], newCode);

    final TextField secretField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('edit-secret')),
        matching: find.byType(TextField),
      ),
    );
    expect(secretField.controller?.text, isEmpty);
  });

  testWidgets('cancelling a replacement keeps the old secret working', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount();
    const String newSecretAscii = 'abcdefghijklmnopqrst';
    final String newSecretBase32 = Base32.encode(utf8.encode(newSecretAscii));

    await harness.pump(tester, EditAccountScreen(accountId: account.id));
    await _pumpFrames(tester);

    await tester.enterText(
      find.byKey(const Key('edit-secret')),
      newSecretBase32,
    );
    await _pumpFrames(tester);
    await tester.tap(find.text('Save'));
    await _pumpUntilText(tester, "Replace this account's secret?");
    expect(harness.drafts.length, 1);

    await tester.tap(find.byKey(const Key('edit-replace-cancel')));
    await _pumpFrames(tester, frames: 6);

    expect(find.byKey(const Key('edit-secret')), findsOneWidget);
    expect(find.text('Account updated'), findsNothing);
    expect(harness.drafts.length, 0);

    final TimeSample sample = harness.timeSource.current;
    final String oldCode = const TotpEngine().generateCode(
      secret: SecretBytes(utf8.encode(TestHarness.defaultSecretAscii)),
      config: account.config,
      utcTime: sample.utcNow,
    );
    final Map<String, String> codes = await harness.repository.generateCodes(
      accounts: <AccountSummary>[account],
      sample: sample,
    );
    expect(codes[account.id], oldCode);

    final TextField secretField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('edit-secret')),
        matching: find.byType(TextField),
      ),
    );
    expect(secretField.controller?.text, newSecretBase32);
  });

  testWidgets('rejects a duplicate identity and keeps the stored data', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    await harness.seedAccount(
      issuer: 'Example',
      accountName: 'alice@example.com',
    );
    final AccountSummary second = await harness.seedAccount(
      issuer: 'Other',
      accountName: 'bob@example.com',
      secretAscii: 'abcdefghijklmnopqrst',
    );
    await harness.pump(tester, EditAccountScreen(accountId: second.id));
    await _pumpFrames(tester);

    await tester.enterText(find.byKey(const Key('edit-issuer')), 'Example');
    await tester.enterText(
      find.byKey(const Key('edit-account-name')),
      'alice@example.com',
    );
    await tester.tap(find.text('Save'));
    await _pumpUntilText(
      tester,
      'An account with this issuer and name already exists',
    );

    expect(
      find.text('An account with this issuer and name already exists'),
      findsOneWidget,
    );
    final AccountSummary unchanged = (await harness.repository.findById(
      second.id,
    ))!;
    expect(unchanged.issuer, 'Other');
    expect(unchanged.accountName, 'bob@example.com');
    expect(await harness.repository.count(), 2);
    expect(find.byKey(const Key('edit-issuer')), findsOneWidget);
    expect(find.byKey(const Key('edit-account-name')), findsOneWidget);
  });

  testWidgets('renders at text scale 2.0 in dark theme without overflow', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount(
      issuer: 'A very long issuer name for layout',
      accountName: 'person@example.com',
    );
    await harness.pump(
      tester,
      EditAccountScreen(accountId: account.id),
      textScale: 2,
      themeMode: ThemeMode.dark,
    );
    await _pumpFrames(tester);

    expect(find.byKey(const Key('edit-issuer')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await _pumpFrames(tester);
    await tester.enterText(
      find.byKey(const Key('edit-secret')),
      'JBSWY3DPEHPK3PXP',
    );
    await _pumpFrames(tester, frames: 6);

    expect(find.byKey(const Key('edit-secret')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
