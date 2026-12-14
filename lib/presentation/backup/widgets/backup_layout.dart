import 'package:flutter/material.dart';

/// Left and right page padding used by the backup and restore flows.
const double backupPagePadding = 20;

/// Largest content width; wider windows keep the forms readable.
const double backupContentMaxWidth = 560;

/// Wraps [child] in the centered, width-constrained page column.
Widget backupPageWidth(Widget child) {
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: backupContentMaxWidth),
      child: child,
    ),
  );
}

/// Scrollable page body shared by the backup flow.
///
/// Every child is separated by a fixed gap so text-scale increases never cause
/// horizontal overflow; only vertical scrolling grows.
class BackupPage extends StatelessWidget {
  const BackupPage({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        backupPagePadding,
        12,
        backupPagePadding,
        32,
      ),
      child: backupPageWidth(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final Widget child in children)
              Padding(padding: const EdgeInsets.only(bottom: 16), child: child),
          ],
        ),
      ),
    );
  }
}

/// A titled card used for every distinct step of the flows.
class BackupSection extends StatelessWidget {
  const BackupSection({required this.child, this.title, this.icon, super.key});

  final String? title;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String? title = this.title;
    final IconData? icon = this.icon;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (title != null) ...<Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(icon, size: 22, color: scheme.primary),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Muted informational block for introductions and security notes.
class BackupNotice extends StatelessWidget {
  const BackupNotice({
    required this.message,
    this.icon = Icons.info_outline,
    this.emphasized = false,
    super.key,
  });

  final String message;
  final IconData icon;

  /// Uses the secondary container color for safety-critical notes.
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: emphasized
            ? scheme.secondaryContainer
            : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: emphasized ? scheme.secondary : scheme.outlineVariant,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            icon,
            size: 22,
            color: emphasized ? scheme.onSecondaryContainer : scheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: emphasized
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A compact three-step indicator shared by the backup flow.
///
/// The active step keeps its number, completed steps show a check, and the
/// labels stay on one line each so large text scales wrap rather than clip.
class BackupStepper extends StatelessWidget {
  const BackupStepper({
    required this.labels,
    required this.currentStep,
    super.key,
  }) : assert(currentStep >= 0 && currentStep < labels.length);

  final List<String> labels;
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Semantics(
      label: labels[currentStep],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int index = 0; index < labels.length; index++) ...<Widget>[
            if (index > 0)
              Expanded(
                child: Divider(
                  height: 24,
                  thickness: 2,
                  color: index <= currentStep
                      ? scheme.primary
                      : scheme.outlineVariant,
                ),
              ),
            if (index > 0) const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: index <= currentStep
                        ? scheme.primary
                        : scheme.surfaceContainerHighest,
                  ),
                  child: index < currentStep
                      ? Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: scheme.onPrimary,
                        )
                      : Text(
                          '${index + 1}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: index == currentStep
                                ? scheme.onPrimary
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 74,
                  child: Text(
                    labels[index],
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: index == currentStep
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      fontWeight: index == currentStep
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            if (index < labels.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

/// Inline error block; the text never contains passwords or secrets.
class BackupErrorText extends StatelessWidget {
  const BackupErrorText({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey<String>('backup-error-text'),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: scheme.onErrorContainer),
        ),
      ),
    );
  }
}
