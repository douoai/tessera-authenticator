import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/add_account/manual_entry_screen.dart';
import 'package:tessera_authenticator/presentation/add_account/paste_link_screen.dart';
import 'package:tessera_authenticator/presentation/add_account/scan_screen.dart';

/// Bottom sheet offering the ways to add an account.
Future<void> showAddAccountSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context);
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                child: Text(
                  l10n.actionAddAccount,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ListTile(
                key: const Key('add-sheet-scan'),
                leading: const Icon(Icons.qr_code_scanner_rounded),
                title: Text(l10n.homeScanButton),
                subtitle: Text(l10n.addScanHint),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(
                    navigator.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ScanScreen(),
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                key: const Key('add-sheet-paste'),
                leading: const Icon(Icons.link_rounded),
                title: Text(l10n.addPasteLinkTitle),
                subtitle: Text(l10n.addPasteLinkSubtitle),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(
                    navigator.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PasteLinkScreen(),
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                key: const Key('add-sheet-manual'),
                leading: const Icon(Icons.keyboard_alt_outlined),
                title: Text(l10n.homeManualButton),
                subtitle: Text(l10n.addManualSubtitle),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(
                    navigator.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ManualEntryScreen(),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
