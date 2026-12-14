import 'package:flutter/material.dart';

/// A single label/value row used by the account details metadata card.
///
/// Both sides are flexible and wrap, so long translated labels and values stay
/// inside the available width even at very large text scales.
class AccountInfoRow extends StatelessWidget {
  /// Creates a metadata row.
  const AccountInfoRow({required this.label, required this.value, super.key});

  /// Localized field name.
  final String label;

  /// Secret-free field value.
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Flexible(
            flex: 2,
            child: Text(
              label,
              softWrap: true,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              softWrap: true,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
