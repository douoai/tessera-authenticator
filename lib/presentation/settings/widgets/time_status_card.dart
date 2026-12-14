import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tessera_authenticator/core/time/time_sample.dart';
import 'package:tessera_authenticator/core/time/time_source.dart';
import 'package:tessera_authenticator/l10n/generated/app_localizations.dart';

/// Live synchronization status with an explicit, user-triggered sync action.
///
/// The card listens to the single shared [TimeSource.ticks] broadcast stream;
/// it never creates a timer of its own.
class TimeStatusCard extends StatefulWidget {
  const TimeStatusCard({required this.timeSource, super.key});

  final TimeSource timeSource;

  @override
  State<TimeStatusCard> createState() => _TimeStatusCardState();
}

class _TimeStatusCardState extends State<TimeStatusCard> {
  late TimeSample _sample;
  StreamSubscription<TimeSample>? _subscription;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _sample = widget.timeSource.current;
    _subscribe();
  }

  @override
  void didUpdateWidget(TimeStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.timeSource != widget.timeSource) {
      unawaited(_subscription?.cancel());
      _sample = widget.timeSource.current;
      _subscribe();
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    super.dispose();
  }

  void _subscribe() {
    _subscription = widget.timeSource.ticks.listen((TimeSample sample) {
      if (mounted) {
        setState(() => _sample = sample);
      }
    });
  }

  Future<void> _sync() async {
    if (_syncing) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _syncing = true);
    try {
      final response = await widget.timeSource.sync();
      if (!mounted) {
        return;
      }
      setState(() => _sample = widget.timeSource.current);
      if (response == null) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.errTimeSync)));
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.errTimeSync)));
      }
    } finally {
      if (mounted) {
        setState(() => _syncing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String status = _statusLabel(l10n, _sample.status);
    final bool hasOffset =
        _sample.status != TimeSyncStatus.never &&
        _sample.status != TimeSyncStatus.disabled;
    final DateTime? syncedAt = _sample.syncedAt;
    final String? server = _sample.server;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ListTile(
          leading: const Icon(Icons.schedule_rounded),
          title: Text(l10n.settingsTimeSync),
          subtitle: Text(l10n.settingsTimeSyncSubtitle),
        ),
        const Divider(height: 1),
        ListTile(
          leading: Icon(
            _statusIcon(_sample.status),
            color: _sample.status == TimeSyncStatus.failed
                ? scheme.error
                : scheme.primary,
          ),
          title: Text(status),
        ),
        if (_sample.deviceClockSuspect) ...<Widget>[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.warning_amber_rounded,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.settingsClockSuspect,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (hasOffset) ...<Widget>[
          const Divider(height: 1),
          ListTile(
            dense: true,
            leading: const Icon(Icons.tune_rounded),
            title: Text(l10n.settingsTimeOffset(_sample.offset.inMilliseconds)),
          ),
        ],
        if (syncedAt != null) ...<Widget>[
          const Divider(height: 1),
          ListTile(
            dense: true,
            leading: const Icon(Icons.history_rounded),
            title: Text(
              l10n.settingsTimeLastSync(_formatTimestamp(context, syncedAt)),
            ),
          ),
        ],
        if (server != null) ...<Widget>[
          const Divider(height: 1),
          ListTile(
            dense: true,
            leading: const Icon(Icons.dns_outlined),
            title: Text(l10n.settingsTimeServer(server)),
          ),
        ],
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonalIcon(
              key: const ValueKey<String>('settings_time_sync_button'),
              onPressed: _syncing ? null : _sync,
              icon: _syncing
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
              label: Text(_syncing ? l10n.settingsSyncing : l10n.actionSyncNow),
            ),
          ),
        ),
      ],
    );
  }

  String _formatTimestamp(BuildContext context, DateTime utc) {
    final DateTime local = utc.toLocal();
    final MaterialLocalizations material = MaterialLocalizations.of(context);
    final String date = material.formatCompactDate(local);
    final String time = material.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '$date $time';
  }

  String _statusLabel(AppLocalizations l10n, TimeSyncStatus status) {
    return switch (status) {
      TimeSyncStatus.synced => l10n.settingsTimeSynced,
      TimeSyncStatus.cached => l10n.settingsTimeCached,
      TimeSyncStatus.failed => l10n.settingsTimeFailed,
      TimeSyncStatus.never || TimeSyncStatus.disabled => l10n.settingsTimeNever,
    };
  }

  IconData _statusIcon(TimeSyncStatus status) {
    return switch (status) {
      TimeSyncStatus.synced => Icons.check_circle_outline_rounded,
      TimeSyncStatus.cached => Icons.history_toggle_off_rounded,
      TimeSyncStatus.failed => Icons.error_outline_rounded,
      TimeSyncStatus.never ||
      TimeSyncStatus.disabled => Icons.cloud_off_rounded,
    };
  }
}
