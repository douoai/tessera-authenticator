import 'package:flutter/material.dart';

/// A circular monogram disc that shows the first letter of [text].
///
/// Used as the leading visual on account cards. The single glyph is scaled to
/// fit, so oversized text scalers never overflow the disc.
class Monogram extends StatelessWidget {
  /// Creates a monogram disc.
  const Monogram({
    required this.text,
    required this.background,
    required this.foreground,
    this.size = 44,
    super.key,
  });

  /// Source text; the first grapheme is upper-cased. Empty text shows `?`.
  final String text;

  /// Disc fill color.
  final Color background;

  /// Glyph color.
  final Color foreground;

  /// Disc diameter in logical pixels.
  final double size;

  /// Returns the single character displayed for [text].
  ///
  /// Trims surrounding whitespace, takes the first grapheme cluster (so emoji
  /// and surrogate pairs stay intact), and upper-cases it.
  static String initialOf(String text) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return '?';
    }
    return trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Padding(
          padding: EdgeInsets.all(size * 0.16),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                initialOf(text),
                maxLines: 1,
                style: TextStyle(
                  color: foreground,
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
