/// Display grouping shared by every surface that shows a one-time code.
///
/// Six and seven digits become 3+3 / 3+4, eight digits become 4+4, and any
/// other length (or an already-space-separated code) is reduced to its digits.
/// Keeping one rule avoids codes looking different on the card, the details
/// screen, and the replacement preview.
String formatOtpCode(String code) {
  final String digits = code.replaceAll(RegExp(r'\s+'), '');
  return switch (digits.length) {
    6 || 7 => '${digits.substring(0, 3)} ${digits.substring(3)}',
    8 => '${digits.substring(0, 4)} ${digits.substring(4)}',
    _ => digits,
  };
}
