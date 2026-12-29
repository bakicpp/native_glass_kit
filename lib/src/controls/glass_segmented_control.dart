import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/glass_icon.dart';
import '../core/glass_support.dart';
import '../core/messages.g.dart';
import '../fallback/palette.dart';
import 'native_control.dart';

/// One choice of a [GlassSegmentedControl]. With an [icon], [label] is only
/// read by screen readers.
@immutable
class GlassSegment {
  const GlassSegment(
    this.label, {
    this.icon,
    this.selectedIcon,
    this.detail,
    this.dotColor,
  }) : assert(
         icon == null || (detail == null && dotColor == null),
         'An icon takes the place of the texts.',
       );

  final String label;
  final GlassIcon? icon;

  /// Shown while the segment is selected. Defaults to [icon].
  final GlassIcon? selectedIcon;

  /// A second text after [label], such as a count.
  final String? detail;

  /// Puts a dot of this color before [label], such as for something live.
  final Color? dotColor;

  String get _spoken => detail == null ? label : '$label $detail';
}

/// The look of a [GlassSegmentedControl]. What is null stays as iOS has it.
@immutable
class GlassSegmentStyle {
  const GlassSegmentStyle({
    this.textStyle,
    this.selectedTextStyle,
    this.detailStyle,
    this.trackColor,
    this.selectedColor,
    this.height = 36,
    this.padding = EdgeInsets.zero,
  });

  /// Of the labels, in any font of the app.
  final TextStyle? textStyle;

  /// Goes over [textStyle] for the selected segment.
  final TextStyle? selectedTextStyle;

  /// Goes over the style of the label for [GlassSegment.detail].
  final TextStyle? detailStyle;

  /// Behind the segments. Transparent shows what the control sits on, such as
  /// a `LiquidGlass`.
  final Color? trackColor;

  /// Behind the selected segment.
  final Color? selectedColor;

  final double height;

  /// Room between the edge of the track and the segments. iOS adds some two
  /// points of its own.
  final EdgeInsets padding;
}

/// A row of choices: `UISegmentedControl` on iOS 26 and later. As wide as it
/// can be.
class GlassSegmentedControl extends StatelessWidget {
  const GlassSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedIndex,
    required this.onChanged,
    this.style = const GlassSegmentStyle(),
    this.native,
  }) : assert(segments.length > 1);

  final List<GlassSegment> segments;
  final int selectedIndex;

  /// Null disables the control.
  final ValueChanged<int>? onChanged;

  final GlassSegmentStyle style;

  /// False always draws the Flutter fallback.
  final bool? native;

  @override
  Widget build(BuildContext context) {
    final isNative = (native ?? true) && GlassSupport.isNative;
    return SizedBox(
      height: style.height,
      child: isNative ? _NativeSegments(this) : _FlutterSegments(this),
    );
  }

  _SegmentLabel _label(BuildContext context, int i, {required bool selected}) {
    final base = GlassPalette.of(context)
        .text(14, weight: selected ? FontWeight.w600 : FontWeight.w500)
        .merge(style.textStyle)
        .merge(selected ? style.selectedTextStyle : null);
    final segment = segments[i];
    return _SegmentLabel(
      text: segment.label,
      detail: segment.detail,
      dotColor: segment.dotColor,
      style: base,
      detailStyle: base.merge(style.detailStyle),
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
    );
  }
}

class _NativeSegments extends StatefulWidget {
  const _NativeSegments(this.control);

  final GlassSegmentedControl control;

  @override
  State<_NativeSegments> createState() => _NativeSegmentsState();
}

class _NativeSegmentsState extends State<_NativeSegments> {
  /// Goes up when a font has been loaded: the pictures drawn before that have
  /// another font in them.
  int _fonts = 0;

  void _onFonts() => setState(() => _fonts++);

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_onFonts);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_onFonts);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final control = widget.control;
    final style = control.style;
    final segments = control.segments;
    final track = style.trackColor;
    final content = Padding(
      padding: style.padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = math.max(
            1.0,
            constraints.maxWidth / segments.length - 12,
          );
          final ratio = MediaQuery.devicePixelRatioOf(context);
          // UIKit has one font for all, so other texts go there as pictures.
          GlassIcon? picture(int i, {required bool selected}) {
            final segment = segments[i];
            if (segment.icon != null) {
              return selected ? segment.selectedIcon : segment.icon;
            }
            final isPlain =
                style.textStyle == null &&
                style.selectedTextStyle == null &&
                segment.detail == null &&
                segment.dotColor == null;
            if (isPlain) return null;
            return _LabelIcon(
              control._label(context, i, selected: selected),
              maxWidth: maxWidth,
              ratio: ratio,
              fonts: _fonts,
            );
          }

          return NativeControl(
            takesHorizontalDrags: true,
            iconSize: 20,
            events: NativeControlEvents(onSelected: control.onChanged),
            describe: (icons) => GlassSegmentedData(
              segments: [
                for (final (i, segment) in segments.indexed)
                  GlassSegmentData(
                    label: segment._spoken,
                    icon: icons[picture(i, selected: false)],
                    selectedIcon: icons[picture(i, selected: true)],
                  ),
              ],
              selectedIndex: control.selectedIndex,
              enabled: control.onChanged != null,
              showsTrack: track == null,
              selectedColor: style.selectedColor?.toARGB32(),
            ),
          );
        },
      ),
    );
    if (track == null) return content;
    return DecoratedBox(
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: track),
      child: content,
    );
  }
}

/// The texts and the dot of one segment, the same for both ways to draw them.
@immutable
class _SegmentLabel {
  const _SegmentLabel({
    required this.text,
    required this.detail,
    required this.dotColor,
    required this.style,
    required this.detailStyle,
    required this.scaler,
    required this.direction,
  });

  final String text;
  final String? detail;
  final Color? dotColor;
  final TextStyle style;
  final TextStyle detailStyle;
  final TextScaler scaler;
  final TextDirection direction;

  double get _em => scaler.scale(style.fontSize!);
  double get dotSize => _em * 7 / 15;
  double get gap => _em * 6 / 15;

  Object get _key =>
      (text, detail, dotColor, style, detailStyle, scaler, direction);

  @override
  bool operator ==(Object other) =>
      other is _SegmentLabel && other._key == _key;

  @override
  int get hashCode => _key.hashCode;

  Widget toWidget() => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: gap,
      children: [
        if (dotColor != null)
          DecoratedBox(
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            child: SizedBox.square(dimension: dotSize),
          ),
        Text(text, maxLines: 1, style: style),
        if (detail != null) Text(detail!, maxLines: 1, style: detailStyle),
      ],
    ),
  );

  Future<ui.Image> draw({
    required double maxWidth,
    required double ratio,
  }) async {
    TextPainter layOut(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();

    final label = layOut(text, style);
    final second = detail == null ? null : layOut(detail!, detailStyle);
    final height = math.max(label.height, second?.height ?? 0);
    final parts = <(double, void Function(Canvas, double))>[
      if (dotColor != null)
        (
          dotSize,
          (canvas, x) => canvas.drawCircle(
            Offset(x + dotSize / 2, height / 2),
            dotSize / 2,
            Paint()..color = dotColor!,
          ),
        ),
      for (final painter in [label, ?second])
        (
          painter.width,
          (canvas, x) =>
              painter.paint(canvas, Offset(x, (height - painter.height) / 2)),
        ),
    ];
    final width =
        parts.fold(0.0, (sum, part) => sum + part.$1) +
        gap * (parts.length - 1);
    final scale = ratio * math.min(1, maxWidth / math.max(1, width));

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    var x = 0.0;
    for (final (width, paint)
        in direction == TextDirection.rtl ? parts.reversed : parts) {
      paint(canvas, x);
      x += width + gap;
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      math.max(1, (width * scale).ceil()),
      math.max(1, (height * scale).ceil()),
    );
    picture.dispose();
    label.dispose();
    second?.dispose();
    return image;
  }
}

/// A label as a picture for UIKit. As wide as its text, unlike other icons.
class _LabelIcon extends GlassIcon {
  const _LabelIcon(
    this.label, {
    required this.maxWidth,
    required this.ratio,
    required this.fonts,
  }) : super.raster(_unused, isTemplate: false);

  final _SegmentLabel label;
  final double maxWidth;
  final double ratio;
  final int fonts;

  static Future<ui.Image> _unused(int _) => throw UnimplementedError();

  @override
  GlassIconRasterizer get rasterizer =>
      (_) => label.draw(maxWidth: maxWidth, ratio: ratio);

  @override
  bool operator ==(Object other) =>
      other is _LabelIcon &&
      other.label == label &&
      other.maxWidth == maxWidth &&
      other.ratio == ratio &&
      other.fonts == fonts;

  @override
  int get hashCode => Object.hash(label, maxWidth, ratio, fonts);
}

class _FlutterSegments extends StatelessWidget {
  const _FlutterSegments(this.control);

  final GlassSegmentedControl control;

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    final segments = control.segments;
    final onChanged = control.onChanged;
    return Opacity(
      opacity: onChanged == null ? 0.4 : 1,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          color: control.style.trackColor ?? palette.track,
        ),
        child: Padding(
          padding: const EdgeInsets.all(3) + control.style.padding,
          child: Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional(
                  -1 + 2 * control.selectedIndex / (segments.length - 1),
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / segments.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color:
                          control.style.selectedColor ??
                          const Color(
                            0xFFFFFFFF,
                          ).withValues(alpha: palette.isDark ? 0.25 : 0.95),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, segment) in segments.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        inMutuallyExclusiveGroup: true,
                        selected: i == control.selectedIndex,
                        label: segment._spoken,
                        excludeSemantics: true,
                        onTap: onChanged == null ? null : () => onChanged(i),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onChanged == null ? null : () => onChanged(i),
                          child: Center(
                            child: segment.icon == null
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: control
                                        ._label(
                                          context,
                                          i,
                                          selected: i == control.selectedIndex,
                                        )
                                        .toWidget(),
                                  )
                                : GlassIconView(
                                    i == control.selectedIndex
                                        ? segment.selectedIcon ?? segment.icon!
                                        : segment.icon!,
                                    size: 20,
                                    color: palette.label,
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
