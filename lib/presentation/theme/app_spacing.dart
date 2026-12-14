/// Shared spacing scale used by every screen and card.
///
/// Values are multiples of four so that vertical rhythm stays consistent
/// between the list, the grid, and the detail sheets.
abstract final class AppSpacing {
  /// 4 logical pixels.
  static const double xxs = 4;

  /// 8 logical pixels.
  static const double xs = 8;

  /// 12 logical pixels.
  static const double sm = 12;

  /// 16 logical pixels: the default page inset.
  static const double md = 16;

  /// 20 logical pixels.
  static const double lg = 20;

  /// 24 logical pixels: roomier section separation.
  static const double xl = 24;

  /// 32 logical pixels: empty-state breathing room.
  static const double xxl = 32;
}
