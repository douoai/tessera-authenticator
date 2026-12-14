import 'package:flutter/material.dart';

/// A titled, card-wrapped group of settings rows.
///
/// Rows are separated by hairline dividers so that any mix of tiles, switches,
/// and choices reads as one Material 3 card.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    required this.title,
    required this.children,
    super.key,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 8),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (
                  int index = 0;
                  index < children.length;
                  index++
                ) ...<Widget>[
                  if (index > 0) const Divider(height: 1),
                  children[index],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// An enumerated setting rendered as "current value + chevron".
///
/// Tapping opens a bottom sheet, which keeps long localized values readable at
/// large text scales where an inline dropdown would truncate the label.
class SettingsDropdownRow<T> extends StatelessWidget {
  const SettingsDropdownRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.dropdownKey,
    super.key,
  });

  final IconData icon;
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final Key? dropdownKey;

  String get _currentLabel {
    for (final DropdownMenuItem<T> item in items) {
      if (item.value == value) {
        final Widget child = item.child;
        if (child is Text && child.data != null) {
          return child.data!;
        }
      }
    }
    return '';
  }

  Future<void> _open(BuildContext context) async {
    final T? selected = await showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        final ThemeData theme = Theme.of(sheetContext);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              for (final DropdownMenuItem<T> item in items)
                ListTile(
                  title: item.child,
                  selected: item.value == value,
                  trailing: item.value == value
                      ? Icon(
                          Icons.check_rounded,
                          color: theme.colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(item.value),
                ),
            ],
          ),
        );
      },
    );
    if (selected != null) {
      onChanged?.call(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return ListTile(
      key: dropdownKey,
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(
        _currentLabel,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onChanged == null ? null : () => _open(context),
    );
  }
}
