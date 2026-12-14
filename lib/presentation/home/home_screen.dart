import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

import '../../core/platform/clipboard_service.dart';
import '../../domain/entities/account_summary.dart';
import '../../domain/entities/app_settings.dart';
import '../account/account_details_screen.dart';
import '../account/edit_account_screen.dart';
import '../add_account/add_account_sheet.dart';
import '../add_account/manual_entry_screen.dart';
import '../add_account/scan_screen.dart';
import '../app_scope.dart';
import '../backup/restore_screen.dart';
import '../lock/auth_cubit.dart';
import '../settings/settings_cubit.dart';
import '../settings/settings_screen.dart';
import '../shared/error_text.dart';
import '../shared/widgets/account_card.dart';
import '../shared/widgets/app_logo.dart';
import '../theme/app_spacing.dart';
import 'accounts_cubit.dart';
import 'widgets/home_empty_view.dart';
import 'widgets/home_error_banner.dart';
import 'widgets/home_error_state.dart';
import 'widgets/home_sync_banner.dart';
import 'widgets/reorder_accounts_screen.dart';

/// Overflow actions offered by the home app bar.
enum _HomeMenuAction { sortCustom, sortAlphabetical, reorder, lockNow }

/// Root screen of the unlocked app: account list, codes, and account actions.
///
/// Codes are never stored on this widget. Every build reads the current
/// [AccountsState], whose single ticker drives both the codes and the rings.
class HomeScreen extends StatefulWidget {
  /// Creates the home screen.
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Duration _clipboardClearDelay = Duration(seconds: 30);

  late final AccountsCubit _accountsCubit;
  final TextEditingController _searchController = TextEditingController();
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    _accountsCubit = context.read<AccountsCubit>();
    unawaited(_accountsCubit.start());
  }

  @override
  void dispose() {
    unawaited(_accountsCubit.stop());
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    // Locking is meaningless while the app lock is switched off.
    final bool lockEnabled = context.watch<SettingsCubit>().state.lockEnabled;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: _searchOpen ? _buildSearchField(l10n) : _buildBrand(l10n),
        actions: <Widget>[
          IconButton(
            key: const Key('home-search-toggle'),
            tooltip: _searchOpen ? l10n.actionClose : l10n.actionSearch,
            icon: Icon(
              _searchOpen ? Icons.close_rounded : Icons.search_rounded,
            ),
            onPressed: _toggleSearch,
          ),
          IconButton(
            key: const Key('home-add-account'),
            tooltip: l10n.actionAddAccount,
            icon: const Icon(Icons.add_rounded),
            onPressed: () => unawaited(showAddAccountSheet(context)),
          ),
          IconButton(
            key: const Key('home-settings'),
            tooltip: l10n.actionSettings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _openSettings(context),
          ),
          BlocBuilder<AccountsCubit, AccountsState>(
            buildWhen: (AccountsState previous, AccountsState next) {
              return previous.sortMode != next.sortMode ||
                  previous.hasAccounts != next.hasAccounts;
            },
            builder: (BuildContext context, AccountsState state) {
              return PopupMenuButton<_HomeMenuAction>(
                key: const Key('home-overflow-menu'),
                tooltip: l10n.moreActions,
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (_HomeMenuAction action) {
                  _handleMenuAction(context, action);
                },
                itemBuilder: (BuildContext context) {
                  return <PopupMenuEntry<_HomeMenuAction>>[
                    PopupMenuItem<_HomeMenuAction>(
                      enabled: false,
                      child: Text(
                        l10n.homeSortTitle,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ),
                    CheckedPopupMenuItem<_HomeMenuAction>(
                      value: _HomeMenuAction.sortCustom,
                      checked: state.sortMode == AccountSortOrder.custom,
                      child: Text(l10n.homeSortCustom),
                    ),
                    CheckedPopupMenuItem<_HomeMenuAction>(
                      value: _HomeMenuAction.sortAlphabetical,
                      checked: state.sortMode == AccountSortOrder.alphabetical,
                      child: Text(l10n.homeSortAlphabetical),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem<_HomeMenuAction>(
                      value: _HomeMenuAction.reorder,
                      enabled: state.hasAccounts,
                      child: _menuRow(
                        Icons.reorder_rounded,
                        l10n.homeReorderTitle,
                      ),
                    ),
                    if (lockEnabled) ...<PopupMenuEntry<_HomeMenuAction>>[
                      const PopupMenuDivider(),
                      PopupMenuItem<_HomeMenuAction>(
                        value: _HomeMenuAction.lockNow,
                        child: _menuRow(
                          Icons.lock_outline_rounded,
                          l10n.actionLockNow,
                        ),
                      ),
                    ],
                  ];
                },
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: BlocBuilder<AccountsCubit, AccountsState>(
        builder: (BuildContext context, AccountsState state) {
          final String? errorCode = state.errorCode;
          return Column(
            children: <Widget>[
              HomeSyncBanner(
                sample: state.sample,
                onTap: () => _openSettings(context),
              ),
              if (errorCode != null)
                HomeErrorBanner(
                  message: homeErrorMessage(l10n, errorCode),
                  onRetry: () => unawaited(_accountsCubit.reload()),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _accountsCubit.reload,
                  child: _buildBody(context, state, l10n),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBrand(AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const AppLogo(size: 28),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            l10n.appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    return TextField(
      key: const Key('home-search-field'),
      controller: _searchController,
      autofocus: true,
      textInputAction: TextInputAction.search,
      onChanged: (String value) {
        _accountsCubit.setQuery(value);
        setState(() {});
      },
      style: theme.textTheme.bodyLarge,
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                key: const Key('home-search-clear'),
                tooltip: l10n.actionClearSearch,
                icon: const Icon(Icons.clear_rounded, size: 20),
                onPressed: () {
                  _searchController.clear();
                  _accountsCubit.clearQuery();
                  setState(() {});
                },
              ),
      ),
    );
  }

  Widget _menuRow(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (_searchOpen) {
        final String query = _accountsCubit.state.query;
        _searchController.value = TextEditingValue(
          text: query,
          selection: TextSelection.collapsed(offset: query.length),
        );
      } else {
        _searchController.clear();
        _accountsCubit.clearQuery();
      }
    });
  }

  void _handleMenuAction(BuildContext context, _HomeMenuAction action) {
    switch (action) {
      case _HomeMenuAction.sortCustom:
        _setSortOrder(context, AccountSortOrder.custom);
      case _HomeMenuAction.sortAlphabetical:
        _setSortOrder(context, AccountSortOrder.alphabetical);
      case _HomeMenuAction.reorder:
        _openReorder(context);
      case _HomeMenuAction.lockNow:
        unawaited(context.read<AuthCubit>().lockNow());
    }
  }

  Widget _buildBody(
    BuildContext context,
    AccountsState state,
    AppLocalizations l10n,
  ) {
    if (state.loading && !state.hasAccounts) {
      return const Center(child: CircularProgressIndicator());
    }
    final String? errorCode = state.errorCode;
    if (errorCode != null && !state.hasAccounts) {
      // A failed first load must never masquerade as "no accounts yet".
      return HomeErrorState(
        title: l10n.errorTitle,
        message: homeErrorMessage(l10n, errorCode),
        retryLabel: l10n.actionRetry,
        onRetry: () => unawaited(_accountsCubit.reload()),
      );
    }
    if (!state.hasAccounts) {
      return HomeEmptyView(
        onScan: () => _openScanner(context),
        onManual: () => _openManualEntry(context),
        onRestore: () => _openRestore(context),
      );
    }
    final List<AccountSummary> accounts = state.visibleAccounts;
    if (accounts.isEmpty) {
      return HomeNoResultsView(
        onClearSearch: () {
          _searchController.clear();
          _accountsCubit.clearQuery();
          setState(() {});
        },
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double textScale =
            MediaQuery.textScalerOf(context).scale(16) / 16;
        // Very large text needs the full width for the code row.
        if (constraints.maxWidth >= 700 && textScale < 1.5) {
          return _buildGrid(context, state, accounts, l10n);
        }
        return _buildList(context, state, accounts, l10n);
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    AccountsState state,
    List<AccountSummary> accounts,
    AppLocalizations l10n,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          itemCount: accounts.length + 1,
          separatorBuilder: (BuildContext context, int index) {
            return const SizedBox(height: AppSpacing.sm);
          },
          itemBuilder: (BuildContext context, int index) {
            if (index == 0) {
              return _buildCountHeader(context, state, l10n, accounts.length);
            }
            final AccountSummary account = accounts[index - 1];
            return _buildCard(context, state, account, l10n);
          },
        ),
      ),
    );
  }

  Widget _buildGrid(
    BuildContext context,
    AccountsState state,
    List<AccountSummary> accounts,
    AppLocalizations l10n,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              sliver: SliverToBoxAdapter(
                child: _buildCountHeader(context, state, l10n, accounts.length),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 340,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  mainAxisExtent: _gridTileExtent(context),
                ),
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  return _buildCard(context, state, accounts[index], l10n);
                }, childCount: accounts.length),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCountHeader(
    BuildContext context,
    AccountsState state,
    AppLocalizations l10n,
    int count,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool searching = state.query.trim().isNotEmpty;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            searching ? l10n.searchResults(count) : l10n.labelAccounts(count),
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Flexible(
          child: PopupMenuButton<AccountSortOrder>(
            key: const Key('home-sort-menu'),
            tooltip: l10n.homeSortTitle,
            initialValue: state.sortMode,
            onSelected: (AccountSortOrder mode) => _setSortOrder(context, mode),
            itemBuilder: (BuildContext context) {
              return <PopupMenuEntry<AccountSortOrder>>[
                CheckedPopupMenuItem<AccountSortOrder>(
                  value: AccountSortOrder.custom,
                  checked: state.sortMode == AccountSortOrder.custom,
                  child: Text(l10n.homeSortCustom),
                ),
                CheckedPopupMenuItem<AccountSortOrder>(
                  value: AccountSortOrder.alphabetical,
                  checked: state.sortMode == AccountSortOrder.alphabetical,
                  child: Text(l10n.homeSortAlphabetical),
                ),
              ];
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.sort_rounded, size: 18, color: scheme.primary),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      state.sortMode == AccountSortOrder.custom
                          ? l10n.homeSortCustom
                          : l10n.homeSortAlphabetical,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_drop_down_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(
    BuildContext context,
    AccountsState state,
    AccountSummary account,
    AppLocalizations l10n,
  ) {
    final String? code = state.codeFor(account);
    return AccountCard(
      key: ValueKey<String>('home-account-${account.id}'),
      account: account,
      code: code ?? l10n.codeUnavailable,
      remainingFraction: state.remainingFraction(account),
      secondsRemaining: state.secondsRemaining(account),
      labels: AccountCardLabels(
        copyCode: l10n.actionCopy,
        copyCodeDone: l10n.copyCodeDone,
        details: l10n.detailsTitle,
        edit: l10n.editTitle,
        delete: l10n.actionDelete,
        moreActions: l10n.moreActions,
        openDetails: l10n.actionOpenDetails,
        cardSemantics: (String title, String digits) =>
            l10n.cardSemantics(title, digits),
        countdownSemantics: (int seconds) =>
            l10n.labelSecondsRemaining(seconds),
      ),
      onCopy: () => _copyCode(context, code),
      onOpenDetails: () => _openDetails(context, account),
      onEdit: () => _openEdit(context, account),
      onDelete: () => unawaited(_confirmDelete(context, account)),
    );
  }

  /// Grid tiles must be tall enough for the two-line header plus the code row
  /// at the active text scale; over-estimating only adds whitespace.
  double _gridTileExtent(BuildContext context) {
    final double scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final double extra = (scale - 1).clamp(0.0, 3.0).toDouble();
    return 120 + 48 * extra;
  }

  Future<bool> _copyCode(BuildContext context, String? code) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    if (code == null || code.isEmpty) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.codeUnavailable)));
      return false;
    }
    final bool autoClear = context
        .read<SettingsCubit>()
        .state
        .clipboardAutoClear;
    final ClipboardService clipboard = AppScope.of(context)
        .dependencies
        .clipboard;
    unawaited(HapticFeedback.lightImpact());
    try {
      await clipboard.copySensitive(
        code,
        autoClearAfter: _clipboardClearDelay,
        autoClear: autoClear,
      );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      return false;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            autoClear
                ? l10n.copiedToClipboardAutoClear
                : l10n.copiedToClipboard,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    return true;
  }

  void _openDetails(BuildContext context, AccountSummary account) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return AccountDetailsScreen(accountId: account.id);
          },
        ),
      ),
    );
  }

  void _openEdit(BuildContext context, AccountSummary account) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return EditAccountScreen(accountId: account.id);
          },
        ),
      ),
    );
  }

  void _openManualEntry(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const ManualEntryScreen(),
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const SettingsScreen(),
        ),
      ),
    );
  }

  void _openScanner(BuildContext context) {
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ScanScreen())),
    );
  }

  void _openRestore(BuildContext context) {
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const RestoreScreen())),
    );
  }

  void _openReorder(BuildContext context) {
    _setSortOrder(context, AccountSortOrder.custom);
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const ReorderAccountsScreen(),
        ),
      ),
    );
  }

  /// Applies the order immediately and persists it for the next launch.
  void _setSortOrder(BuildContext context, AccountSortOrder order) {
    _accountsCubit.setSortMode(order);
    final SettingsCubit settings = context.read<SettingsCubit>();
    if (settings.state.sortOrder == order) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    unawaited(() async {
      try {
        await settings.setSortOrder(order);
      } catch (error) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      }
    }());
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AccountSummary account,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final AccountsCubit cubit = context.read<AccountsCubit>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ColorScheme scheme = Theme.of(dialogContext).colorScheme;
        final String title = account.title;
        final String secondary = account.subtitle;
        return AlertDialog(
          title: Text(l10n.confirmDeleteTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                secondary.isEmpty ? title : '$title · $secondary',
                style: Theme.of(dialogContext).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(l10n.confirmDeleteBody),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.actionDeletePermanently),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }
    try {
      await cubit.deleteAccount(account.id);
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
    }
  }
}
