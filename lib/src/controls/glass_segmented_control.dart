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
  const GlassSegment(this.label, {this.icon});

  final String label;
  final GlassIcon? icon;
}

/// A row of choices: `UISegmentedControl` on iOS 26 and later. As wide as it
/// can be.
class GlassSegmentedControl extends StatelessWidget {
  const GlassSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedIndex,
    required this.onChanged,
    this.native,
  }) : assert(segments.length > 1);

  final List<GlassSegment> segments;
  final int selectedIndex;

  /// Null disables the control.
  final ValueChanged<int>? onChanged;

  /// False always draws the Flutter fallback.
  final bool? native;

  @override
  Widget build(BuildContext context) {
    final isNative = (native ?? true) && GlassSupport.isNative;
    return SizedBox(
      height: 36,
      child: isNative
          ? NativeControl(
              takesHorizontalDrags: true,
              iconSize: 20,
              events: NativeControlEvents(onSelected: onChanged),
              describe: (icons) => GlassSegmentedData(
                segments: [
                  for (final segment in segments)
                    GlassSegmentData(
                      label: segment.label,
                      icon: icons[segment.icon],
                    ),
                ],
                selectedIndex: selectedIndex,
                enabled: onChanged != null,
              ),
            )
          : _FlutterSegments(this),
    );
  }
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
          color: palette.track,
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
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
                      color: const Color(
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
                        label: segment.icon == null ? null : segment.label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onChanged == null ? null : () => onChanged(i),
                          child: Center(
                            child: segment.icon == null
                                ? Text(
                                    segment.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: palette.text(
                                      14,
                                      weight: i == control.selectedIndex
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  )
                                : GlassIconView(
                                    segment.icon!,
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
