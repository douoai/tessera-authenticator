import 'package:flutter/widgets.dart';

/// Corner radii shared by cards, inputs, and pill-shaped controls.
abstract final class AppRadii {
  /// 12 logical pixels: inputs, chips, and small surfaces.
  static const double small = 12;

  /// 16 logical pixels: buttons and inner panels.
  static const double medium = 16;

  /// 20 logical pixels: account cards and dialogs.
  static const double large = 20;

  /// Convenience border radius for [small].
  static const BorderRadius smallRadius = BorderRadius.all(
    Radius.circular(small),
  );

  /// Convenience border radius for [medium].
  static const BorderRadius mediumRadius = BorderRadius.all(
    Radius.circular(medium),
  );

  /// Convenience border radius for [large].
  static const BorderRadius largeRadius = BorderRadius.all(
    Radius.circular(large),
  );
}
