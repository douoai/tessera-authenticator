import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/error/app_exception.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/domain/entities/pending_account.dart';
import 'package:tessera_authenticator/domain/repositories/backup_service.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/backup/restore_screen.dart';

import '../helpers/test_harness.dart';

const String _password = 'correct horse battery';
const String _appVersion = '1.0.0-test';

final AppLocalizations _l10n = lookupAppLocalizations(const Locale('en'));

RestorePreview _manualPreview({String token = 'token-1'}) {
  return RestorePreview(
    token: token,
    createdAt: DateTime.utc(2026, 3, 1, 12),
    accounts: const <RestoreAccountPreview>[
      RestoreAccountPreview(
        previewId: 'preview-1',
        issuer: 'Acme',
        accountName: 'alice@example.com',
        config: OtpConfig(),
        duplicate: false,
      ),
      RestoreAccountPreview(
        previewId: 'preview-2',
        issuer: 'Beta',
        accountName: 'bob@example.com',
        config: OtpConfig(digits: 8),
        duplicate: true,
      ),
    ],
  );
}

Future<TestHarness> _harness(WidgetTester tester) async {
  final TestHarness harness = await TestHarness.create();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await harness.dispose();
  });
  return harness;
}

Future<void> _pumpRestore(
  WidgetTester tester,
  TestHarness harness, {
  required InspectBackupCallback inspectBackup,
  ApplyRestoreCallback? applyRestore,
  DiscardRestoreCallback? discardRestore,
  BackupFileReadCallback? readFile,
  BackupFilePickCallback? pickFile,
  double textScale = 1,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return harness.pump(
    tester,
    RestoreScreen(
      pickFile:
          pickFile ??
          () async => const BackupFileChoice(
            name: 'tessera-backup.tessera',
            path: '/tmp/tessera-backup.tessera',
          ),
      readFile: readFile ?? (_) async => <int>[1, 2, 3],
      inspectBackup: inspectBackup,
      applyRestore: applyRestore,
      discardRestore: discardRestore,
    ),
    textScale: textScale,
    themeMode: themeMode,
  );
}

Finder _scrollable() {
  return find
      .descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      )
      .first;
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final Finder finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 300, scrollable: _scrollable());
  }
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _chooseFile(WidgetTester tester) {
  return _tapKey(tester, 'restoreChooseFileButton');
}

Future<void> _verifyWithPassword(WidgetTester tester, String password) async {
  final Finder field = find.byKey(const Key('restorePasswordField'));
  if (field.evaluate().isEmpty) {
    await tester.scrollUntilVisible(field, 300, scrollable: _scrollable());
  }
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, password);
  await _tapKey(tester, 'restoreVerifyButton');
}

Future<(AccountSummary, AccountSummary)> _seedTwo(TestHarness harness) async {
  final AccountSummary alice = await harness.seedAccount(
    issuer: 'Acme',
    accountName: 'alice@example.com',
    secretAscii: '12345678901234567890',
  );
  final AccountSummary bob = await harness.seedAccount(
    issuer: 'Beta',
    accountName: 'bob@example.com',
    secretAscii: '09876543210987654321',
  );
  return (alice, bob);
}

Future<List<int>> _createRealBackup(
  WidgetTester tester,
  TestHarness harness,
) async {
  final List<int>? bytes = await tester.runAsync(
    () => harness.backup.createBackup(
      password: _password,
      appVersion: _appVersion,
    ),
  );
  expect(bytes, isNotNull);
  return bytes!;
}

Future<RestorePreview> _inspectRealBackup(
  WidgetTester tester,
  TestHarness harness,
  List<int> bytes,
) async {
  final RestorePreview? preview = await tester.runAsync(
    () => harness.backup.inspectBackup(bytes: bytes, password: _password),
  );
  expect(preview, isNotNull);
  return preview!;
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 25; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
}

Future<void> _letRealWorkFinish(WidgetTester tester) async {
  for (var attempt = 0; attempt < 10; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

void main() {
  testWidgets('wrong password is reported, then the correct one previews', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    var attempts = 0;
    var applyCalls = 0;
    final RestorePreview preview = _manualPreview();
    await _pumpRestore(
      tester,
      harness,
      inspectBackup:
          ({required List<int> bytes, required String password}) async {
            attempts++;
            if (attempts == 1) {
              throw const BackupException(BackupError.wrongPassword);
            }
            expect(password, _password);
            return preview;
          },
      applyRestore:
          ({required String token, required DuplicateStrategy strategy}) async {
            applyCalls++;
            return const RestoreResult(added: 0, updated: 0, skipped: 0);
          },
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, 'wrongpass');

    expect(find.text(_l10n.restoreWrongPassword), findsOneWidget);
    expect(find.byKey(const Key('restorePasswordField')), findsOneWidget);
    expect(applyCalls, 0);

    await _verifyWithPassword(tester, _password);

    expect(find.text(_l10n.restoreAccountCount(2)), findsOneWidget);
    expect(find.text(_l10n.restoreDuplicates(1)), findsOneWidget);
    expect(find.textContaining('Created:'), findsOneWidget);
    expect(applyCalls, 0);
  });

  testWidgets('maps each backup exception to its precise message', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    final List<(BackupError, String)> cases = <(BackupError, String)>[
      (BackupError.corrupted, _l10n.restoreCorrupted),
      (BackupError.unsupportedVersion, _l10n.restoreUnsupported),
      (BackupError.tooLarge, _l10n.restoreFileTooLarge),
      (BackupError.invalidContent, _l10n.restoreInvalid),
    ];
    for (final (BackupError reason, String message) in cases) {
      await _pumpRestore(
        tester,
        harness,
        inspectBackup:
            ({required List<int> bytes, required String password}) async {
              throw BackupException(reason);
            },
      );
      await _chooseFile(tester);
      await _verifyWithPassword(tester, _password);
      expect(find.text(message), findsOneWidget, reason: reason.name);
    }
  });

  testWidgets('rejects files larger than 16 MiB before asking for a password', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _pumpRestore(
      tester,
      harness,
      readFile: (_) async => List<int>.filled(maxBackupFileBytes + 1, 0),
      inspectBackup:
          ({required List<int> bytes, required String password}) async {
            fail('inspection must not run for an oversized file');
          },
    );

    await _chooseFile(tester);

    expect(find.text(_l10n.restoreFileTooLarge), findsOneWidget);
    expect(find.byKey(const Key('restorePasswordField')), findsNothing);
  });

  testWidgets('an oversized file from the picker is rejected unread', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _pumpRestore(
      tester,
      harness,
      pickFile: () async => const BackupFileChoice(
        name: 'huge.tessera',
        path: '/tmp/huge.tessera',
        size: maxBackupFileBytes + 1,
      ),
      readFile: (_) async {
        fail('an oversized file must not be read');
      },
      inspectBackup:
          ({required List<int> bytes, required String password}) async {
            fail('inspection must not run for an oversized file');
          },
    );

    await _chooseFile(tester);

    expect(find.text(_l10n.restoreFileTooLarge), findsOneWidget);
    expect(find.byKey(const Key('restorePasswordField')), findsNothing);
  });

  testWidgets('skip restore adds missing accounts and reloads the cubit', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    final (AccountSummary alice, AccountSummary bob) = await _seedTwo(harness);
    final List<int> bytes = await _createRealBackup(tester, harness);

    await harness.repository.update(
      id: alice.id,
      edit: const AccountEdit(
        issuer: 'Acme',
        accountName: 'alice@example.com',
        config: OtpConfig(digits: 8),
      ),
    );
    await harness.repository.delete(bob.id);
    await harness.accountsCubit.reload();

    final RestorePreview preview = await _inspectRealBackup(
      tester,
      harness,
      bytes,
    );
    expect(preview.totalCount, 2);
    expect(preview.duplicateCount, 1);

    await _pumpRestore(
      tester,
      harness,
      readFile: (_) async => bytes,
      inspectBackup: ({
        required List<int> bytes,
        required String password,
      }) async => preview,
      applyRestore:
          ({required String token, required DuplicateStrategy strategy}) {
            return harness.backup.applyRestore(
              restoreToken: token,
              strategy: strategy,
            );
          },
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, _password);
    await _tapKey(tester, 'restoreStartButton');
    await _pumpUntilFound(tester, find.text(_l10n.restoreDone));

    expect(find.text(_l10n.restoreDone), findsOneWidget);
    expect(find.text(_l10n.restoreSuccess(1, 0, 1)), findsOneWidget);

    await tester.tap(find.byKey(const Key('restoreDoneButton')));
    await tester.pump();
    await _letRealWorkFinish(tester);

    final List<AccountSummary> accounts = await harness.repository.getAll();
    expect(accounts.length, 2);
    final AccountSummary restoredAlice = accounts.firstWhere(
      (AccountSummary account) => account.accountName == 'alice@example.com',
    );
    expect(restoredAlice.config.digits, 8);
    expect(
      accounts.any(
        (AccountSummary account) => account.accountName == 'bob@example.com',
      ),
      isTrue,
    );
    expect(harness.accountsCubit.state.accounts.length, 2);
  });

  testWidgets('overwrite restore replaces the duplicate account', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    final (AccountSummary alice, AccountSummary bob) = await _seedTwo(harness);
    final List<int> bytes = await _createRealBackup(tester, harness);

    await harness.repository.update(
      id: alice.id,
      edit: const AccountEdit(
        issuer: 'Acme',
        accountName: 'alice@example.com',
        config: OtpConfig(digits: 8),
      ),
    );
    await harness.repository.delete(bob.id);
    await harness.accountsCubit.reload();

    final RestorePreview preview = await _inspectRealBackup(
      tester,
      harness,
      bytes,
    );
    expect(preview.duplicateCount, 1);

    await _pumpRestore(
      tester,
      harness,
      readFile: (_) async => bytes,
      inspectBackup: ({
        required List<int> bytes,
        required String password,
      }) async => preview,
      applyRestore:
          ({required String token, required DuplicateStrategy strategy}) {
            return harness.backup.applyRestore(
              restoreToken: token,
              strategy: strategy,
            );
          },
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, _password);
    await _tapKey(tester, 'restoreStrategyOverwrite');
    await _tapKey(tester, 'restoreStartButton');
    await tester.pump();

    expect(find.byKey(const Key('restoreOverwriteDialog')), findsOneWidget);
    expect(find.text(_l10n.restoreOverwriteConfirmBody(1, 1)), findsOneWidget);

    await _tapKey(tester, 'restoreOverwriteConfirm');
    await _pumpUntilFound(tester, find.text(_l10n.restoreDone));

    expect(find.text(_l10n.restoreSuccess(1, 1, 0)), findsOneWidget);

    await tester.tap(find.byKey(const Key('restoreDoneButton')));
    await tester.pump();
    await _letRealWorkFinish(tester);

    final List<AccountSummary> accounts = await harness.repository.getAll();
    expect(accounts.length, 2);
    final AccountSummary restoredAlice = accounts.firstWhere(
      (AccountSummary account) => account.accountName == 'alice@example.com',
    );
    expect(restoredAlice.config.digits, OtpConfig.defaultDigits);
    expect(harness.accountsCubit.state.accounts.length, 2);
  });

  testWidgets('cancelling the overwrite confirmation imports nothing', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    var applyCalls = 0;
    await _pumpRestore(
      tester,
      harness,
      inspectBackup: ({
        required List<int> bytes,
        required String password,
      }) async => _manualPreview(),
      applyRestore:
          ({required String token, required DuplicateStrategy strategy}) async {
            applyCalls++;
            return const RestoreResult(added: 0, updated: 0, skipped: 0);
          },
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, _password);
    await _tapKey(tester, 'restoreStrategyOverwrite');
    await _tapKey(tester, 'restoreStartButton');
    await tester.pump();
    expect(find.byKey(const Key('restoreOverwriteDialog')), findsOneWidget);

    await _tapKey(tester, 'restoreOverwriteCancel');
    await tester.pump();

    expect(find.byKey(const Key('restoreOverwriteDialog')), findsNothing);
    expect(find.text(_l10n.restoreDone), findsNothing);
    expect(applyCalls, 0);
    expect(find.byKey(const Key('restoreStartButton')), findsOneWidget);
  });

  testWidgets('back is blocked while the import is running', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    final Completer<RestoreResult> gate = Completer<RestoreResult>();
    await _pumpRestore(
      tester,
      harness,
      inspectBackup: ({
        required List<int> bytes,
        required String password,
      }) async => _manualPreview(),
      applyRestore:
          ({required String token, required DuplicateStrategy strategy}) {
            return gate.future;
          },
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, _password);
    await _tapKey(tester, 'restoreStartButton');
    await tester.pump();

    final IconButton back = tester.widget<IconButton>(
      find.byKey(const Key('restoreBackButton')),
    );
    expect(back.onPressed, isNull);
    final PopScope<Object?> scope = tester.widget<PopScope<Object?>>(
      find.descendant(
        of: find.byType(RestoreScreen),
        matching: find.byType(PopScope<Object?>),
      ),
    );
    expect(scope.canPop, isFalse);

    final bool handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await tester.pump();
    expect(find.byType(RestoreScreen), findsOneWidget);
    expect(find.byKey(const Key('restoreStartButton')), findsOneWidget);

    gate.completeError(const BackupException(BackupError.corrupted));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('a failed restore keeps existing accounts and the token', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _seedTwo(harness);

    await _pumpRestore(
      tester,
      harness,
      inspectBackup: ({
        required List<int> bytes,
        required String password,
      }) async => _manualPreview(),
      applyRestore:
          ({required String token, required DuplicateStrategy strategy}) async {
            throw const BackupException(BackupError.corrupted);
          },
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, _password);
    await _tapKey(tester, 'restoreStartButton');

    // The inline error sits above the account list; scroll back to it.
    await tester.drag(_scrollable(), const Offset(0, 2000));
    await tester.pump();
    expect(find.textContaining(_l10n.restoreFailed), findsOneWidget);
    expect(find.textContaining(_l10n.errBackupCorrupted), findsOneWidget);
    expect(find.text(_l10n.restoreDone), findsNothing);

    final List<AccountSummary> accounts = await harness.repository.getAll();
    expect(accounts.length, 2);
    // A non-consuming failure keeps the pending token for a retry.
    await tester.scrollUntilVisible(
      find.byKey(const Key('restoreStartButton')),
      300,
      scrollable: _scrollable(),
    );
    expect(find.byKey(const Key('restoreStartButton')), findsOneWidget);
  });

  testWidgets('abandoning a restore discards the pending token', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _seedTwo(harness);
    final List<int> bytes = await _createRealBackup(tester, harness);
    final RestorePreview preview = await _inspectRealBackup(
      tester,
      harness,
      bytes,
    );

    await _pumpRestore(
      tester,
      harness,
      readFile: (_) async => bytes,
      inspectBackup: ({
        required List<int> bytes,
        required String password,
      }) async => preview,
      applyRestore:
          ({required String token, required DuplicateStrategy strategy}) async {
            fail('abandoned restores must never import');
          },
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, _password);
    await tester.scrollUntilVisible(
      find.byKey(const Key('restoreStartButton')),
      300,
      scrollable: _scrollable(),
    );
    expect(find.byKey(const Key('restoreStartButton')), findsOneWidget);

    await tester.tap(find.byKey(const Key('restoreBackButton')));
    await tester.pump();

    expect(find.byKey(const Key('restoreStartButton')), findsNothing);
    expect(harness.accountsCubit.state.accounts.length, 2);

    await tester.runAsync(() async {
      await expectLater(
        harness.backup.applyRestore(
          restoreToken: preview.token,
          strategy: DuplicateStrategy.skip,
        ),
        throwsA(isA<BackupException>()),
      );
    });
  });

  testWidgets('preview renders at 2x text scale in dark mode', (
    WidgetTester tester,
  ) async {
    final TestHarness harness = await _harness(tester);
    await _pumpRestore(
      tester,
      harness,
      textScale: 2,
      themeMode: ThemeMode.dark,
      inspectBackup: ({
        required List<int> bytes,
        required String password,
      }) async => _manualPreview(),
    );

    await _chooseFile(tester);
    await _verifyWithPassword(tester, _password);

    expect(find.text(_l10n.restorePreviewTitle), findsOneWidget);
    expect(find.text(_l10n.restoreAccountCount(2)), findsOneWidget);
    expect(find.text(_l10n.restoreDuplicates(1)), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('restoreStartButton')),
      300,
      scrollable: _scrollable(),
    );
    await tester.pump();
    expect(find.byKey(const Key('restoreStartButton')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
