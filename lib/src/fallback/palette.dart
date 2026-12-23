import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/glass_theme.dart';

/// The iOS system colors that the Flutter-drawn controls use.
class GlassPalette {
  GlassPalette.of(BuildContext context)
    : isDark = GlassTheme.brightnessOf(context) == Brightness.dark,
      _accent = GlassTheme.maybeOf(context)?.accent;

  final bool isDark;
  final Color? _accent;

  Color get label => isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  Color get secondaryLabel => label.withValues(alpha: 0.6);
  Color get disabledLabel =>
      isDark ? const Color(0x4DEBEBF5) : const Color(0x4D3C3C43);
  Color get separator => label.withValues(alpha: 0.12);

  /// Behind flat controls that sit on glass.
  Color get flatFill =>
      const Color(0xFF787880).withValues(alpha: isDark ? 0.32 : 0.16);

  /// A sheet that has turned opaque.
  Color get sheet => isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  Color get track => const Color(0xFF787880).withValues(alpha: 0.28);
  Color get blue => isDark ? const Color(0xFF0091FF) : const Color(0xFF0088FF);
  Color get green => isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);
  Color get red => isDark ? const Color(0xFFFF4245) : const Color(0xFFFF383C);

  /// The accent of the theme, or blue.
  Color get accent => _accent ?? blue;

  /// [isTracked] spaces the letters as UIKit does at this [size]. Leave it out
  /// of a default style: text that sets a size of its own would inherit it.
  TextStyle text(
    double size, {
    FontWeight? weight,
    Color? color,
    bool isTracked = true,
  }) => TextStyle(
    inherit: false,
    fontSize: size,
    fontWeight: weight ?? FontWeight.w400,
    color: color ?? label,
    letterSpacing: isTracked ? _tracking(size) : null,
    textBaseline: TextBaseline.alphabetic,
    decoration: TextDecoration.none,
  );
}

/// UIKit spaces the system font by its size, Flutter doesn't.
double? _tracking(double size) => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS => switch (size) {
    17 => -0.43,
    16 => -0.31,
    15 => -0.23,
    13 => -0.08,
    _ => null,
  },
  _ => null,
};

/// Black or white, whichever reads better on [color].
Color readableOn(Color color) => color.computeLuminance() > 0.5
    ? const Color(0xFF000000)
    : const Color(0xFFFFFFFF);
