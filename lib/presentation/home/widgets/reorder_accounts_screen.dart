import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

import '../../../domain/entities/account_summary.dart';
import '../../../domain/entities/app_settings.dart';
import '../../shared/error_text.dart';
import '../accounts_cubit.dart';

/// Drag-to-reorder screen for the custom account order.
///
/// The list starts from the repository order (`AccountsState.accounts`) and
/// persists each completed drag through [AccountsCubit.reorder]. Only
/// secret-free summaries are held here.
class ReorderAccountsScreen extends StatefulWidget {
  /// Creates the reorder screen.
  const ReorderAccountsScreen({super.key});

  @override
  State<ReorderAccountsScreen> createState() => _ReorderAccountsScreenState();
}

class _ReorderAccountsScreenState extends State<ReorderAccountsScreen> {
  List<AccountSummary> _items = const <AccountSummary>[];
  bool _initialized = false;
  bool _saving = false;
  bool _pendingSave = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final AccountsCubit cubit = context.read<AccountsCubit>();
    if (cubit.state.sortMode != AccountSortOrder.custom) {
      cubit.setSortMode(AccountSortOrder.custom);
    }
    _items = List<AccountSummary>.of(cubit.state.accounts);
  }

  void _onReorderItem(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _items.length) {
      return;
    }
    if (newIndex < 0 || newIndex >= _items.length) {
      return;
    }
    setState(() {
      final AccountSummary moved = _items.removeAt(oldIndex);
      _items.insert(newIndex, moved);
    });
    _pendingSave = true;
    unawaited(_drainSaves());
  }

  /// Keyboard and screen-reader equivalent of a drag.
  void _move(int index, int delta) {
    _onReorderItem(index, index + delta);
  }

  Future<void> _drainSaves() async {
    if (_saving) {
      return;
    }
    _saving = true;
    try {
      while (_pendingSave) {
        _pendingSave = false;
        final List<String> ids = _items
            .map((AccountSummary account) => account.id)
            .toList(growable: false);
        try {
          await context.read<AccountsCubit>().reorder(ids);
        } catch (error) {
          if (!mounted) {
            return;
          }
          final AppLocalizations l10n = AppLocalizations.of(context);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
          await context.read<AccountsCubit>().reload();
          if (!mounted) {
            return;
          }
          setState(() {
            _items = List<AccountSummary>.of(
              context.read<AccountsCubit>().state.accounts,
            );
          });
          return;
        }
      }
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeReorderTitle)),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Text(
                l10n.homeReorderHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: _items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          l10n.labelAccounts(0),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                      buildDefaultDragHandles: false,
                      itemCount: _items.length,
                      onReorderItem: _onReorderItem,
                      itemBuilder: (BuildContext context, int index) {
                        final AccountSummary account = _items[index];
                        return ListTile(
                          key: ValueKey<String>(account.id),
                          title: Text(
                            account.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: account.subtitle.isEmpty
                              ? null
                              : Text(
                                  account.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          trailing: Semantics(
                            button: true,
                            label: l10n.reorderHandle(account.title),
                            customSemanticsActions:
                                <CustomSemanticsAction, VoidCallback>{
                                  CustomSemanticsAction(
                                    label: l10n.actionMoveUp,
                                  ): () =>
                                      _move(index, -1),
                                  CustomSemanticsAction(
                                    label: l10n.actionMoveDown,
                                  ): () =>
                                      _move(index, 1),
                                },
                            child: ReorderableDragStartListener(
                              index: index,
                              child: const Padding(
                                padding: EdgeInsets.all(8),
                                child: Icon(Icons.drag_handle_rounded),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
