/// Tessera — original app icon and splash asset generator.
///
/// The identity is one geometric mark: a 300° teal ring with round caps, an
/// ivory shield carrying a keyhole cut-out, and a small teal accent dot that
/// sits in the ring's opening. It reads as an authenticator (vault + rotating
/// code cycle) without borrowing any platform or vendor iconography.
///
/// Rendering is pure Dart: every pixel is evaluated with polar/analytic shape
/// math and 5x5 supersampling, which yields smooth arc, shield and keyhole
/// edges without native tooling.
///
/// Outputs (all RGBA/RGB PNGs, no metadata, deterministic):
///   assets/icon/app_icon.png                 1024  full icon, navy vignette
///   assets/icon/app_icon_foreground.png      1024  adaptive foreground, alpha
///   assets/icon/app_icon_monochrome.png      1024  themed icon, white on alpha
///   assets/icon/splash_logo.png              1024  launch-screen mark, alpha
///   android/app/src/main/res/drawable-*dpi/ic_launcher_monochrome.png
///
/// Usage, from the project root:
///   dart run tool/generate_icon.dart
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

// ---------------------------------------------------------------------------
// Brand palette
// ---------------------------------------------------------------------------

/// Deep navy canvas (#0A1A2A), the icon's base fill.
const _Rgb _navyBase = _Rgb(10, 26, 42);

/// Faintly lifted navy at the centre of the radial vignette.
const _Rgb _navyCore = _Rgb(17, 37, 56);

/// Falloff navy at the canvas corners.
const _Rgb _navyEdge = _Rgb(5, 16, 28);

/// Primary accent (#2DD4BF).
const _Rgb _teal = _Rgb(45, 212, 191);

/// Warm off-white (#F4F7F5) used for the shield.
const _Rgb _ivory = _Rgb(244, 247, 245);

/// Tint used by Android 13 themed icons: alpha only, RGB is ignored.
const _Rgb _white = _Rgb(255, 255, 255);

// ---------------------------------------------------------------------------
// Geometry, authored on a 1024-unit square; x offsets are relative to the
// centre while y values are absolute canvas coordinates.
// ---------------------------------------------------------------------------

const int _canvas = 1024;
const double _cy = 512;

/// Radius of the ring's centre line and its stroke width.
const double _ringRadius = 322;
const double _ringStroke = 66;

/// The arc opens for 60° around this direction (screen space, y down), i.e.
/// the visible sweep is 300°. 315° points up and to the right.
const double _gapCenterDeg = 315;
const double _gapHalfDeg = 30;

/// Accent dot sitting in the middle of the ring's opening.
const double _dotRadius = 34;

/// Shield silhouette: rounded shoulders, straight sides, tapered point.
const double _shieldTopY = 306;
const double _shieldTaperY = 520;
const double _shieldTipY = 706;
const double _shieldHalfWidth = 148;
const double _shieldCorner = 58;

/// Keyhole cut-out: circle plus a widening slot.
const double _keyholeCircleY = 446;
const double _keyholeCircleRadius = 64;
const double _keyholeSlotBottomY = 606;
const double _keyholeSlotTopHalf = 21;
const double _keyholeSlotBottomHalf = 43;

/// Samples per axis; 5x5 gives 25 coverage levels per pixel.
const int _samplesPerAxis = 5;

/// Pre-normalised polar direction of the arc gap.
final double _gapDirX = math.cos(_gapCenterDeg * math.pi / 180);
final double _gapDirY = math.sin(_gapCenterDeg * math.pi / 180);
final double _cosHalfGap = math.cos(_gapHalfDeg * math.pi / 180);

/// Rounded cap centres, at the two ends of the arc.
final double _capStartX =
    _ringRadius * math.cos((_gapCenterDeg - _gapHalfDeg) * math.pi / 180);
final double _capStartY =
    _ringRadius * math.sin((_gapCenterDeg - _gapHalfDeg) * math.pi / 180);
final double _capEndX =
    _ringRadius * math.cos((_gapCenterDeg + _gapHalfDeg) * math.pi / 180);
final double _capEndY =
    _ringRadius * math.sin((_gapCenterDeg + _gapHalfDeg) * math.pi / 180);

/// Accent dot centre, on the ring's centre line, inside the gap.
final double _dotX = _ringRadius * _gapDirX;
final double _dotY = _ringRadius * _gapDirY;

// ---------------------------------------------------------------------------
// Asset specifications
// ---------------------------------------------------------------------------

/// A single PNG to produce.
class _Asset {
  const _Asset({
    required this.path,
    required this.size,
    required this.scale,
    required this.withBackground,
    required this.monochrome,
    required this.channels,
  });

  /// Absolute output path.
  final String path;

  /// Square edge length in pixels.
  final int size;

  /// Mark scale relative to the 1024-unit design canvas.
  final double scale;

  /// Whether to paint the navy vignette behind the mark.
  final bool withBackground;

  /// Whether every ink element is white (themed icon).
  final bool monochrome;

  /// 3 for fully opaque icons, 4 for transparent marks.
  final int channels;
}

/// Monochrome adaptive-icon bitmaps: 108dp at each density (same grid as the
/// foreground that flutter_launcher_icons writes).
const Map<String, int> _monochromeMipmaps = <String, int>{
  'drawable-mdpi': 108,
  'drawable-hdpi': 162,
  'drawable-xhdpi': 216,
  'drawable-xxhdpi': 324,
  'drawable-xxxhdpi': 432,
};

void main() {
  final String root = _projectRoot();
  final String iconDir = '$root/assets/icon';
  final String resDir = '$root/android/app/src/main/res';

  final List<_Asset> assets = <_Asset>[
    _Asset(
      path: '$iconDir/app_icon.png',
      size: 1024,
      scale: 1,
      withBackground: true,
      monochrome: false,
      channels: 3,
    ),
    _Asset(
      path: '$iconDir/app_icon_foreground.png',
      size: 1024,
      scale: 0.90,
      withBackground: false,
      monochrome: false,
      channels: 4,
    ),
    _Asset(
      path: '$iconDir/app_icon_monochrome.png',
      size: 1024,
      scale: 0.90,
      withBackground: false,
      monochrome: true,
      channels: 4,
    ),
    _Asset(
      path: '$iconDir/splash_logo.png',
      size: 1024,
      scale: 0.90,
      withBackground: false,
      monochrome: false,
      channels: 4,
    ),
    for (final MapEntry<String, int> entry in _monochromeMipmaps.entries)
      _Asset(
        path: '$resDir/${entry.key}/ic_launcher_monochrome.png',
        size: entry.value,
        scale: 0.90,
        withBackground: false,
        monochrome: true,
        channels: 4,
      ),
  ];

  final Stopwatch watch = Stopwatch()..start();
  stdout.writeln('Rendering Tessera assets from 1024-unit design space...');

  for (final _Asset asset in assets) {
    final Uint8List pixels = _renderMark(asset);
    _writePng(asset, pixels, root);
  }

  watch.stop();
  stdout.writeln('Done in ${watch.elapsedMilliseconds} ms.');
}

/// Draws one asset into a tightly packed RGB or RGBA byte buffer.
///
/// Each pixel averages [_samplesPerAxis]^2 samples. Samples only need a
/// boolean "which region", so flat brand colours are resolved per pixel by
/// counting samples; the vignette is evaluated once per pixel, where its
/// gradient is locally constant.
Uint8List _renderMark(_Asset asset) {
  final int size = asset.size;
  final int channels = asset.channels;
  final Uint8List out = Uint8List(size * size * channels);

  final double pixelToDesign =
      _canvas / (size * asset.scale); // pixels -> design units
  final double center = size / 2;
  const int totalSamples = _samplesPerAxis * _samplesPerAxis;
  const double invTotal = 1 / totalSamples;
  const double sampleStep = 1 / _samplesPerAxis;

  final _Rgb ringColor = asset.monochrome ? _white : _teal;
  final _Rgb shieldColor = asset.monochrome ? _white : _ivory;
  final _Rgb dotColor = asset.monochrome ? _white : _teal;

  for (int py = 0; py < size; py++) {
    for (int px = 0; px < size; px++) {
      int ring = 0;
      int shield = 0;
      int dot = 0;

      for (int sy = 0; sy < _samplesPerAxis; sy++) {
        final double dy =
            (py + (sy + 0.5) * sampleStep - center) * pixelToDesign;
        for (int sx = 0; sx < _samplesPerAxis; sx++) {
          final double dx =
              (px + (sx + 0.5) * sampleStep - center) * pixelToDesign;

          if (_insideShield(dx, dy)) {
            // The keyhole is punched out of the shield.
            if (!_insideKeyhole(dx, dy)) {
              shield++;
            }
          } else if (_insideRing(dx, dy)) {
            ring++;
          } else if (_insideDot(dx, dy)) {
            dot++;
          }
        }
      }

      final int index = (py * size + px) * channels;

      if (asset.withBackground) {
        final double bdx = px + 0.5 - center;
        final double bdy = py + 0.5 - center;
        final _Rgb bg = _vignetteAt(
          math.sqrt(bdx * bdx + bdy * bdy) / (center * math.sqrt2),
        );
        final int ink = ring + shield + dot;
        final int plain = totalSamples - ink;
        final double r =
            (bg.r * plain +
                ringColor.r * ring +
                shieldColor.r * shield +
                dotColor.r * dot) *
            invTotal;
        final double g =
            (bg.g * plain +
                ringColor.g * ring +
                shieldColor.g * shield +
                dotColor.g * dot) *
            invTotal;
        final double b =
            (bg.b * plain +
                ringColor.b * ring +
                shieldColor.b * shield +
                dotColor.b * dot) *
            invTotal;
        out[index] = _channel(r);
        out[index + 1] = _channel(g);
        out[index + 2] = _channel(b);
      } else {
        final int ink = ring + shield + dot;
        if (ink == 0) {
          // Leave the buffer's zero-initialised transparent pixel.
          continue;
        }
        out[index] = _channel(
          (ringColor.r * ring + shieldColor.r * shield + dotColor.r * dot) /
              ink,
        );
        out[index + 1] = _channel(
          (ringColor.g * ring + shieldColor.g * shield + dotColor.g * dot) /
              ink,
        );
        out[index + 2] = _channel(
          (ringColor.b * ring + shieldColor.b * shield + dotColor.b * dot) /
              ink,
        );
        out[index + 3] = _channel(255 * ink * invTotal);
      }
    }
  }
  return out;
}

/// True when a design-space point falls on the 300° ring band or its caps.
bool _insideRing(double dx, double dy) {
  final double distance = math.sqrt(dx * dx + dy * dy);
  if ((distance - _ringRadius).abs() <= _ringStroke / 2 && distance > 1e-9) {
    final double ux = dx / distance;
    final double uy = dy / distance;
    if (ux * _gapDirX + uy * _gapDirY <= _cosHalfGap) {
      return true;
    }
  }
  const double capRadius = _ringStroke / 2;
  const double capRadiusSq = capRadius * capRadius;
  final double sx = dx - _capStartX;
  final double sy = dy - _capStartY;
  if (sx * sx + sy * sy <= capRadiusSq) {
    return true;
  }
  final double ex = dx - _capEndX;
  final double ey = dy - _capEndY;
  return ex * ex + ey * ey <= capRadiusSq;
}

/// True when a design-space point falls on the shield.
bool _insideShield(double dx, double dy) {
  final double y = _cy + dy;
  final double halfWidth = dx.abs();

  if (y >= _shieldTopY && y <= _shieldTaperY) {
    const double cornerY = _shieldTopY + _shieldCorner;
    if (y < cornerY) {
      final double cornerDy = cornerY - y;
      final double inset =
          _shieldCorner -
          math.sqrt(
            math.max(0, _shieldCorner * _shieldCorner - cornerDy * cornerDy),
          );
      return halfWidth <= _shieldHalfWidth - inset;
    }
    return halfWidth <= _shieldHalfWidth;
  }

  if (y > _shieldTaperY && y <= _shieldTipY) {
    final double t = (y - _shieldTaperY) / (_shieldTipY - _shieldTaperY);
    final double taper = 1 - math.pow(t, 1.8).toDouble();
    return halfWidth <= _shieldHalfWidth * taper;
  }

  return false;
}

/// True when a design-space point falls inside the punched keyhole.
bool _insideKeyhole(double dx, double dy) {
  final double y = _cy + dy;
  final double circleDy = y - _keyholeCircleY;
  if (dx * dx + circleDy * circleDy <=
      _keyholeCircleRadius * _keyholeCircleRadius) {
    return true;
  }

  if (y >= _keyholeCircleY && y <= _keyholeSlotBottomY) {
    final double t =
        (y - _keyholeCircleY) / (_keyholeSlotBottomY - _keyholeCircleY);
    final double halfWidth =
        _keyholeSlotTopHalf +
        (_keyholeSlotBottomHalf - _keyholeSlotTopHalf) * t;
    return dx.abs() <= halfWidth;
  }

  return false;
}

/// True when a design-space point falls on the accent dot.
bool _insideDot(double dx, double dy) {
  final double x = dx - _dotX;
  final double y = dy - _dotY;
  return x * x + y * y <= _dotRadius * _dotRadius;
}

/// Subtle radial vignette: lifted navy in the middle, deepening to the edges,
/// passing exactly through #0A1A2A at the knee.
_Rgb _vignetteAt(double t) {
  const double knee = 0.55;
  final double clamped = t.clamp(0.0, 1.0).toDouble();
  if (clamped <= knee) {
    return _mix(_navyCore, _navyBase, _smoothstep(clamped / knee));
  }
  return _mix(_navyBase, _navyEdge, _smoothstep((clamped - knee) / (1 - knee)));
}

_Rgb _mix(_Rgb a, _Rgb b, double t) => _Rgb(
  (a.r + (b.r - a.r) * t).round(),
  (a.g + (b.g - a.g) * t).round(),
  (a.b + (b.b - a.b) * t).round(),
);

double _smoothstep(double x) =>
    (x * x * (3 - 2 * x)).clamp(0.0, 1.0).toDouble();

int _channel(double value) => value.round().clamp(0, 255);

/// Encodes one rendered buffer and writes it to disk.
void _writePng(_Asset asset, Uint8List pixels, String root) {
  final img.Image image = img.Image.fromBytes(
    width: asset.size,
    height: asset.size,
    bytes: pixels.buffer,
    numChannels: asset.channels,
    order: asset.channels == 4 ? img.ChannelOrder.rgba : img.ChannelOrder.rgb,
  );
  final Uint8List png = img.encodePng(image, level: 6);
  final File file = File(asset.path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(png);
  final String shown = asset.path.startsWith(root)
      ? asset.path.substring(root.length + 1)
      : asset.path;
  stdout.writeln(
    '  $shown  ${asset.size}x${asset.size}  '
    '${png.length} bytes',
  );
}

/// Resolves the project root from the script location, falling back to the
/// current directory when the script was compiled to a kernel snapshot.
String _projectRoot() {
  final Uri script = Platform.script;
  if (script.scheme == 'file') {
    final File scriptFile = File.fromUri(script);
    final String parent = scriptFile.parent.path;
    if (parent.split(Platform.pathSeparator).last == 'tool') {
      return scriptFile.parent.parent.path;
    }
  }
  return Directory.current.path;
}

/// A plain 8-bit sRGB triple.
class _Rgb {
  const _Rgb(this.r, this.g, this.b);

  final int r;
  final int g;
  final int b;
}
