import 'package:flutter/widgets.dart';

import '../core/glass_support.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import '../fallback/palette.dart';
import 'native_control.dart';

/// A slider: `UISlider` on iOS 26 and later, with a thumb that turns to glass
/// under the finger. As wide as it can be.
class GlassSlider extends StatelessWidget {
  const GlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.accent,
    this.semanticLabel,
    this.native,
  }) : assert(min < max),
       assert(value >= min && value <= max);

  final double value;

  /// Called while the finger moves. Null disables the slider.
  final ValueChanged<double>? onChanged;

  /// Called once, when the finger lifts.
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;

  /// The color of the filled side. Defaults to [GlassTheme.accent].
  final Color? accent;
  final String? semanticLabel;

  /// False always draws the Flutter fallback.
  final bool? native;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? GlassTheme.maybeOf(context)?.accent;
    final isNative = (native ?? true) && GlassSupport.isNative;
    void slide(double value, bool isFinal) {
      final inRange = value.clamp(min, max);
      if (isFinal) {
        onChangeEnd?.call(inRange);
      } else {
        onChanged?.call(inRange);
      }
    }

    return SizedBox(
      height: 44,
      child: isNative
          ? NativeControl(
              takesHorizontalDrags: true,
              events: NativeControlEvents(onSlide: slide),
              describe: (_) => GlassSliderData(
                value: value,
                min: min,
                max: max,
                enabled: onChanged != null,
                accent: color?.toARGB32(),
                semanticLabel: semanticLabel,
              ),
            )
          : Semantics(
              label: semanticLabel,
              child: _FlutterSlider(
                fraction: (value - min) / (max - min),
                onSlide: onChanged == null
                    ? null
                    : (fraction, isFinal) =>
                          slide(min + fraction * (max - min), isFinal),
                color: color,
              ),
            ),
    );
  }
}

class _FlutterSlider extends StatelessWidget {
  const _FlutterSlider({
    required this.fraction,
    required this.onSlide,
    required this.color,
  });

  static const double _thumb = 38;

  final double fraction;
  final void Function(double fraction, bool isFinal)? onSlide;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final slide = onSlide;
    return LayoutBuilder(
      builder: (context, constraints) {
        final travel = constraints.maxWidth - _thumb;
        double at(Offset position) {
          final x = ((position.dx - _thumb / 2) / travel).clamp(0.0, 1.0);
          return isRtl ? 1 - x : x;
        }

        void step(double by) {
          final next = (fraction + by).clamp(0.0, 1.0);
          slide!(next, false);
          slide(next, true);
        }

        return Semantics(
          slider: true,
          enabled: slide != null,
          value: '${(fraction * 100).round()}%',
          increasedValue: '${((fraction + 0.1).clamp(0, 1) * 100).round()}%',
          decreasedValue: '${((fraction - 0.1).clamp(0, 1) * 100).round()}%',
          onIncrease: slide == null ? null : () => step(0.1),
          onDecrease: slide == null ? null : () => step(-0.1),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragStart: slide == null
                ? null
                : (details) => slide(at(details.localPosition), false),
            onHorizontalDragUpdate: slide == null
                ? null
                : (details) => slide(at(details.localPosition), false),
            onHorizontalDragEnd: slide == null
                ? null
                : (details) => slide(at(details.localPosition), true),
            child: Opacity(
              opacity: slide == null ? 0.4 : 1,
              child: Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [
                  Container(
                    height: 6,
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color: palette.track,
                    ),
                  ),
                  Container(
                    height: 6,
                    width: _thumb / 2 + travel * fraction,
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color: color ?? palette.accent,
                    ),
                  ),
                  PositionedDirectional(
                    start: travel * fraction,
                    child: Container(
                      width: _thumb,
                      height: 24,
                      decoration: const ShapeDecoration(
                        shape: StadiumBorder(),
                        color: Color(0xFFFFFFFF),
                        shadows: [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
