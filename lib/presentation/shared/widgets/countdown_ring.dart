import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A fixed-size circular countdown dial with the remaining seconds centered
/// inside it.
///
/// The widget is purely declarative: callers drive [fraction] and [seconds]
/// from their own timer tick (Tessera refreshes at roughly 4 Hz), so no
/// [AnimationController] is created here and the dial never changes size.
/// Screen readers announce [semanticsLabel] instead of the standalone digits.
class CountdownRing extends StatelessWidget {
  /// Creates a countdown ring.
  ///
  /// [fraction] is clamped to `0.0..1.0` while painting. [color] is the arc
  /// color; callers choose a warning tone when time is nearly up.
  const CountdownRing({
    required this.fraction,
    required this.seconds,
    required this.color,
    required this.trackColor,
    required this.semanticsLabel,
    this.size = 44,
    this.strokeWidth = 4,
    super.key,
  });

  /// Remaining portion of the current time step, from `0.0` to `1.0`.
  final double fraction;

  /// Whole seconds remaining, shown centered inside the ring.
  final int seconds;

  /// Color of the elapsed-progress arc (supplied by the caller, so the warning
  /// state stays a presentation decision).
  final Color color;

  /// Color of the unfilled circle behind the arc.
  final Color trackColor;

  /// Localized accessibility announcement for the remaining time.
  final String semanticsLabel;

  /// Outer diameter in logical pixels.
  final double size;

  /// Width of the painted arc.
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final TextStyle secondsStyle =
        Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w700, height: 1) ??
        TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          height: 1,
        );
    // Grow with the user's text size instead of shrinking the seconds back
    // down with a FittedBox. The ring stops growing at 2x to stay compact.
    final double textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final double growth = (textScale - 1).clamp(0.0, 1.0);
    final double diameter = size * (1 + growth * 0.5);

    return RepaintBoundary(
      child: Semantics(
        container: true,
        label: semanticsLabel,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: diameter,
          child: TweenAnimationBuilder<Color?>(
            // Softens the jump into the warning tone without changing the
            // declarative color the caller passes in.
            tween: ColorTween(end: color),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOut,
            builder: (BuildContext context, Color? animated, Widget? child) {
              final Color effectiveColor = animated ?? color;
              return CustomPaint(
                painter: CountdownRingPainter(
                  fraction: fraction,
                  color: effectiveColor,
                  trackColor: trackColor,
                  strokeWidth: strokeWidth,
                ),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(strokeWidth + 2),
                    child: Text(
                      '$seconds',
                      maxLines: 1,
                      softWrap: false,
                      style: secondsStyle.copyWith(color: effectiveColor),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Painter behind [CountdownRing].
///
/// Exposed so that repaint behavior can be verified directly in tests.
class CountdownRingPainter extends CustomPainter {
  /// Creates a painter for one frame of the countdown.
  const CountdownRingPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  /// Remaining portion of the current time step, clamped while painting.
  final double fraction;

  /// Arc color.
  final Color color;

  /// Track color.
  final Color trackColor;

  /// Arc stroke width.
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = math.max(
      0.0,
      (math.min(size.width, size.height) - strokeWidth) / 2,
    );
    if (radius <= 0) {
      return;
    }

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawCircle(center, radius, trackPaint);

    final double safeFraction = fraction.isFinite
        ? fraction.clamp(0.0, 1.0).toDouble()
        : 0.0;
    if (safeFraction <= 0) {
      return;
    }

    final Paint progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * safeFraction,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(CountdownRingPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
