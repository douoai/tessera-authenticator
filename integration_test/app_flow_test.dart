import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tessera_authenticator/main.dart' as app;
import 'package:tessera_authenticator/presentation/shared/widgets/otp_code_text.dart';

/// End-to-end smoke flow against the real app (secure storage + SQLite +
/// platform plugins) on a device or emulator.
///
/// The app keeps a single 250 ms time ticker while unlocked, so this test never
/// uses `pumpAndSettle`; it polls for the expected widget instead.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    fail('Timed out waiting for $finder');
  }

  Future<void> waitForAny(
    WidgetTester tester,
    List<Finder> finders, {
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finders.any((Finder finder) => finder.evaluate().isNotEmpty)) {
        return;
      }
    }
    fail('Timed out waiting for any of $finders');
  }

  testWidgets('add an account, see a code, and delete it', (tester) async {
    app.main();
    await tester.pump();

    // First launch may show the security primer. The emulator used for this
    // smoke test has no enrolled biometrics, so skip it when offered.
    final Finder setupSkip = find.byKey(const Key('setup-skip-button'));
    final Finder emptyTitle = find.byKey(const Key('home-empty-title'));
    await waitForAny(tester, <Finder>[setupSkip, emptyTitle]);
    if (setupSkip.evaluate().isNotEmpty) {
      await tester.tap(setupSkip);
      await tester.pump();
    }

    await waitFor(tester, emptyTitle);

    await tester.tap(find.text('Enter setup key'));
    await tester.pump();

    await waitFor(tester, find.byKey(const Key('add-issuer-field')));
    await tester.enterText(
      find.byKey(const Key('add-issuer-field')),
      'Example',
    );
    await tester.enterText(
      find.byKey(const Key('add-account-field')),
      'alice@example.com',
    );
    // RFC 4648 Base32 for "Hello!\xDE\xAD\xBE\xEF".
    await tester.enterText(
      find.byKey(const Key('add-secret-field')),
      'JBSWY3DPEHPK3PXP',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('add-continue-button')));
    await waitFor(tester, find.byKey(const Key('add-save-button')));

    await tester.tap(find.byKey(const Key('add-save-button')));
    // Wait for the home card (the preview screen also contains the issuer).
    await waitFor(tester, find.byTooltip('More actions'));

    final Finder codeFinder = find.byType(OtpCodeText);
    await waitFor(tester, codeFinder);
    expect(codeFinder, findsOneWidget);

    // Delete through the card menu and confirm the empty state returns.
    await tester.tap(find.byTooltip('More actions').first);
    await tester.pump();
    await waitFor(tester, find.text('Delete'));
    await tester.tap(find.text('Delete'));
    await waitFor(tester, find.text('Delete account?'));
    await tester.tap(find.widgetWithText(FilledButton, 'Delete permanently'));
    await waitFor(tester, emptyTitle);
  });
}
