import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../otp_code_format.dart';

/// Renders a one-time code as grouped digits that scale with the text theme.
///
/// The groups are separate [Text] leaves inside a [Wrap], so a large text scale
/// moves the second group onto its own line instead of shrinking the digits.
/// Screen readers receive the code digit by digit through [semanticLabel].
class OtpCodeText extends StatelessWidget {
  /// Creates a code display.
  const OtpCodeText({
    required this.code,
    this.style,
    this.semanticLabel,
    this.textAlign = TextAlign.start,
    super.key,
  });

  /// Digits-only code; whitespace is ignored.
  final String code;

  /// Optional style override; defaults to [AppTheme.codeStyle].
  final TextStyle? style;

  /// Accessibility label. Defaults to the digits separated by spaces.
  final String? semanticLabel;

  /// Alignment of the group row.
  final TextAlign textAlign;

  /// Space-separated digits for screen readers.
  static String digitLabel(String code) {
    return code.replaceAll(RegExp(r'\D'), '').split('').join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle effectiveStyle = style ?? AppTheme.codeStyle(context);
    final List<String> groups = formatOtpCode(code)
        .split(' ')
        .where((String group) => group.isNotEmpty)
        .toList();
    final double groupSpacing = (effectiveStyle.fontSize ?? 22) * 0.28;
    return Semantics(
      container: true,
      label: semanticLabel ?? digitLabel(code),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        // Keying on the digits restarts the fade exactly once per time step,
        // without leaving an outgoing copy in the tree.
        key: ValueKey<String>(code),
        tween: Tween<double>(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double progress, Widget? child) {
          return Opacity(
            opacity: 0.45 + 0.55 * progress,
            child: Transform.translate(
              offset: Offset(0, (1 - progress) * 3),
              child: child,
            ),
          );
        },
        child: Wrap(
          alignment: switch (textAlign) {
            TextAlign.center => WrapAlignment.center,
            TextAlign.end || TextAlign.right => WrapAlignment.end,
            _ => WrapAlignment.start,
          },
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: groupSpacing,
          runSpacing: groupSpacing * 0.2,
          children: <Widget>[
            for (final String group in groups)
              Text(group, maxLines: 1, softWrap: false, style: effectiveStyle),
          ],
        ),
      ),
    );
  }
}
