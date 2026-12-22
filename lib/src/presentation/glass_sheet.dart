import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/glass_theme.dart';
import '../fallback/palette.dart';
import '../surface/glass_shape.dart';
import '../surface/liquid_glass.dart';

/// Shows a sheet of Liquid Glass with Flutter content.
///
/// The sheet is a Flutter route on a native glass background, not a
/// `UISheetPresentationController`: that would need a second Flutter engine,
/// which can't share your app's state. It is as high as its content, and
/// closes on a downward drag or a tap outside.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool showsGrabber = true,
  bool? native,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _GlassSheetRoute<T>(
      builder: builder,
      isDismissible: isDismissible,
      showsGrabber: showsGrabber,
      native: native,
      theme: GlassTheme.maybeOf(context),
      brightness: GlassTheme.brightnessOf(context),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    ),
  );
}

class _GlassSheetRoute<T> extends PopupRoute<T> {
  _GlassSheetRoute({
    required this.builder,
    required this.isDismissible,
    required this.showsGrabber,
    required this.native,
    required this.theme,
    required this.brightness,
    required this.themes,
  });

  final WidgetBuilder builder;
  final bool isDismissible;
  final bool showsGrabber;
  final bool? native;
  final GlassTheme? theme;
  final Brightness brightness;
  final CapturedThemes themes;

  final GlobalKey _sheetKey = GlobalKey();

  /// After a drag the sheet moves in step with the finger, without a curve.
  bool _followsFinger = false;

  @override
  Color get barrierColor => const Color(0x33000000);

  @override
  bool get barrierDismissible => isDismissible;

  @override
  String get barrierLabel => 'Dismiss';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  void _dragBy(double delta) {
    _followsFinger = true;
    final height = (_sheetKey.currentContext?.size?.height ?? 1) + 8;
    controller!.value -= delta / height;
  }

  void _dragEnd(double velocity) {
    if (!isActive) return;
    if (velocity > 700 || (velocity > -300 && controller!.value < 0.6)) {
      navigator!.pop();
    } else {
      controller!
          .animateTo(1, curve: Curves.easeOutCubic)
          .whenComplete(() => _followsFinger = false);
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    GlassTheme(
      brightness: brightness,
      tint: theme?.tint,
      accent: theme?.accent,
      child: Builder(builder: _buildSheet),
    ),
  );

  Widget _buildSheet(BuildContext context) {
    final palette = GlassPalette.of(context);
    final media = MediaQuery.of(context);
    // On iOS the sheet reaches into the home indicator's space. Android has
    // buttons there.
    final bottom = defaultTargetPlatform == TargetPlatform.iOS
        ? media.viewInsets.bottom
        : media.viewInsets.bottom + media.padding.bottom;
    Widget sheet = LiquidGlass(
      key: _sheetKey,
      shape: GlassShape.rounded(38),
      native: native,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showsGrabber)
              Container(
                width: 36,
                height: 5,
                margin: const EdgeInsets.only(top: 6, bottom: 6),
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: palette.label.withValues(alpha: 0.25),
                ),
              ),
            Flexible(
              child: DefaultTextStyle(
                style: palette.text(17, isTracked: false),
                child: IconTheme.merge(
                  data: IconThemeData(color: palette.label),
                  child: Builder(builder: builder),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (isDismissible) {
      sheet = GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onVerticalDragUpdate: (details) => _dragBy(details.primaryDelta!),
        onVerticalDragEnd: (details) => _dragEnd(details.primaryVelocity ?? 0),
        child: sheet,
      );
    }
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, media.padding.top + 8, 8, bottom + 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            child: sheet,
          ),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (_, child) {
      final curve = animation.status == AnimationStatus.reverse
          ? Curves.easeInCubic
          : Curves.easeOutCubic;
      final shown = _followsFinger
          ? animation.value
          : curve.transform(animation.value);
      return FractionalTranslation(
        translation: Offset(0, 1 - shown),
        child: child,
      );
    },
  );
}
