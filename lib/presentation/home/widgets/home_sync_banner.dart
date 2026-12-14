import 'package:flutter/material.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

import '../../../core/time/time_sample.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_spacing.dart';

/// Compact chip describing the freshness of the time source.
///
/// A healthy, synced clock renders nothing at all so the account list keeps
/// the full width. Degraded states (cached, offline, unsynced, or a clock that
/// jumped) show a small chip that opens the time settings.
class HomeSyncBanner extends StatelessWidget {
  /// Creates the sync chip.
  const HomeSyncBanner({required this.sample, required this.onTap, super.key});

  /// Latest time snapshot, or `null` before the first load.
  final TimeSample? sample;

  /// Opens the settings screen.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TimeSample? current = sample;
    // Nothing to report when there is no sample or the clock is trusted;
    // silence is the healthiest signal and avoids a permanent banner.
    final bool healthy =
        current != null &&
        current.status == TimeSyncStatus.synced &&
        !current.deviceClockSuspect;
    final Duration duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.centerLeft,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: current == null || healthy
            ? const SizedBox.shrink(key: ValueKey<String>('sync-banner-none'))
            : _buildChip(context, current),
      ),
    );
  }

  Widget _buildChip(BuildContext context, TimeSample current) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppColors colors = AppColors.of(context);

    final (
      String label,
      IconData icon,
      Color tint,
      bool prominent,
    ) = current.deviceClockSuspect
        ? (
            l10n.homeClockSuspect,
            Icons.warning_amber_rounded,
            colors.warning,
            true,
          )
        : switch (current.status) {
            TimeSyncStatus.synced => (
              l10n.homeSyncSynced,
              Icons.cloud_done_rounded,
              colors.success,
              false,
            ),
            TimeSyncStatus.cached => (
              l10n.homeSyncCached,
              Icons.history_rounded,
              scheme.onSurfaceVariant,
              false,
            ),
            TimeSyncStatus.failed => (
              l10n.homeSyncFailed,
              Icons.cloud_off_rounded,
              colors.warning,
              true,
            ),
            TimeSyncStatus.never || TimeSyncStatus.disabled => (
              l10n.homeSyncNever,
              Icons.schedule_rounded,
              scheme.onSurfaceVariant,
              false,
            ),
          };

    return Padding(
      key: ValueKey<String>(label),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          container: true,
          button: true,
          liveRegion: prominent,
          label: label,
          excludeSemantics: true,
          child: Material(
            color: prominent
                ? scheme.surfaceContainerHigh
                : scheme.surfaceContainer,
            borderRadius: AppRadii.smallRadius,
            child: InkWell(
              onTap: onTap,
              borderRadius: AppRadii.smallRadius,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 15, color: tint),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: prominent ? tint : scheme.onSurfaceVariant,
                          fontWeight: prominent
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
