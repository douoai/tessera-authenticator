import 'package:flutter/material.dart';
import 'package:tessera_authenticator/domain/entities/account_summary.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/config_badges.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/countdown_ring.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/monogram.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/otp_code_text.dart';
import 'package:tessera_authenticator/presentation/theme/app_colors.dart';
import 'package:tessera_authenticator/presentation/theme/app_spacing.dart';
import 'package:tessera_authenticator/presentation/theme/app_theme.dart';

/// Header card for the account details screen.
///
/// Shows the account identity, the current one-time code, and the shared
/// countdown ring. Tapping the code copies it; the whole row therefore exposes
/// button semantics whenever a code is available.
class AccountDetailsHeader extends StatelessWidget {
  /// Creates a details header.
  const AccountDetailsHeader({
    required this.account,
    required this.code,
    required this.unavailableLabel,
    required this.secondsRemaining,
    required this.remainingFraction,
    required this.countdownSemantics,
    required this.copyLabel,
    required this.onCopy,
    this.badges = const <String>[],
    super.key,
  });

  /// Seconds at or below which the ring switches to the warning color.
  static const int warningThresholdSeconds = 5;

  /// Brand-neutral ink used on the monogram disc.
  static const Color _monogramInk = Color(0xFF0A1A2A);

  /// Secret-free account projection.
  final AccountSummary account;

  /// Current one-time code, or `null` when none can be produced.
  final String? code;

  /// Localized label shown instead of a code.
  final String unavailableLabel;

  /// Whole seconds remaining in the current period.
  final int secondsRemaining;

  /// Remaining portion of the current period, `0.0..1.0`.
  final double remainingFraction;

  /// Localized accessibility announcement for the countdown.
  final String countdownSemantics;

  /// Tooltip describing the copy action.
  final String copyLabel;

  /// Copies the current code, or `null` when copying is unavailable.
  final VoidCallback? onCopy;

  /// Non-default configuration tags shown under the identity.
  final List<String> badges;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppColors colors = AppColors.of(context);
    final bool hasCode = code != null && code!.isNotEmpty;
    final bool isExpiring = secondsRemaining <= warningThresholdSeconds;
    final Color ringColor = isExpiring ? colors.warning : colors.ringProgress;
    final int paletteIndex = _paletteIndex(
      account.id,
      colors.monogramPalette.length,
    );
    final Color monogramBackground = colors.monogramPalette[paletteIndex];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Monogram(
                    text: account.title,
                    background: monogramBackground,
                    foreground: _monogramInk,
                    size: 52,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        account.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (account.subtitle.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          account.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (badges.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              ConfigBadges(labels: badges, alignment: WrapAlignment.start),
            ],
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    container: true,
                    button: hasCode,
                    label: hasCode
                        ? code!.split('').join(' ')
                        : unavailableLabel,
                    excludeSemantics: true,
                    child: Tooltip(
                      message: copyLabel,
                      child: InkWell(
                        onTap: onCopy,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: hasCode
                              ? OtpCodeText(
                                  code: code!,
                                  style: AppTheme.codeStyle(context)
                                      .copyWith(fontSize: 34, letterSpacing: 3),
                                )
                              : Text(
                                  unavailableLabel,
                                  maxLines: 2,
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                CountdownRing(
                  fraction: remainingFraction,
                  seconds: secondsRemaining,
                  color: ringColor,
                  trackColor: colors.ringTrack,
                  semanticsLabel: countdownSemantics,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Stable 32-bit FNV-1a index so an account keeps its disc color.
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
