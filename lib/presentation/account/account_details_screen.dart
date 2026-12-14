import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/domain/entities/otp_config.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';
import 'package:tessera_authenticator/presentation/account/edit_account_screen.dart';
import 'package:tessera_authenticator/presentation/account/widgets/account_details_header.dart';
import 'package:tessera_authenticator/presentation/account/widgets/account_info_row.dart';
import 'package:tessera_authenticator/presentation/app_scope.dart';
import 'package:tessera_authenticator/presentation/home/accounts_cubit.dart';
import 'package:tessera_authenticator/presentation/settings/settings_cubit.dart';
import 'package:tessera_authenticator/presentation/shared/error_text.dart';
import 'package:tessera_authenticator/presentation/shared/otp_config_format.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/config_badges.dart';
import 'package:tessera_authenticator/presentation/theme/app_colors.dart';
import 'package:tessera_authenticator/presentation/theme/app_spacing.dart';

/// Full details for one account: its code, its configuration, and the actions
/// to copy, edit, or delete it.
class AccountDetailsScreen extends StatelessWidget {
  /// Creates the account details screen for [accountId].
  const AccountDetailsScreen({required this.accountId, super.key});

  /// Id of the account shown by this screen.
  final String accountId;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AccountsState state = context.watch<AccountsCubit>().state;
    final AccountSummary? account = _findAccount(state.accounts, accountId);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.detailsTitle)),
      body: SafeArea(
        child: account == null
            ? _MissingAccount(l10n: l10n)
            : _DetailsBody(account: account, state: state, l10n: l10n),
      ),
    );
  }

  static AccountSummary? _findAccount(
    List<AccountSummary> accounts,
    String id,
  ) {
    for (final AccountSummary account in accounts) {
      if (account.id == id) {
        return account;
      }
    }
    return null;
  }
}

/// Body shown when the requested account no longer exists.
class _MissingAccount extends StatelessWidget {
  const _MissingAccount({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              l10n.errAccountMissing,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).maybePop();
              },
              icon: const Icon(Icons.arrow_back_rounded),
              label: Text(l10n.actionBack),
            ),
          ],
        ),
      ),
    );
  }
}

/// Scrollable details content for an existing account.
class _DetailsBody extends StatelessWidget {
  const _DetailsBody({
    required this.account,
    required this.state,
    required this.l10n,
  });

  final AccountSummary account;
  final AccountsState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final String? rawCode = state.codeFor(account);
    final String? code = (rawCode == null || rawCode.isEmpty) ? null : rawCode;
    final int secondsRemaining = state.secondsRemaining(account);
    final double remainingFraction = state.remainingFraction(account);
    final DateFormat dateFormat = DateFormat.yMMMd(l10n.localeName).add_Hm();

    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: <Widget>[
              AccountDetailsHeader(
                account: account,
                code: code,
                unavailableLabel: l10n.codeUnavailable,
                secondsRemaining: secondsRemaining,
                remainingFraction: remainingFraction,
                countdownSemantics: l10n.labelSecondsRemaining(
                  secondsRemaining,
                ),
                copyLabel: l10n.detailsCopyCode,
                badges: ConfigBadges.labelsFor(account.config),
                onCopy: code == null
                    ? null
                    : () {
                        unawaited(_copyCode(context, code));
                      },
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  child: Column(
                    children: <Widget>[
                      AccountInfoRow(
                        label: l10n.labelIssuer,
                        value: _display(account.issuer),
                      ),
                      const Divider(height: 1),
                      AccountInfoRow(
                        label: l10n.labelAccountName,
                        value: _display(account.accountName),
                      ),
                      const Divider(height: 1),
                      AccountInfoRow(
                        label: l10n.labelAlgorithm,
                        value: account.config.algorithm.otpauthName,
                      ),
                      const Divider(height: 1),
                      AccountInfoRow(
                        label: l10n.labelDigits,
                        value: '${account.config.digits}',
                      ),
                      const Divider(height: 1),
                      AccountInfoRow(
                        label: l10n.labelPeriod,
                        value: l10n.labelSeconds(account.config.period),
                      ),
                      if (account.config.t0Seconds !=
                          OtpConfig.defaultT0Seconds) ...<Widget>[
                        const Divider(height: 1),
                        AccountInfoRow(
                          label: l10n.labelT0,
                          value: formatT0(
                            account.config.t0Seconds,
                            l10n.localeName,
                          ),
                        ),
                      ],
                      const Divider(height: 1),
                      AccountInfoRow(
                        label: l10n.labelAddedAt,
                        value: dateFormat.format(account.createdAt.toLocal()),
                      ),
                      const Divider(height: 1),
                      AccountInfoRow(
                        label: l10n.labelUpdatedAt,
                        value: dateFormat.format(account.updatedAt.toLocal()),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        _DetailsActionBar(
          l10n: l10n,
          onCopy: code == null
              ? null
              : () {
                  unawaited(_copyCode(context, code));
                },
          onEdit: () {
            unawaited(_openEdit(context));
          },
          onDelete: () {
            unawaited(_confirmDelete(context));
          },
        ),
      ],
    );
  }

  String _display(String value) {
    return value.trim().isEmpty ? '—' : value;
  }

  /// Haptic feedback is best effort and must never block the confirmation.
  Future<void> _performHaptic() async {
    try {
      await HapticFeedback.selectionClick();
    } on Exception {
      // Some hosts have no haptic support; copying still succeeded.
    }
  }

  /// Copies [code] through the injected clipboard boundary and reports back.
  ///
  /// A platform clipboard failure must surface as an error and never look like
  /// a successful copy, so the haptic only fires after the write completes.
  Future<void> _copyCode(BuildContext context, String code) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SettingsCubit settingsCubit = context.read<SettingsCubit>();
    final AppScope scope = AppScope.of(context);
    final bool autoClear = settingsCubit.state.clipboardAutoClear;
    try {
      await scope.dependencies.clipboard.copySensitive(
        code,
        autoClearAfter: const Duration(seconds: 30),
        autoClear: autoClear,
      );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      return;
    }
    unawaited(_performHaptic());
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            autoClear
                ? l10n.copiedToClipboardAutoClear
                : l10n.copiedToClipboard,
          ),
        ),
      );
  }

  /// Opens the edit screen for this account.
  Future<void> _openEdit(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext routeContext) {
          return EditAccountScreen(accountId: account.id);
        },
      ),
    );
  }

  /// Confirms and deletes the account, then leaves this screen.
  Future<void> _confirmDelete(BuildContext context) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);
    final ModalRoute<Object?>? route = ModalRoute.of<Object?>(context);
    final AccountsCubit cubit = context.read<AccountsCubit>();
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) {
            final ColorScheme scheme = Theme.of(dialogContext).colorScheme;
            final String title = account.title;
            final String secondary = account.subtitle;
            return AlertDialog(
              title: Text(l10n.detailsDeleteTitle),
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
                  Text(l10n.detailsDeleteBody),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(false);
                  },
                  child: Text(l10n.actionCancel),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.of(dialogContext).danger,
                    foregroundColor: scheme.onError,
                  ),
                  onPressed: () {
                    Navigator.of(dialogContext).pop(true);
                  },
                  child: Text(l10n.actionDeletePermanently),
                ),
              ],
            );
          },
        ) ??
        false;
    if (!confirmed) {
      return;
    }
    try {
      await cubit.deleteAccount(account.id);
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorText(l10n, error))));
      return;
    }
    if (route != null && route.isActive) {
      // Remove this exact route so a still-animating dialog cannot absorb the
      // pop and leave the deleted account visible.
      navigator.removeRoute(route);
    } else {
      await navigator.maybePop();
    }
  }
}

/// Pinned action bar: copying stays the single primary action, while edit and
/// delete remain reachable without scrolling past the metadata.
class _DetailsActionBar extends StatelessWidget {
  const _DetailsActionBar({
    required this.l10n,
    required this.onCopy,
    required this.onEdit,
    required this.onDelete,
  });

  final AppLocalizations l10n;
  final VoidCallback? onCopy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppColors colors = AppColors.of(context);
    final double textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final bool stackSecondary = textScale >= 1.5;

    final Widget editButton = OutlinedButton.icon(
      key: const Key('details-edit'),
      onPressed: onEdit,
      icon: const Icon(Icons.edit_outlined),
      label: Text(l10n.actionEdit),
    );
    final Widget deleteButton = OutlinedButton.icon(
      key: const Key('details-delete'),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.danger,
        side: BorderSide(color: colors.danger.withValues(alpha: 0.45)),
      ),
      onPressed: onDelete,
      icon: const Icon(Icons.delete_outline_rounded),
      label: Text(l10n.actionDelete),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('details-copy'),
                onPressed: onCopy,
                icon: const Icon(Icons.copy_all_rounded),
                label: Text(l10n.detailsCopyCode),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (stackSecondary) ...<Widget>[
              SizedBox(width: double.infinity, child: editButton),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(width: double.infinity, child: deleteButton),
            ] else
              Row(
                children: <Widget>[
                  Expanded(child: editButton),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: deleteButton),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
