import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/presentation/account/account_details_screen.dart';
import 'package:tessera_authenticator/presentation/shared/otp_code_format.dart';
import 'package:tessera_authenticator/presentation/shared/otp_config_format.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/countdown_ring.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/monogram.dart';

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

Future<void> _pumpUntil(
  WidgetTester tester,
  Future<bool> Function() condition,
) async {
  for (var attempt = 0; attempt < 80; attempt++) {
    if (await condition()) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('shows account, code, configuration and dates', (tester) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount();
    await harness.pump(tester, AccountDetailsScreen(accountId: account.id));
    await _pumpFrames(tester);

    final String? code = harness.accountsCubit.state.codeFor(account);
    expect(code, isNotNull);
    expectGroupedCode(tester, formatOtpCode(code!));

    expect(find.byType(Monogram), findsOneWidget);
    expect(find.byType(CountdownRing), findsOneWidget);
    expect(find.text('Example'), findsNWidgets(2));
    expect(find.text('alice@example.com'), findsNWidgets(2));

    expect(find.text('Issuer'), findsOneWidget);
    expect(find.text('Account name'), findsOneWidget);
    expect(find.text('Algorithm'), findsOneWidget);
    expect(find.text('Digits'), findsOneWidget);
    expect(find.text('Period'), findsOneWidget);
    // T0 is the standard value here, so it is not worth a row.
    expect(find.text('T0'), findsNothing);
    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Updated'), findsOneWidget);

    expect(find.text('SHA1'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('30s'), findsOneWidget);
    expect(find.text('0'), findsNothing);

    final DateFormat dateFormat = DateFormat.yMMMd('en').add_Hm();
    final String dateText = dateFormat.format(account.createdAt.toLocal());
    expect(find.text(dateText), findsNWidgets(2));

    final CountdownRing ring = tester.widget<CountdownRing>(
      find.byType(CountdownRing),
    );
    expect(ring.seconds, harness.accountsCubit.state.secondsRemaining(account));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a non-default T0 is shown as a readable instant', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount(
      config: const OtpConfig(t0Seconds: 60),
    );
    await harness.pump(tester, AccountDetailsScreen(accountId: account.id));
    await _pumpFrames(tester);

    expect(find.text('T0'), findsOneWidget);
    expect(find.text(formatT0(60, 'en')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping the code copies it and confirms', (tester) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount();
    await harness.pump(tester, AccountDetailsScreen(accountId: account.id));
    await _pumpFrames(tester);

    final String code = harness.accountsCubit.state.codeFor(account)!;
    await tester.tap(find.text(formatOtpCode(code).split(' ').first));
    await _pumpUntil(
      tester,
      () async => find
          .text('Code copied · clipboard clears in 30s')
          .evaluate()
          .isNotEmpty,
    );

    expect(harness.clipboard.copied, <String>[code]);
    expect(find.text('Code copied · clipboard clears in 30s'), findsOneWidget);
  });

  testWidgets('a clipboard failure is reported and never confirms', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount();
    harness.clipboard.throwOnCopy = PlatformException(code: 'write_failed');
    await harness.pump(tester, AccountDetailsScreen(accountId: account.id));
    await _pumpFrames(tester);

    final String code = harness.accountsCubit.state.codeFor(account)!;
    await tester.tap(find.text(formatOtpCode(code).split(' ').first));
    await _pumpUntil(
      tester,
      () async => find.text('Something went wrong').evaluate().isNotEmpty,
    );

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.textContaining('Code copied'), findsNothing);
  });

  testWidgets('shows a missing-account message and back action', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    await harness.seedAccount();
    await harness.pump(
      tester,
      const AccountDetailsScreen(accountId: 'missing-account'),
    );
    await _pumpFrames(tester);

    expect(find.text('This account no longer exists'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Back'), findsOneWidget);
  });

  testWidgets('delete confirmation removes the account and pops back', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount();
    await harness.pump(
      tester,
      const Scaffold(body: Center(child: Text('host'))),
    );

    unawaited(
      harness.navigatorKey.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return AccountDetailsScreen(accountId: account.id);
          },
        ),
      ),
    );
    await _pumpFrames(tester, frames: 8);
    expect(find.byType(AccountDetailsScreen), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byIcon(Icons.delete_outline_rounded),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await _pumpFrames(tester, frames: 8);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Delete this account?'), findsOneWidget);
    expect(find.text('Example · alice@example.com'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete permanently'),
      ),
    );
    await _pumpUntil(tester, () async => await harness.repository.count() == 0);
    await _pumpFrames(tester, frames: 10);

    expect(await harness.repository.count(), 0);
    expect(find.byType(AccountDetailsScreen), findsNothing);
    expect(find.text('host'), findsOneWidget);
  });

  testWidgets('renders at text scale 2.0 in dark theme without overflow', (
    tester,
  ) async {
    final TestHarness harness = await _createHarness(tester);
    final AccountSummary account = await harness.seedAccount(
      issuer: 'A very long issuer name for layout',
      accountName: 'person.with.a.long.name@example.com',
    );
    await harness.pump(
      tester,
      AccountDetailsScreen(accountId: account.id),
      textScale: 2,
      themeMode: ThemeMode.dark,
    );
    await _pumpFrames(tester);

    expect(find.byType(AccountDetailsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Copy code'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Copy code'), findsOneWidget);
  });
}
