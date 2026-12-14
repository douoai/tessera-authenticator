import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

import '../../../domain/entities/account_summary.dart';
import '../../../domain/entities/otp_config.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../otp_code_format.dart';
import 'config_badges.dart';
import 'countdown_ring.dart';
import 'monogram.dart';
import 'otp_code_text.dart';

/// Localized strings and countdown formatter injected into [AccountCard].
///
/// Keeping every user-visible string here lets the app localize cards without
/// the widget depending on an l10n package.
final class AccountCardLabels extends Equatable {
  /// Creates a label bundle.
  const AccountCardLabels({
    required this.copyCode,
    required this.copyCodeDone,
    required this.details,
    required this.edit,
    required this.delete,
    required this.moreActions,
    required this.openDetails,
    required this.cardSemantics,
    required this.countdownSemantics,
  });

  /// Tooltip and action label for copying the current code.
  final String copyCode;

  /// Tooltip shown for a moment after a successful copy.
  final String copyCodeDone;

  /// Overflow-menu item that opens account details.
  final String details;

  /// Overflow-menu item that edits the account.
  final String edit;

  /// Overflow-menu item that deletes the account.
  final String delete;

  /// Tooltip for the overflow menu button.
  final String moreActions;

  /// Hint announced for the card tap action.
  final String openDetails;

  /// Builds the full card announcement from the title and spaced digits.
  final String Function(String title, String digits) cardSemantics;

  /// Builds the screen-reader announcement for the remaining seconds.
  final String Function(int seconds) countdownSemantics;

  @override
  List<Object> get props => <Object>[
    copyCode,
    copyCodeDone,
    details,
    edit,
    delete,
    moreActions,
    openDetails,
    cardSemantics,
    countdownSemantics,
  ];
}

/// Compact account card in the style of a mobile authenticator list.
///
/// The whole card opens details; only the trailing button copies. The button
/// turns into a check for a moment after a successful copy, driven by a
/// one-shot timer that is cancelled on dispose.
class AccountCard extends StatefulWidget {
  /// Creates an account card.
  const AccountCard({
    required this.account,
    required this.code,
    required this.remainingFraction,
    required this.secondsRemaining,
    required this.labels,
    required this.onCopy,
    required this.onOpenDetails,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  /// Brand-neutral ink used on every monogram disc.
  static const Color _monogramInk = Color(0xFF0A1A2A);

  /// Seconds at or below which the ring switches to the warning color.
  static const int warningThresholdSeconds = 5;

  /// How long the copy button shows its confirmation check.
  static const Duration copyFeedbackDuration = Duration(milliseconds: 1500);

  /// Secret-free account projection.
  final AccountSummary account;

  /// Current one-time code, digits only (whitespace is ignored).
  final String code;

  /// Remaining portion of the current period, `0.0..1.0`.
  final double remainingFraction;

  /// Whole seconds remaining in the current period.
  final int secondsRemaining;

  /// Localized labels and countdown formatter.
  final AccountCardLabels labels;

  /// Copies [code]; completes with whether the copy succeeded.
  final Future<bool> Function() onCopy;

  /// Opens the account details screen.
  final VoidCallback onOpenDetails;

  /// Opens the edit flow.
  final VoidCallback onEdit;

  /// Opens the delete confirmation.
  final VoidCallback onDelete;

  /// Groups digits for display: 6 and 7 digits become 3+3 / 3+4, and 8 digits
  /// become 4+4. Other lengths are returned with whitespace removed.
  static String groupCode(String code) => formatOtpCode(code);

  /// Space-separated digits so screen readers announce a code digit by digit.
  static String digitLabel(String code) => OtpCodeText.digitLabel(code);

  @override
  State<AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<AccountCard> {
  Timer? _copiedTimer;
  bool _copied = false;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleCopy() async {
    final bool copied = await widget.onCopy();
    if (!mounted || !copied) {
      return;
    }
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(AccountCard.copyFeedbackDuration, () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppColors colors = AppColors.of(context);
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final AccountSummary account = widget.account;
    final bool isExpiring =
        widget.secondsRemaining <= AccountCard.warningThresholdSeconds;
    final Color ringColor = isExpiring ? colors.warning : colors.ringProgress;
    final int paletteIndex = _paletteIndex(
      account.id,
      colors.monogramPalette.length,
    );
    final Color monogramBackground = colors.monogramPalette[paletteIndex];
    final double textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final List<String> badges = _configBadges(account.config);
    final bool showBadges = badges.isNotEmpty && textScale < 1.3;
    return Card(
      child: Semantics(
        container: true,
        button: true,
        explicitChildNodes: true,
        label: widget.labels.cardSemantics(
          account.title,
          AccountCard.digitLabel(widget.code),
        ),
        child: InkWell(
          onTap: widget.onOpenDetails,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xs + 2,
              6,
              AppSpacing.xs + 2,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Monogram(
                        text: account.title,
                        background: monogramBackground,
                        foreground: AccountCard._monogramInk,
                        size: 40,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            account.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (account.subtitle.isNotEmpty)
                            Text(
                              account.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    IconButton(
                      key: const Key('account-copy-button'),
                      onPressed: _handleCopy,
                      tooltip: _copied
                          ? widget.labels.copyCodeDone
                          : widget.labels.copyCode,
                      icon: AnimatedScale(
                        scale: _copied ? 1.1 : 1,
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        curve: Curves.easeOutBack,
                        child: TweenAnimationBuilder<Color?>(
                          tween: ColorTween(
                            end: _copied ? colors.success : scheme.primary,
                          ),
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          builder:
                              (
                                BuildContext context,
                                Color? color,
                                Widget? child,
                              ) {
                                return Icon(
                                  _copied
                                      ? Icons.check_rounded
                                      : Icons.copy_all_rounded,
                                  color: color,
                                );
                              },
                        ),
                      ),
                    ),
                    PopupMenuButton<_AccountCardAction>(
                      tooltip: widget.labels.moreActions,
                      icon: const Icon(Icons.more_vert_rounded),
                      iconColor: scheme.onSurfaceVariant,
                      onSelected: (_AccountCardAction action) {
                        switch (action) {
                          case _AccountCardAction.details:
                            widget.onOpenDetails();
                          case _AccountCardAction.edit:
                            widget.onEdit();
                          case _AccountCardAction.delete:
                            widget.onDelete();
                        }
                      },
                      itemBuilder: (BuildContext context) {
                        return <PopupMenuEntry<_AccountCardAction>>[
                          PopupMenuItem<_AccountCardAction>(
                            value: _AccountCardAction.details,
                            child: Text(widget.labels.details),
                          ),
                          PopupMenuItem<_AccountCardAction>(
                            value: _AccountCardAction.edit,
                            child: Text(widget.labels.edit),
                          ),
                          PopupMenuItem<_AccountCardAction>(
                            value: _AccountCardAction.delete,
                            child: Text(
                              widget.labels.delete,
                              style: TextStyle(color: colors.danger),
                            ),
                          ),
                        ];
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OtpCodeText(
                        code: widget.code,
                        style: AppTheme.codeStyle(context)
                            .copyWith(fontSize: 24, letterSpacing: 1.6),
                        semanticLabel: AccountCard.digitLabel(widget.code),
                      ),
                    ),
                    if (showBadges) ...<Widget>[
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(child: ConfigBadges(labels: badges)),
                    ],
                    const SizedBox(width: AppSpacing.xs),
                    CountdownRing(
                      fraction: widget.remainingFraction,
                      seconds: widget.secondsRemaining,
                      color: ringColor,
                      trackColor: colors.ringTrack,
                      semanticsLabel: widget.labels.countdownSemantics(
                        widget.secondsRemaining,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static List<String> _configBadges(OtpConfig config) {
    return <String>[
      if (config.algorithm != OtpAlgorithm.sha1) config.algorithm.otpauthName,
      if (config.digits != OtpConfig.defaultDigits) '${config.digits}',
      if (config.period != OtpConfig.defaultPeriod) '${config.period}s',
    ];
  }

  /// Stable 32-bit FNV-1a index so the same account keeps its disc color across
  /// launches and list reorderings.
  static int _paletteIndex(String id, int paletteLength) {
    if (paletteLength <= 0) {
      return 0;
    }
    int hash = 0x811C9DC5;
    for (final int unit in id.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash % paletteLength;
  }
}

enum _AccountCardAction { details, edit, delete }
