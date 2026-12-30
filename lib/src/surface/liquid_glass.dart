import 'package:flutter/widgets.dart';

import '../core/glass_layer.dart';
import '../core/glass_support.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import '../fallback/frosted_glass.dart';
import 'glass_group.dart';
import 'glass_motion.dart';
import 'glass_shape.dart';
import 'native_surface.dart';

/// A piece of Liquid Glass with any Flutter widget on top.
///
/// On iOS 26 and later this is Apple's own `UIGlassEffect`, refracting the
/// Flutter content behind it. Elsewhere it is a [FrostedGlass].
///
/// ```dart
/// LiquidGlass(
///   onTap: play,
///   child: Padding(padding: EdgeInsets.all(16), child: Text('Play')),
/// )
/// ```
///
/// Glass turns light or dark by itself to stand out from what is behind it.
/// Text and icons in [child] without a color of their own follow along. For
/// other content, `GlassTheme.brightnessOf(context)` below the glass tells
/// which of the two it is now.
///
/// On top of other glass it is a flat fill, as on iOS, where glass can't
/// refract glass. `native: true` draws real glass there too.
///
/// Every piece is a native view of its own. Wrap neighbours in a [GlassGroup]
/// to share one, and avoid native glass on each row of a long list.
class LiquidGlass extends StatefulWidget {
  const LiquidGlass({
    super.key,
    this.shape = const GlassShape.capsule(),
    this.style = GlassStyle.regular,
    this.tint,
    this.onTap,
    this.isInteractive = true,
    this.native,
    this.child,
  });

  final GlassShape shape;
  final GlassStyle style;

  /// Colors the glass. Defaults to [GlassTheme.tint].
  final Color? tint;

  /// Called on a tap anywhere on the glass. [child] itself no longer gets
  /// touches then.
  final VoidCallback? onTap;

  /// Whether glass with an [onTap] lights up, grows and stretches after the
  /// finger, the way iOS buttons do.
  ///
  /// It can stretch some 20 points, over whatever is next to it. Turn this off
  /// for pieces that sit close together, such as a row of choices.
  final bool isInteractive;

  /// False always draws the Flutter fallback. Null and true use native glass
  /// where there is any, and true also does on top of other glass.
  final bool? native;

  final Widget? child;

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass> {
  static int _nextId = 0;
  final int _id = _nextId++;

  NativeSurfaceController? _controller;
  final ValueNotifier<GlassMotionData?> _motion = ValueNotifier(null);

  /// What native glass made of itself. Null while it follows the theme.
  bool? _isDark;
  Brightness? _themeBrightness;

  void _onAppearance(bool isDark) {
    if (mounted && isDark != _isDark) setState(() => _isDark = isDark);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = GlassTheme.brightnessOf(context);
    if (brightness != _themeBrightness) {
      _themeBrightness = brightness;
      _isDark = null; // The glass starts over from the theme, and reports.
    }
  }

  /// Whether iOS handles the touches. If not, they are Flutter's.
  bool get _takesNativeTouches => widget.onTap != null && widget.isInteractive;

  GlassShapeData _describeShape(Color? tint) {
    final radius = widget.shape.radius;
    return GlassShapeData(
      id: _id,
      left: 0,
      top: 0,
      width: 0,
      height: 0,
      capsule: radius == null,
      topLeft: radius?.topLeft.x ?? 0,
      topRight: radius?.topRight.x ?? 0,
      bottomLeft: radius?.bottomLeft.x ?? 0,
      bottomRight: radius?.bottomRight.x ?? 0,
      style: switch (widget.style) {
        GlassStyle.regular => GlassStyleData.regular,
        GlassStyle.clear => GlassStyleData.clear,
      },
      interactive: _takesNativeTouches,
      tint: tint?.toARGB32(),
    );
  }

  Widget _tappable(Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: widget.onTap,
    child: child,
  );

  @override
  void dispose() {
    _controller?.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tint = widget.tint ?? GlassTheme.maybeOf(context)?.tint;
    final scope = GlassGroupScope.maybeOf(context);
    final isNative =
        (widget.native ?? true) &&
        GlassSupport.isNative &&
        (widget.native == true || !GlassLayer.isOnGlass(context)) &&
        (scope == null || scope.group != null);

    Widget content =
        widget.child ??
        const LimitedBox(maxWidth: 0, maxHeight: 0, child: SizedBox.expand());
    final contentIsDark = isNative
        ? _isDark ?? GlassTheme.brightnessOf(context) == Brightness.dark
        : FrostedGlass.isDarkAt(context, widget.style);
    final foreground = contentIsDark
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
    if (isNative) content = GlassLayer(child: content);
    content = GlassTheme(
      brightness: contentIsDark ? Brightness.dark : Brightness.light,
      tint: GlassTheme.maybeOf(context)?.tint,
      accent: GlassTheme.maybeOf(context)?.accent,
      child: IconTheme.merge(
        data: IconThemeData(color: foreground),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: foreground),
          child: content,
        ),
      ),
    );
    if (widget.onTap != null) {
      content = MergeSemantics(
        child: Semantics(
          button: true,
          onTap: widget.onTap,
          child: IgnorePointer(child: content),
        ),
      );
    }

    if (!isNative) {
      final glass = FrostedGlass(
        shape: widget.shape,
        style: widget.style,
        tint: tint,
        child: content,
      );
      return widget.onTap == null ? glass : _tappable(glass);
    }
    if (widget.onTap != null && !_takesNativeTouches) {
      content = _tappable(content);
    }

    if (_takesNativeTouches) {
      content = FollowsGlass(motion: _motion, child: content);
    }

    final group = scope?.group;
    if (group != null) {
      return GlassAnchor(
        group: group,
        template: _describeShape(tint),
        onTap: widget.onTap,
        onAppearance: _onAppearance,
        motion: _motion,
        child: content,
      );
    }

    final data = GlassSurfaceData(
      shapes: [_describeShape(tint)],
      fill: true,
      halo: glassHalo,
      spacing: 0,
      dark: GlassTheme.brightnessOf(context) == Brightness.dark,
    );
    final controller = _controller ??= NativeSurfaceController(
      data,
      onShapeTap: (_) => widget.onTap?.call(),
      onShapeAppearance: (_, isDark) => _onAppearance(isDark),
      onShapeMoved: (_, motion) => _motion.value = motion,
    );
    controller.data = data;

    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        Positioned(
          left: -glassHalo,
          top: -glassHalo,
          right: -glassHalo,
          bottom: -glassHalo,
          child: NativeSurface(controller: controller),
        ),
        content,
      ],
    );
  }
}
