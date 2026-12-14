import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/account_card.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/countdown_ring.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/monogram.dart';
import 'package:tessera_authenticator/presentation/theme/app_colors.dart';
import 'package:tessera_authenticator/presentation/theme/app_theme.dart';

AccountSummary _account({
  String id = 'account-1',
  String issuer = 'Acme',
  String accountName = 'alice@example.com',
  int digits = 6,
}) {
  return AccountSummary(
    id: id,
    issuer: issuer,
    accountName: accountName,
    config: OtpConfig(digits: digits),
    sortIndex: 0,
    createdAt: DateTime.utc(2024),
    updatedAt: DateTime.utc(2024),
  );
}

AccountCardLabels _labels() {
  return AccountCardLabels(
    copyCode: 'Copy code',
    details: 'Details',
    edit: 'Edit account',
    delete: 'Delete account',
    moreActions: 'More actions',
    copyCodeDone: 'Copied',
    openDetails: 'Open details',
    cardSemantics: (String title, String digits) =>
        '$title code: $digits. Open details',
    countdownSemantics: (int seconds) => 'Code expires in $seconds seconds',
  );
}

Widget _card({
  AccountSummary? account,
  String code = '123456',
  double remainingFraction = 0.5,
  int secondsRemaining = 15,
  AccountCardLabels? labels,
  VoidCallback? onCopy,
  VoidCallback? onOpenDetails,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) {
  return AccountCard(
    account: account ?? _account(),
    code: code,
    remainingFraction: remainingFraction,
    secondsRemaining: secondsRemaining,
    labels: labels ?? _labels(),
    onCopy: () async {
      onCopy?.call();
      return true;
    },
    onOpenDetails: onOpenDetails ?? () {},
    onEdit: onEdit ?? () {},
    onDelete: onDelete ?? () {},
  );
}

void _expectGrouped(WidgetTester tester, String grouped) {
  for (final String group in grouped.split(' ')) {
    expect(find.text(group), findsOneWidget);
  }
}

Future<void> _pumpCard(
  WidgetTester tester,
  Widget child, {
  ThemeData? theme,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      builder: (BuildContext context, Widget? widget) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: widget ?? const SizedBox.shrink(),
        );
      },
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('code formatting', () {
    test('groups 6, 7 and 8 digits', () {
      expect(AccountCard.groupCode('123456'), '123 456');
      expect(AccountCard.groupCode('1234567'), '123 4567');
      expect(AccountCard.groupCode('12345678'), '1234 5678');
      expect(AccountCard.groupCode(' 123 456 '), '123 456');
    });

    test('builds a digit-by-digit semantic label', () {
      expect(AccountCard.digitLabel('123456'), '1 2 3 4 5 6');
    });
  });

  group('AccountCard rendering', () {
    testWidgets('renders issuer, account and grouped code', (tester) async {
      await _pumpCard(tester, _card());

      expect(find.text('Acme'), findsOneWidget);
      expect(find.text('alice@example.com'), findsOneWidget);
      _expectGrouped(tester, '123 456');
      expect(find.byType(Monogram), findsOneWidget);
      expect(find.byType(CountdownRing), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders 7- and 8-digit groupings', (tester) async {
      await _pumpCard(tester, _card(code: '1234567'));
      _expectGrouped(tester, '123 4567');
      expect(tester.takeException(), isNull);

      await _pumpCard(tester, _card(code: '12345678'));
      _expectGrouped(tester, '1234 5678');
      expect(tester.takeException(), isNull);
    });

    testWidgets('uses the account name as title when issuer is empty', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        _card(
          account: _account(issuer: '', accountName: 'bob@example.com'),
        ),
      );

      expect(find.text('bob@example.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in dark theme with dark code ink', (tester) async {
      await _pumpCard(tester, _card(), theme: AppTheme.dark());

      final ThemeData theme = Theme.of(
        tester.element(find.byType(AccountCard)),
      );
      expect(theme.brightness, Brightness.dark);
      final Text codeText = tester.widget<Text>(find.text('123'));
      expect(codeText.style?.color, AppColors.dark.codeText);
      expect(tester.takeException(), isNull);
    });

    testWidgets('keeps the card width stable across code lengths', (
      tester,
    ) async {
      final List<double> widths = <double>[];
      for (final String code in <String>['123456', '1234567', '12345678']) {
        await _pumpCard(tester, _card(code: code));
        widths.add(tester.getSize(find.byType(AccountCard)).width);
      }

      expect(widths.first, greaterThan(0));
      expect(widths.toSet(), hasLength(1));
    });
  });

  group('AccountCard interaction', () {
    testWidgets('tapping the card opens details instead of copying', (
      tester,
    ) async {
      int copies = 0;
      int details = 0;
      await _pumpCard(
        tester,
        _card(onCopy: () => copies += 1, onOpenDetails: () => details += 1),
      );

      await tester.tap(find.text('Acme'));
      await tester.pump();

      expect(details, 1);
      expect(copies, 0);
    });

    testWidgets('copy button copies and confirms for a moment', (tester) async {
      int copies = 0;
      await _pumpCard(tester, _card(onCopy: () => copies += 1));

      await tester.tap(find.byKey(const Key('account-copy-button')));
      await tester.pump();

      expect(copies, 1);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byTooltip('Copied'), findsOneWidget);

      await tester.pump(AccountCard.copyFeedbackDuration);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.byTooltip('Copy code'), findsOneWidget);
    });

    testWidgets('overflow menu invokes details, edit and delete', (
      tester,
    ) async {
      int details = 0;
      int edits = 0;
      int deletes = 0;
      await _pumpCard(
        tester,
        _card(
          onOpenDetails: () => details += 1,
          onEdit: () => edits += 1,
          onDelete: () => deletes += 1,
        ),
      );

      Future<void> openMenu() async {
        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
      }

      await openMenu();
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Edit account'), findsOneWidget);
      expect(find.text('Delete account'), findsOneWidget);

      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(details, 1);

      await openMenu();
      await tester.tap(find.text('Edit account'));
      await tester.pumpAndSettle();
      expect(edits, 1);

      await openMenu();
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(deletes, 1);
    });

    testWidgets('exposes 48dp minimum tap targets', (tester) async {
      await _pumpCard(tester, _card());

      final Size copySize = tester.getSize(find.byTooltip('Copy code'));
      final Size menuSize = tester.getSize(find.byTooltip('More actions'));
      final Size cardSize = tester.getSize(find.byType(AccountCard));

      expect(copySize.width, greaterThanOrEqualTo(48));
      expect(copySize.height, greaterThanOrEqualTo(48));
      expect(menuSize.width, greaterThanOrEqualTo(48));
      expect(menuSize.height, greaterThanOrEqualTo(48));
      expect(cardSize.height, greaterThanOrEqualTo(48));
    });
  });

  group('AccountCard resilience', () {
    testWidgets('ellipsizes very long issuer and account names', (
      tester,
    ) async {
      final String longIssuer = 'A' * 160;
      final String longAccount = '${'user' * 80}@example.com';
      await _pumpCard(
        tester,
        _card(
          account: _account(issuer: longIssuer, accountName: longAccount),
        ),
      );

      expect(tester.takeException(), isNull);

      final Text issuerText = tester.widget<Text>(find.text(longIssuer));
      expect(issuerText.maxLines, 1);
      expect(issuerText.overflow, TextOverflow.ellipsis);

      final Text accountText = tester.widget<Text>(find.text(longAccount));
      expect(accountText.maxLines, 1);
      expect(accountText.overflow, TextOverflow.ellipsis);
    });

    testWidgets('lays out without overflow at textScaler 2.0 on a phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpCard(
        tester,
        _card(
          account: _account(
            issuer: 'A very long issuer name',
            accountName: 'person@example.com',
          ),
          code: '12345678',
        ),
        textScaler: const TextScaler.linear(2),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(AccountCard)).width,
        lessThanOrEqualTo(360),
      );
      _expectGrouped(tester, '1234 5678');
    });

    testWidgets('uses warning ring color in the final seconds', (tester) async {
      await _pumpCard(
        tester,
        _card(secondsRemaining: 5, remainingFraction: 0.1),
      );
      expect(
        tester.widget<CountdownRing>(find.byType(CountdownRing)).color,
        AppColors.light.warning,
      );

      await _pumpCard(
        tester,
        _card(secondsRemaining: 6, remainingFraction: 0.2),
      );
      expect(
        tester.widget<CountdownRing>(find.byType(CountdownRing)).color,
        AppColors.light.ringProgress,
      );
    });

    testWidgets('announces the code and countdown semantics', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await _pumpCard(tester, _card(code: '123456', secondsRemaining: 9));

        expect(find.bySemanticsLabel('1 2 3 4 5 6'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Code expires in 9 seconds'),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });
  });
}
