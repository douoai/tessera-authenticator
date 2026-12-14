import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Decorative illustration for empty lists: a shield with a keyhole inside
/// orbiting rings and sparkles.
///
/// Painted entirely in code with theme colors; it carries no semantics because
/// the surrounding empty-state copy conveys the message.
class EmptyStateIllustration extends StatelessWidget {
  /// Creates the illustration.
  const EmptyStateIllustration({this.size = 180, super.key});

  /// Width and height in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return RepaintBoundary(
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: EmptyStateIllustrationPainter(
              primaryColor: scheme.primary,
              fillColor: scheme.primaryContainer,
              accentColor: scheme.secondary,
              surfaceColor: scheme.surface,
              trackColor: scheme.outlineVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the empty-state artwork used by [EmptyStateIllustration].
class EmptyStateIllustrationPainter extends CustomPainter {
  /// Creates an illustration painter.
  const EmptyStateIllustrationPainter({
    required this.primaryColor,
    required this.fillColor,
    required this.accentColor,
    required this.surfaceColor,
    required this.trackColor,
  });

  /// Main teal-like accent.
  final Color primaryColor;

  /// Soft fill behind the shield.
  final Color fillColor;

  /// Secondary (violet-like) accent.
  final Color accentColor;

  /// Page color used to punch the keyhole.
  final Color surfaceColor;

  /// Unfilled orbit color.
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    if (s <= 0) {
      return;
    }
    final Offset center = size.center(Offset.zero);

    canvas.drawCircle(
      center,
      s * 0.46,
      Paint()
        ..color = primaryColor.withValues(alpha: 0.09)
        ..isAntiAlias = true,
    );

    final Paint orbit = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, s * 0.008)
      ..isAntiAlias = true;
    canvas.drawCircle(center, s * 0.41, orbit);

    final Rect arcBounds = Rect.fromCircle(center: center, radius: s * 0.41);
    final Paint accentArc = Paint()
      ..color = primaryColor.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.016
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawArc(arcBounds, -1.35, 1.15, false, accentArc);
    canvas.drawArc(
      arcBounds,
      1.15,
      0.9,
      false,
      Paint()
        ..color = accentColor.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.016
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );

    final Rect shieldBounds = Rect.fromLTWH(
      s * 0.26,
      s * 0.22,
      s * 0.48,
      s * 0.54,
    );
    final Path shield = _shieldPath(shieldBounds);
    canvas.drawPath(
      shield,
      Paint()
        ..color = fillColor
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      shield,
      Paint()
        ..color = primaryColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.012
        ..isAntiAlias = true,
    );

    final Offset headCenter = Offset(
      shieldBounds.center.dx,
      shieldBounds.top + shieldBounds.height * 0.42,
    );
    canvas.drawCircle(
      headCenter,
      shieldBounds.height * 0.26,
      Paint()
        ..color = primaryColor.withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.010
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      _keyholePath(
        headCenter,
        shieldBounds.height * 0.095,
        shieldBounds.height * 0.18,
      ),
      Paint()
        ..color = surfaceColor
        ..isAntiAlias = true,
    );

    _drawSparkle(canvas, Offset(s * 0.78, s * 0.24), s * 0.045, accentColor);
    _drawSparkle(canvas, Offset(s * 0.21, s * 0.66), s * 0.028, primaryColor);
    canvas.drawCircle(
      Offset(s * 0.24, s * 0.30),
      s * 0.012,
      Paint()
        ..color = primaryColor.withValues(alpha: 0.55)
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(EmptyStateIllustrationPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.trackColor != trackColor;
  }
}

void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
  final Path sparkle = Path()
    ..moveTo(center.dx, center.dy - radius)
    ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
    ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
    ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
    ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
    ..close();
  canvas.drawPath(
    sparkle,
    Paint()
      ..color = color
      ..isAntiAlias = true,
  );
}

Path _keyholePath(Offset center, double headRadius, double stemLength) {
  return Path()
    ..addOval(Rect.fromCircle(center: center, radius: headRadius))
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          center.dx - headRadius * 0.55,
          center.dy,
          center.dx + headRadius * 0.55,
          center.dy + stemLength,
        ),
        Radius.circular(headRadius * 0.5),
      ),
    );
}

Path _shieldPath(Rect bounds) {
  final double left = bounds.left;
  final double top = bounds.top;
  final double width = bounds.width;
  final double height = bounds.height;
  return Path()
    ..moveTo(left + width * 0.5, top)
    ..lineTo(left + width * 0.95, top + height * 0.16)
    ..lineTo(left + width * 0.95, top + height * 0.55)
    ..cubicTo(
      left + width * 0.95,
      top + height * 0.78,
      left + width * 0.72,
      top + height * 0.92,
      left + width * 0.5,
      top + height,
    )
    ..cubicTo(
      left + width * 0.28,
      top + height * 0.92,
      left + width * 0.05,
      top + height * 0.78,
      left + width * 0.05,
      top + height * 0.55,
    )
    ..lineTo(left + width * 0.05, top + height * 0.16)
    ..close();
}
