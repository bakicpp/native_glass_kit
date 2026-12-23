import 'dart:ui';

import 'package:flutter/widgets.dart';

import '../core/glass_layer.dart';
import '../core/glass_theme.dart';
import '../surface/glass_shape.dart';
import 'palette.dart';

/// Glass drawn by Flutter: a blur, a tint, a sheen and a bright rim.
///
/// This is what `LiquidGlass` shows below iOS 26 and on other platforms. On
/// top of other glass it is a flat fill.
class FrostedGlass extends StatelessWidget {
  const FrostedGlass({
    super.key,
    this.shape = const GlassShape.capsule(),
    this.style = GlassStyle.regular,
    this.tint,
    this.child,
  });

  final GlassShape shape;
  final GlassStyle style;
  final Color? tint;
  final Widget? child;

  /// Whether glass of this [style] is dark at [context].
  ///
  /// Clear glass goes over photos, mostly with white on it. With high contrast
  /// it turns dark in a light theme too, as it does on iOS.
  static bool isDarkAt(BuildContext context, GlassStyle style) =>
      GlassTheme.brightnessOf(context) == Brightness.dark ||
      style == GlassStyle.clear &&
          (MediaQuery.maybeHighContrastOf(context) ?? false);

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkAt(context, style);
    final isOpaque = MediaQuery.maybeHighContrastOf(context) ?? false;
    final isClear = style == GlassStyle.clear;

    final base = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
    var fill = base.withValues(alpha: isClear ? 0.12 : 0.55);
    if (tint != null) fill = Color.alphaBlend(tint!, fill);
    if (isOpaque) fill = Color.alphaBlend(fill, base);

    final border = shape.toBorder();
    final child = this.child == null ? null : GlassLayer(child: this.child!);
    if (GlassLayer.isOnGlass(context)) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          shape: border,
          color: tint ?? GlassPalette.of(context).flatFill,
        ),
        child: child,
      );
    }
    final surface = CustomPaint(
      painter: _GlassPainter(border: border, fill: fill, isDark: isDark),
      child: child,
    );
    return CustomPaint(
      painter: _ShadowPainter(border: border, isDark: isDark),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: border),
        child: isOpaque
            ? surface
            : BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: isClear ? 6 : 20,
                  sigmaY: isClear ? 6 : 20,
                ),
                child: surface,
              ),
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  _GlassPainter({
    required this.border,
    required this.fill,
    required this.isDark,
  });

  final OutlinedBorder border;
  final Color fill;
  final bool isDark;

  static const _white = Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = border.getOuterPath(rect);
    canvas.drawPath(path, Paint()..color = fill);

    LinearGradient light(double strength) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0, 0.5, 1],
      colors: [
        _white.withValues(alpha: strength),
        _white.withValues(alpha: strength * 0.15),
        _white.withValues(alpha: strength * 0.6),
      ],
    );
    canvas.drawPath(
      path,
      Paint()..shader = light(isDark ? 0.08 : 0.20).createShader(rect),
    );
    // Half of the stroke is clipped away, which leaves a 1 px rim.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = light(isDark ? 0.35 : 0.80).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.border != border || old.fill != fill || old.isDark != isDark;
}

/// A soft shadow around the glass only: under it, it would show through.
class _ShadowPainter extends CustomPainter {
  _ShadowPainter({required this.border, required this.isDark});

  final OutlinedBorder border;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(60))
          ..addPath(border.getOuterPath(rect), Offset.zero),
      )
      ..drawPath(
        border.getOuterPath(rect.translate(0, 6)),
        Paint()
          ..color = const Color(
            0xFF000000,
          ).withValues(alpha: isDark ? 0.28 : 0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ShadowPainter old) =>
      old.border != border || old.isDark != isDark;
}
