import 'package:flutter/material.dart';

/// Tessera's original app mark: a shield outline with a ring and keyhole.
///
/// Everything is painted locally with [CustomPainter]; there are no image
/// assets or network fonts. The mark is decorative, so semantics are excluded.
class AppLogo extends StatelessWidget {
  /// Creates the app mark.
  const AppLogo({this.size = 56, super.key});

  /// Width and height of the mark in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return RepaintBoundary(
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: AppLogoPainter(
              startColor: scheme.primary,
              endColor: scheme.secondary,
              cutoutColor: scheme.surface,
              accentColor: scheme.tertiary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the shield, gradient, ring and keyhole used by [AppLogo].
class AppLogoPainter extends CustomPainter {
  /// Creates a logo painter.
  const AppLogoPainter({
    required this.startColor,
    required this.endColor,
    required this.cutoutColor,
    required this.accentColor,
  });

  /// Top-left gradient color.
  final Color startColor;

  /// Bottom-right gradient color.
  final Color endColor;

  /// Ink used for the ring and keyhole cutout.
  final Color cutoutColor;

  /// Accent used for the small bottom jewel.
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    if (s <= 0) {
      return;
    }
    final Rect bounds = Rect.fromLTWH(s * 0.08, s * 0.06, s * 0.84, s * 0.88);
    final Path shield = _shieldPath(bounds);

    final Paint fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[startColor, endColor],
      ).createShader(bounds)
      ..isAntiAlias = true;
    canvas.drawPath(shield, fill);

    final Paint rim = Paint()
      ..color = cutoutColor.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.025
      ..isAntiAlias = true;
    canvas.drawPath(shield, rim);

    final Offset keyCenter = Offset(
      bounds.center.dx,
      bounds.top + bounds.height * 0.44,
    );
    final Paint cutout = Paint()
      ..color = cutoutColor
      ..isAntiAlias = true;
    final Paint halo = Paint()
      ..color = cutoutColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.028
      ..isAntiAlias = true;
    canvas.drawCircle(keyCenter, bounds.height * 0.24, halo);
    canvas.drawPath(
      _keyholePath(keyCenter, bounds.height * 0.10, bounds.height * 0.20),
      cutout,
    );

    final Paint jewel = Paint()
      ..color = accentColor
      ..isAntiAlias = true;
    canvas.drawCircle(
      Offset(bounds.center.dx, bounds.top + bounds.height * 0.76),
      s * 0.022,
      jewel,
    );
  }

  @override
  bool shouldRepaint(AppLogoPainter oldDelegate) {
    return oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor ||
        oldDelegate.cutoutColor != cutoutColor ||
        oldDelegate.accentColor != accentColor;
  }
}

/// Draws a keyhole made of a round head and a tapered stem.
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

/// Builds a heraldic shield that fills [bounds].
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
