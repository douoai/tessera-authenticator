import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/crypto/secret_bytes.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/app_settings.dart';
import 'package:tessera_authenticator/domain/services/totp_engine.dart';
import 'package:tessera_authenticator/presentation/backup/restore_screen.dart';
import 'package:tessera_authenticator/presentation/home/home_screen.dart';
import 'package:tessera_authenticator/presentation/settings/settings_screen.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/account_card.dart';

import '../helpers/test_harness.dart';

void main() {
  late TestHarness harness;

  setUp(() async {
    harness = await TestHarness.create();
  });

  tearDown(() async {
    await harness.dispose();
  });

  /// Advances the fake clock in small steps so asynchronous repository work
  /// completes without `pumpAndSettle` (the cubit keeps a periodic ticker).
  Future<void> flush(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> pumpHome(
    WidgetTester tester, {
    Widget? screen,
    double textScale = 1,
    ThemeMode themeMode = ThemeMode.light,
    Size size = const Size(400, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await harness.pump(
      tester,
      screen ?? const HomeScreen(),
      textScale: textScale,
      themeMode: themeMode,
    );
    await flush(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await harness.accountsCubit.stop();
  }

  String expectedCode(AccountSummary account) {
    final SecretBytes secret = SecretBytes(
      utf8.encode(TestHarness.defaultSecretAscii),
    );
    try {
      return const TotpEngine().generateCode(
        secret: secret,
        config: account.config,
        utcTime: TestHarness.fixedNow,
      );
    } finally {
      secret.zeroize();
    }
  }

  testWidgets('shows the empty state with all three entry points', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(find.text('No accounts yet'), findsOneWidget);
    expect(
      find.text(
        'Add your first authenticator account by scanning a QR code or '
        'entering a setup key.',
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Scan QR code'), findsOneWidget);
    expect(
      find.widgetWithText(OutlinedButton, 'Enter setup key'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(TextButton, 'Restore from backup'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('the empty state can open the restore flow', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.text('Restore from backup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(RestoreScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('renders a seeded account with its code and countdown', (
    tester,
  ) async {
    final AccountSummary account = await harness.seedAccount();
    await pumpHome(tester);

    expect(find.text('Example'), findsOneWidget);
    expect(find.text('alice@example.com'), findsOneWidget);
    expectGroupedCode(tester, AccountCard.groupCode(expectedCode(account)));
    expect(find.text('15'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('copying shows the auto-clear confirmation', (tester) async {
    await harness.settingsCubit.setClipboardAutoClear(true);
    final AccountSummary account = await harness.seedAccount();
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('account-copy-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(harness.clipboard.copied, <String>[expectedCode(account)]);
    expect(find.text('Code copied · clipboard clears in 30s'), findsOneWidget);
    expect(find.text('Code copied'), findsNothing);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('copying without auto-clear shows the plain confirmation', (
    tester,
  ) async {
    await harness.settingsCubit.setClipboardAutoClear(false);
    final AccountSummary account = await harness.seedAccount();
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('account-copy-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(harness.clipboard.copied, <String>[expectedCode(account)]);
    expect(find.text('Code copied'), findsOneWidget);
    expect(find.text('Code copied · clipboard clears in 30s'), findsNothing);

    await unmount(tester);
  });

  testWidgets('search filters accounts and reports no matches', (tester) async {
    await harness.seedAccount();
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-search-toggle')));
    await tester.pump();

    final Finder field = find.byKey(const Key('home-search-field'));
    expect(field, findsOneWidget);

    await tester.enterText(field, 'zzz');
    await tester.pump();
    expect(find.text('No accounts match your search'), findsOneWidget);
    expect(find.text('Example'), findsNothing);

    // The no-results state offers a direct way back to the full list.
    await tester.tap(find.byKey(const Key('home-clear-search')));
    await tester.pump();
    expect(find.text('Example'), findsOneWidget);
    expect(find.text('No accounts match your search'), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('home-search-field')))
          .controller
          ?.text,
      isEmpty,
    );

    await tester.enterText(field, 'ali');
    await tester.pump();
    expect(find.text('Example'), findsOneWidget);
    expect(find.text('Results: 1'), findsOneWidget);

    // The field's own clear button resets both the text and the filter.
    await tester.tap(find.byKey(const Key('home-search-clear')));
    await tester.pump();
    expect(find.text('Results: 1'), findsNothing);
    expect(find.text('1 account'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('sort menu switches custom order to alphabetical', (
    tester,
  ) async {
    await harness.seedAccount(
      issuer: 'Zulu',
      accountName: 'zulu@example.com',
      secretAscii: 'zulu-secret-0123456789',
    );
    await harness.seedAccount(
      issuer: 'Alpha',
      accountName: 'alpha@example.com',
      secretAscii: 'alpha-secret-012345678',
    );
    await pumpHome(tester);

    double topOf(String text) => tester.getTopLeft(find.text(text)).dy;

    expect(topOf('Zulu'), lessThan(topOf('Alpha')));

    await tester.tap(find.byKey(const Key('home-overflow-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Alphabetical'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(topOf('Alpha'), lessThan(topOf('Zulu')));
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('the header sort control reorders and persists', (tester) async {
    await harness.seedAccount(issuer: 'Zulu', accountName: 'z@example.com');
    await harness.seedAccount(
      issuer: 'Alpha',
      accountName: 'a@example.com',
      secretAscii: 'abcdefghijklmnopqrst',
    );
    await pumpHome(tester);

    double topOf(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(topOf('Zulu'), lessThan(topOf('Alpha')));

    await tester.tap(find.byKey(const Key('home-sort-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Alphabetical'), warnIfMissed: false);
    await flush(tester);

    expect(topOf('Alpha'), lessThan(topOf('Zulu')));
    expect(harness.accountsCubit.state.sortMode, AccountSortOrder.alphabetical);
    expect(
      (await harness.settingsRepository.load()).sortOrder,
      AccountSortOrder.alphabetical,
    );

    await unmount(tester);
  });

  testWidgets('wide layouts use multiple columns', (tester) async {
    for (var index = 0; index < 3; index++) {
      await harness.seedAccount(
        issuer: 'Issuer $index',
        accountName: 'user$index@example.com',
        secretAscii: 'secret-$index-0123456789',
      );
    }
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpHome(tester, size: const Size(1024, 800));

    final double firstRowTop = tester.getTopLeft(find.text('Issuer 0')).dy;
    expect(tester.getTopLeft(find.text('Issuer 1')).dy, firstRowTop);
    expect(tester.getTopLeft(find.text('Issuer 2')).dy, firstRowTop);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('delete confirmation removes the account', (tester) async {
    await harness.seedAccount();
    await pumpHome(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(AccountCard),
        matching: find.byTooltip('More actions'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Delete account?'), findsOneWidget);
    expect(find.text('Example · alice@example.com'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete permanently'));
    await flush(tester);

    expect(find.text('Example'), findsNothing);
    expect(find.text('No accounts yet'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('choosing alphabetical sorting persists the preference', (
    tester,
  ) async {
    await harness.seedAccount(issuer: 'Zeta', accountName: 'z@example.com');
    await harness.seedAccount(
      issuer: 'Alpha',
      accountName: 'a@example.com',
      secretAscii: 'abcdefghijklmnopqrst',
    );
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-overflow-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Alphabetical'), warnIfMissed: false);
    await flush(tester);

    expect(harness.accountsCubit.state.sortMode, AccountSortOrder.alphabetical);
    final AppSettings saved = await harness.settingsRepository.load();
    expect(saved.sortOrder, AccountSortOrder.alphabetical);
  });

  testWidgets('lock now is only offered while the app lock is enabled', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-overflow-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Lock now'), findsNothing);
    await tester.tapAt(const Offset(8, 8));
    await tester.pump(const Duration(milliseconds: 300));

    await harness.settingsCubit.setLockEnabled(true);
    await tester.pump();

    await tester.tap(find.byKey(const Key('home-overflow-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Lock now'), findsOneWidget);
  });

  testWidgets('the app bar settings entry opens the settings screen', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-settings')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('renders at 2.0 text scale on a 360dp screen without overflow', (
    tester,
  ) async {
    await harness.seedAccount(
      issuer: 'A very long issuer name that must wrap or ellipsize',
      accountName: 'person@example.com',
    );
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpHome(tester, textScale: 2, size: const Size(360, 800));

    expect(tester.takeException(), isNull);
    expect(find.byType(AccountCard), findsOneWidget);
    expect(
      tester.getSize(find.byType(AccountCard)).width,
      lessThanOrEqualTo(360),
    );

    await unmount(tester);
  });

  testWidgets('renders the empty state in dark theme', (tester) async {
    await pumpHome(tester, themeMode: ThemeMode.dark);

    final ThemeData theme = Theme.of(tester.element(find.byType(HomeScreen)));
    expect(theme.brightness, Brightness.dark);
    expect(find.text('No accounts yet'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });
}
