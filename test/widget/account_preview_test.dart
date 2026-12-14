import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/base32.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/entities/pending_account.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/add_account/account_preview_screen.dart';
import 'package:tessera_authenticator/presentation/add_account/add_account_cubit.dart';
import 'package:tessera_authenticator/presentation/shared/otp_config_format.dart';

import '../helpers/test_harness.dart';

final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

final String manualSecret = Base32.encode(
  utf8.encode(TestHarness.defaultSecretAscii),
);

Future<PendingAccount> _prepare(
  TestHarness harness, {
  OtpConfig config = const OtpConfig(),
}) {
  return harness.dependencies.prepareAccount.fromManual(
    issuer: 'Acme',
    accountName: 'alice@example.com',
    secret: manualSecret,
    config: config,
  );
}

Future<AddAccountCubit> _open(
  WidgetTester tester,
  TestHarness harness,
  PendingAccount pending,
) async {
  final AddAccountCubit cubit = AddAccountCubit(
    prepareAccount: harness.dependencies.prepareAccount,
    accounts: harness.dependencies.accounts,
  );
  cubit.adopt(pending);
  // Push the preview onto a real stack so popping it has somewhere to go.
  await harness.pump(tester, const Scaffold(body: SizedBox.shrink()));
  await tester.pump();
  unawaited(
    harness.navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider<AddAccountCubit>.value(
          value: cubit,
          child: AccountPreviewScreen(pending: pending),
        ),
      ),
    ),
  );
  for (var index = 0; index < 10; index++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
  return cubit;
}

Future<void> _dispose(
  WidgetTester tester,
  TestHarness harness,
  AddAccountCubit cubit,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await cubit.disposeFlow();
  await harness.dispose();
}

void main() {
  testWidgets('editing the labels updates the identity card immediately', (
    tester,
  ) async {
    final TestHarness harness = await TestHarness.create();
    final PendingAccount pending = await _prepare(harness);
    final AddAccountCubit cubit = await _open(tester, harness, pending);

    expect(find.text('Acme'), findsOneWidget);
    expect(find.text(en.addPreviewDefaultConfig), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-preview-edit-button')));
    await tester.pump();
    expect(find.text(en.addPreviewDoneEditing), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('add-preview-issuer-field')),
      'NewCo',
    );
    await tester.pump();

    // The old label must disappear from the identity card while typing.
    expect(find.text('Acme'), findsNothing);
    expect(find.text('NewCo'), findsWidgets);
    expect(find.text(en.addPreviewDoneEditing), findsOneWidget);

    await _dispose(tester, harness, cubit);
  });

  testWidgets('leaving with unsaved edits asks before discarding', (
    tester,
  ) async {
    final TestHarness harness = await TestHarness.create();
    final PendingAccount pending = await _prepare(harness);
    final AddAccountCubit cubit = await _open(tester, harness, pending);

    await tester.tap(find.byKey(const Key('add-preview-edit-button')));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const Key('add-preview-account-field')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const Key('add-preview-account-field')),
      'bob@example.com',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('add-preview-cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(en.addPreviewDiscardTitle), findsOneWidget);
    await tester.tap(find.text(en.actionKeepEditing));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AccountPreviewScreen), findsOneWidget);
    expect(harness.drafts.length, 1);

    await tester.tap(find.byKey(const Key('add-preview-cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(en.actionDiscard));
    for (var index = 0; index < 12; index++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pump(const Duration(seconds: 1));

    expect(harness.drafts.length, 0);
    expect(find.byType(AccountPreviewScreen), findsNothing);

    await _dispose(tester, harness, cubit);
  });

  testWidgets('only non-default configuration is called out', (tester) async {
    final TestHarness harness = await TestHarness.create();
    final PendingAccount pending = await _prepare(
      harness,
      config: const OtpConfig(digits: 8, t0Seconds: 60),
    );
    final AddAccountCubit cubit = await _open(tester, harness, pending);

    expect(find.text(en.addPreviewDefaultConfig), findsNothing);
    expect(find.text('Digits: 8'), findsOneWidget);
    expect(find.text('T0: ${formatT0(60, 'en')}'), findsOneWidget);

    await _dispose(tester, harness, cubit);
  });

  testWidgets('the primary actions stay pinned to the bottom bar', (
    tester,
  ) async {
    final TestHarness harness = await TestHarness.create();
    final PendingAccount pending = await _prepare(harness);
    final AddAccountCubit cubit = await _open(tester, harness, pending);

    final Scaffold scaffold = tester.widget<Scaffold>(
      find.descendant(
        of: find.byType(AccountPreviewScreen),
        matching: find.byType(Scaffold),
      ),
    );
    final Widget? bottomBar = scaffold.bottomNavigationBar;
    expect(bottomBar, isNotNull);
    expect(
      find.descendant(
        of: find.byWidget(bottomBar!),
        matching: find.byKey(const Key('add-save-button')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byWidget(bottomBar),
        matching: find.byKey(const Key('add-preview-edit-button')),
      ),
      findsOneWidget,
    );

    await _dispose(tester, harness, cubit);
  });
}
