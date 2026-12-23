import 'package:flutter/widgets.dart';

/// Marks what is on a piece of glass. Glass on glass is drawn flat, as iOS
/// does it: there is nothing left to refract, and the shadow and rim of a
/// second pane only make it look stuck on.
class GlassLayer extends InheritedWidget {
  const GlassLayer({super.key, required super.child});

  static bool isOnGlass(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassLayer>() != null;

  @override
  bool updateShouldNotify(GlassLayer oldWidget) => false;
}
