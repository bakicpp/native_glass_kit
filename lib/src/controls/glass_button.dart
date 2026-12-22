import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/glass_theme.dart';
import '../fallback/palette.dart';
import '../surface/glass_shape.dart';
import '../surface/liquid_glass.dart';

/// A button of Liquid Glass.
///
/// Its content is a Flutter widget, so it takes any icon or text. [child]
/// gets a fitting [IconTheme] and [DefaultTextStyle]. Put neighbouring buttons
/// in a [GlassGroup] to let them merge.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.onPressed,
    this.prominent = false,
    this.tint,
    this.style = GlassStyle.regular,
    this.shape = const GlassShape.capsule(),
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    this.isInteractive = true,
    this.native,
    required this.child,
  }) : _side = null,
       semanticLabel = null;

  /// A round button for one icon.
  const GlassButton.icon({
    super.key,
    required this.onPressed,
    required String this.semanticLabel,
    this.prominent = false,
    this.tint,
    this.style = GlassStyle.regular,
    this.shape = const GlassShape.capsule(),
    double size = 44,
    this.isInteractive = true,
    this.native,
    required Widget icon,
  }) : _side = size,
       padding = EdgeInsets.zero,
       child = icon;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Fills the button with [GlassTheme.accent], for the main action.
  final bool prominent;

  /// Colors the glass. Wins over [prominent].
  final Color? tint;
  final GlassStyle style;
  final GlassShape shape;
  final EdgeInsetsGeometry padding;

  /// See [LiquidGlass.isInteractive]. A button without it still dims its
  /// content under the finger.
  final bool isInteractive;

  /// False always draws the Flutter fallback.
  final bool? native;

  /// What a screen reader says for an icon.
  final String? semanticLabel;
  final Widget child;
  final double? _side;

  @override
  Widget build(BuildContext context) {
    final fill = tint ?? (prominent ? GlassPalette.of(context).accent : null);
    return _Pressable(
      enabled: onPressed != null,
      builder: (isPressed) => LiquidGlass(
        shape: shape,
        style: style,
        tint: onPressed == null ? fill?.withValues(alpha: 0.2) : fill,
        onTap: onPressed,
        isInteractive: isInteractive,
        native: native,
        // Below the glass, to know whether that is light or dark right now.
        child: Builder(
          builder: (context) => AnimatedOpacity(
            opacity: isPressed ? 0.5 : 1,
            duration: const Duration(milliseconds: 120),
            child: _content(context, fill),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Color? fill) {
    final palette = GlassPalette.of(context);
    var color = fill != null && fill.a > 0.5 && onPressed != null
        ? readableOn(fill)
        : palette.label;
    if (onPressed == null) color = palette.disabledLabel;
    final isPlainLabel = switch (child) {
      Text(style: null) => true,
      _ => false,
    };
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: _side ?? 44,
          minHeight: _side ?? 44,
        ),
        child: Padding(
          padding: padding,
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: IconTheme.merge(
              data: IconThemeData(color: color, size: (_side ?? 44) * 0.5),
              child: DefaultTextStyle(
                style: palette.text(
                  17,
                  weight: FontWeight.w500,
                  color: color,
                  isTracked: isPlainLabel,
                ),
                maxLines: 1,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tells whether a finger is on it. UIKit's buttons fade their content then.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.enabled, required this.builder});

  final bool enabled;
  final Widget Function(bool isPressed) builder;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  Offset? _start;

  void _press(Offset? start) {
    if (start != _start) setState(() => _start = start);
  }

  @override
  Widget build(BuildContext context) => Listener(
    // In a group the glass is below this widget, not inside it.
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) => _press(event.position),
    onPointerMove: (event) {
      // The touch became a scroll.
      if (_start case final start?
          when (event.position - start).distance > kTouchSlop) {
        _press(null);
      }
    },
    onPointerUp: (_) => _press(null),
    onPointerCancel: (_) => _press(null),
    child: widget.builder(widget.enabled && _start != null),
  );
}
