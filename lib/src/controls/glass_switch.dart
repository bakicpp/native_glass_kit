import 'package:flutter/widgets.dart';

import '../core/glass_support.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import '../fallback/palette.dart';
import 'native_control.dart';

/// An on/off switch: `UISwitch` on iOS 26 and later.
class GlassSwitch extends StatelessWidget {
  const GlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.accent,
    this.semanticLabel,
    this.native,
  });

  final bool value;

  /// Null disables the switch.
  final ValueChanged<bool>? onChanged;

  /// The color when on. Defaults to [GlassTheme.accent], then to green.
  final Color? accent;
  final String? semanticLabel;

  /// False always draws the Flutter fallback.
  final bool? native;

  static const Size _size = Size(64, 32);

  @override
  Widget build(BuildContext context) {
    final color = accent ?? GlassTheme.maybeOf(context)?.accent;
    final isNative = (native ?? true) && GlassSupport.isNative;
    return SizedBox.fromSize(
      size: _size,
      child: isNative
          ? NativeControl(
              takesHorizontalDrags: true,
              events: NativeControlEvents(onToggled: onChanged),
              describe: (_) => GlassSwitchData(
                value: value,
                enabled: onChanged != null,
                accent: color?.toARGB32(),
                semanticLabel: semanticLabel,
              ),
            )
          : Semantics(
              container: true,
              label: semanticLabel,
              child: _FlutterSwitch(
                value: value,
                onChanged: onChanged,
                color: color,
              ),
            ),
    );
  }
}

class _FlutterSwitch extends StatelessWidget {
  const _FlutterSwitch({
    required this.value,
    required this.onChanged,
    required this.color,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    const duration = Duration(milliseconds: 200);
    void toggle() => onChanged?.call(!value);
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      onTap: onChanged == null ? null : toggle,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : toggle,
        onHorizontalDragEnd: onChanged == null
            ? null
            : (details) {
                final right = (details.primaryVelocity ?? 0) > 0;
                final isLtr = Directionality.of(context) == TextDirection.ltr;
                if ((right == isLtr) != value) toggle();
              },
        child: Opacity(
          opacity: onChanged == null ? 0.4 : 1,
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              width: 63,
              height: 28,
              padding: const EdgeInsets.all(2),
              alignment: value
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: value ? color ?? palette.green : palette.track,
              ),
              child: Container(
                width: 39,
                height: 24,
                decoration: const ShapeDecoration(
                  shape: StadiumBorder(),
                  color: Color(0xFFFFFFFF),
                  shadows: [
                    BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
