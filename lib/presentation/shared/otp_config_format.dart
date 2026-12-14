import 'package:intl/intl.dart';

/// Formats the TOTP time origin (whole seconds since the Unix epoch).
///
/// The value is rendered in UTC because T0 itself is defined against UTC; the
/// locale only affects the month/day order.
String formatT0(int seconds, String localeName) {
  final DateTime instant = DateTime.fromMillisecondsSinceEpoch(
    seconds * 1000,
    isUtc: true,
  );
  return '${DateFormat.yMMMd(localeName).add_Hm().format(instant)} UTC';
}
