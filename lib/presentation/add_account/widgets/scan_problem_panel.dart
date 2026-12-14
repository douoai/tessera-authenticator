import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

/// Dedicated camera problem UI for the scan screen.
///
/// [onOpenSettings] is injected so the presentation layer owns the
/// `permission_handler` call and the widget stays testable without a camera.
class ScanProblemPanel extends StatelessWidget {
  /// Creates a camera problem panel.
  const ScanProblemPanel({
    required this.permissionDenied,
    required this.onOpenSettings,
    this.onRetry,
    super.key,
  });

  /// Whether the camera permission was denied (as opposed to being
  /// unavailable for another reason).
  final bool permissionDenied;

  final VoidCallback onOpenSettings;

  /// Optional camera restart action, shown after returning from settings.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String title = permissionDenied
        ? l10n.addCameraPermissionTitle
        : l10n.errCameraUnavailable;
    final String? body = permissionDenied ? l10n.addCameraPermissionBody : null;

    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                permissionDenied
                    ? Icons.no_photography_outlined
                    : Icons.videocam_off_outlined,
                size: 56,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              if (body != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('add-open-settings-button'),
                onPressed: onOpenSettings,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                icon: const Icon(Icons.settings_outlined),
                label: Text(l10n.actionOpenSettings),
              ),
              if (onRetry != null) ...<Widget>[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  child: Text(l10n.actionRetry),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
