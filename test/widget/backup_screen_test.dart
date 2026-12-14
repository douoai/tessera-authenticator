import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/backup/backup_screen.dart';

import '../helpers/test_harness.dart';

const String _password = 'correct horse battery';
const String _appVersion = '1.0.0-test';

final AppLocalizations _l10n = lookupAppLocalizations(const Locale('en'));

Future<TestHarness> _harness(WidgetTester tester) async {
  final TestHarness harness = await TestHarness.create();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await harness.dispose();
  });
  return harness;
}

Future<void> _seedTwo(TestHarness harness) async {
  await harness.seedAccount(
    issuer: 'Acme',
    accountName: 'alice@example.com',
    secretAscii: '12345678901234567890',
  );
  await harness.seedAccount(
    issuer: 'Beta',
    accountName: 'bob@example.com',
    secretAscii: '09876543210987654321',
  );
}

Future<void> _enterPasswords(
  WidgetTester tester, {
  required String password,
  required String confirmation,
}) async {
  await tester.enterText(
    find.byKey(const Key('backupPasswordField')),
    password,
  );
  await tester.enterText(
    find.byKey(const Key('backupConfirmField')),
    confirmation,
  );
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final Finder finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  testWidgets('rejects short and mismatched passwords without creating', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _seedTwo(harness);
    int calls = 0;
    await harness.pump(
      tester,
      BackupScreen(
        createBackup: ({required String password}) async {
          calls++;
          return <int>[1, 2, 3];
        },
      ),
    );

    await _enterPasswords(tester, password: 'short', confirmation: 'short');
    await tester.tap(find.byKey(const Key('backupCreateButton')));
    await tester.pump();

    expect(find.text(_l10n.passwordMinLength), findsOneWidget);
    expect(calls, 0);

    await _enterPasswords(
      tester,
      password: 'longenough1',
      confirmation: 'longenough2',
    );
    await tester.tap(find.byKey(const Key('backupCreateButton')));
    await tester.pump();

    expect(find.text(_l10n.passwordMismatch), findsOneWidget);
    expect(calls, 0);
    expect(find.byKey(const Key('backupPasswordField')), findsOneWidget);
  });

  testWidgets('blocks backup creation when there are no accounts', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    int calls = 0;
    await harness.pump(
      tester,
      BackupScreen(
        createBackup: ({required String password}) async {
          calls++;
          return <int>[1];
        },
      ),
    );

    await _enterPasswords(tester, password: _password, confirmation: _password);
    await tester.tap(find.byKey(const Key('backupCreateButton')));
    await tester.pump();

    expect(find.text(_l10n.backupNoAccounts), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('creates a real backup, clears passwords, and saves it', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _seedTwo(harness);

    final List<int>? realBytes = await tester.runAsync(
      () => harness.backup.createBackup(
        password: _password,
        appVersion: _appVersion,
      ),
    );
    expect(realBytes, isNotNull);
    expect(realBytes!, isNotEmpty);

    String? receivedPassword;
    String? savedName;
    List<int>? savedBytes;

    await harness.pump(
      tester,
      BackupScreen(
        clock: () => DateTime(2026, 3, 1, 12, 5),
        createBackup: ({required String password}) async {
          receivedPassword = password;
          return realBytes;
        },
        saveFile: ({required String fileName, required List<int> bytes}) async {
          savedName = fileName;
          savedBytes = bytes;
          return true;
        },
      ),
    );

    await _enterPasswords(tester, password: _password, confirmation: _password);
    await tester.tap(find.byKey(const Key('backupCreateButton')));
    await tester.pump();
    await tester.pump();

    expect(receivedPassword, _password);
    expect(find.text(_l10n.backupReady), findsOneWidget);
    expect(find.byKey(const Key('backupPasswordField')), findsNothing);
    expect(find.byKey(const Key('backupConfirmField')), findsNothing);

    await tester.tap(find.byKey(const Key('backupSaveButton')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(savedName, 'tessera-backup-20260301-1205.tessera');
    expect(savedBytes, orderedEquals(realBytes));
    expect(find.text(_l10n.backupSaved), findsOneWidget);
  });

  testWidgets('reports a cancelled save', (WidgetTester tester) async {
    final TestHarness harness = await _harness(tester);
    await _seedTwo(harness);
    await harness.pump(
      tester,
      BackupScreen(
        createBackup: ({required String password}) async => <int>[9, 8, 7],
        saveFile: ({
          required String fileName,
          required List<int> bytes,
        }) async => false,
      ),
    );

    await _enterPasswords(tester, password: _password, confirmation: _password);
    await _tapKey(tester, 'backupCreateButton');
    await _tapKey(tester, 'backupSaveButton');

    expect(find.text(_l10n.backupCancelled), findsOneWidget);
  });

  testWidgets('reports a platform failure while saving', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _seedTwo(harness);
    await harness.pump(
      tester,
      BackupScreen(
        createBackup: ({required String password}) async => <int>[9, 8, 7],
        saveFile: ({required String fileName, required List<int> bytes}) async {
          throw PlatformException(code: 'denied');
        },
      ),
    );

    await _enterPasswords(tester, password: _password, confirmation: _password);
    await _tapKey(tester, 'backupCreateButton');
    await _tapKey(tester, 'backupSaveButton');

    expect(find.text(_l10n.backupFailed), findsOneWidget);
  });

  testWidgets('renders the ready state at 2x text scale in dark mode', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final TestHarness harness = await _harness(tester);
    await _seedTwo(harness);
    await harness.pump(
      tester,
      BackupScreen(
        createBackup: ({required String password}) async =>
            List<int>.filled(64, 1),
        saveFile: ({
          required String fileName,
          required List<int> bytes,
        }) async => true,
        shareFile: ({
          required String fileName,
          required List<int> bytes,
        }) async {},
      ),
      textScale: 2,
      themeMode: ThemeMode.dark,
    );

    await _enterPasswords(tester, password: _password, confirmation: _password);
    // Trigger creation directly: this test exercises the 2x layout, and the
    // oversized form scrolls the button below the test viewport.
    tester
        .widget<FilledButton>(find.byKey(const Key('backupCreateButton')))
        .onPressed!();
    await tester.pump();
    await tester.pump();

    expect(find.text(_l10n.backupReady), findsOneWidget);
    expect(find.text(_l10n.backupSecurityNote), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
