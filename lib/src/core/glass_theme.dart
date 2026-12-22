import 'package:flutter/widgets.dart';

/// Defaults for all the glass below it.
///
/// Glass follows the device's light or dark mode. If your app picks its own
/// theme, tell the glass about it once:
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => GlassTheme(
///     brightness: Theme.of(context).brightness,
///     child: child!,
///   ),
/// )
/// ```
class GlassTheme extends InheritedWidget {
  const GlassTheme({
    super.key,
    this.brightness,
    this.tint,
    this.accent,
    required super.child,
  });

  /// Light or dark glass. Null follows the device.
  final Brightness? brightness;

  /// The tint of glass that doesn't set its own.
  final Color? tint;

  /// The color of what is on or selected: switches, sliders, the open tab and
  /// prominent buttons. Null uses the iOS default of each control.
  final Color? accent;

  static GlassTheme? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassTheme>();

  /// The brightness glass should use at [context].
  static Brightness brightnessOf(BuildContext context) =>
      maybeOf(context)?.brightness ??
      MediaQuery.maybePlatformBrightnessOf(context) ??
      Brightness.light;

  @override
  bool updateShouldNotify(GlassTheme oldWidget) =>
      brightness != oldWidget.brightness ||
      tint != oldWidget.tint ||
      accent != oldWidget.accent;
}
