import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../controls/native_control.dart';
import '../core/glass_support.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import '../fallback/frosted_glass.dart';
import '../fallback/palette.dart';

/// A search field: `UISearchTextField` on interactive glass on iOS 26 and later.
/// As wide as it can be.
class GlassSearchBar extends StatefulWidget {
  const GlassSearchBar({
    super.key,
    this.controller,
    this.placeholder = '',
    this.onChanged,
    this.onSubmitted,
    this.onFocusChanged,
    this.onCancelled,
    this.showsCancelButton = false,
    this.autofocus = false,
    this.accent,
    this.native,
  });

  /// Holds the text, both ways. The native field ignores its selection.
  final TextEditingController? controller;
  final String placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<bool>? onFocusChanged;

  /// Called when the cancel button clears the field.
  final VoidCallback? onCancelled;

  /// Shows a cancel button while the field has the focus.
  final bool showsCancelButton;
  final bool autofocus;
  final Color? accent;

  /// False always draws the Flutter fallback.
  final bool? native;

  @override
  State<GlassSearchBar> createState() => GlassSearchBarState();
}

/// Reach it with a `GlobalKey<GlassSearchBarState>` to move the focus.
class GlassSearchBarState extends State<GlassSearchBar>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  final GlobalKey<NativeControlState> _native = GlobalKey();
  final FocusNode _focusNode = FocusNode(debugLabel: 'GlassSearchBar');
  TextEditingController? _ownController;
  bool _hasFocus = false;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());

  bool get _isNative => (widget.native ?? true) && GlassSupport.isNative;

  /// Being typed in, it has to survive a list that scrolls or shrinks.
  @override
  bool get wantKeepAlive => _hasFocus;

  void focus() => _isNative
      ? _native.currentState?.setFocus(true)
      : _focusNode.requestFocus();

  void unfocus() =>
      _isNative ? _native.currentState?.setFocus(false) : _focusNode.unfocus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onText);
    _focusNode.addListener(() => _setFocused(_focusNode.hasFocus));
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) focus();
      });
    }
  }

  @override
  void didUpdateWidget(GlassSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(_onText);
      _controller.addListener(_onText);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onText);
    _ownController?.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onText() => setState(() {});

  @override
  void didChangeMetrics() => _stayInView();

  /// Scrolls clear of the rising keyboard, as Flutter's own text fields do. A
  /// native field that leaves the viewport loses its focus.
  void _stayInView() {
    if (!_hasFocus || !_isNative) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_hasFocus) return;
      final box = context.findRenderObject()! as RenderBox;
      box.showOnScreen(rect: (Offset.zero & box.size).inflate(20));
    });
  }

  void _setFocused(bool focused) {
    if (focused == _hasFocus) return;
    setState(() => _hasFocus = focused);
    updateKeepAlive();
    _stayInView();
    widget.onFocusChanged?.call(focused);
  }

  void _typed(String text) {
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.onChanged?.call(text);
  }

  void _cancel() {
    _controller.clear();
    unfocus();
    widget.onChanged?.call('');
    widget.onCancelled?.call();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final color = widget.accent ?? GlassTheme.maybeOf(context)?.accent;
    if (!_isNative) {
      return SizedBox(height: 44, child: _flutter(context, color));
    }
    return SizedBox(
      height: 44,
      child: NativeControl(
        key: _native,
        events: NativeControlEvents(
          onTextChanged: _typed,
          onSubmitted: widget.onSubmitted,
          onFocusChanged: _setFocused,
          onCancelled: widget.onCancelled,
        ),
        describe: (_) => GlassSearchBarData(
          text: _controller.text,
          placeholder: widget.placeholder,
          showsCancelButton: widget.showsCancelButton,
          accent: color?.toARGB32(),
        ),
      ),
    );
  }

  Widget _flutter(BuildContext context, Color? color) {
    final palette = GlassPalette.of(context);
    final accent = color ?? palette.accent;
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: GestureDetector(
            onTap: focus,
            child: FrostedGlass(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  spacing: 8,
                  children: [
                    CustomPaint(
                      size: const Size.square(17),
                      painter: _MagnifierPainter(palette.secondaryLabel),
                    ),
                    Expanded(
                      child: Stack(
                        alignment: AlignmentDirectional.centerStart,
                        children: [
                          if (_controller.text.isEmpty)
                            ExcludeSemantics(
                              child: Text(
                                widget.placeholder,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: palette.text(
                                  17,
                                  color: palette.secondaryLabel,
                                ),
                              ),
                            ),
                          Semantics(
                            label: widget.placeholder,
                            child: EditableText(
                              controller: _controller,
                              focusNode: _focusNode,
                              style: palette.text(17),
                              cursorColor: accent,
                              backgroundCursorColor: palette.track,
                              selectionColor: accent.withValues(alpha: 0.3),
                              textInputAction: TextInputAction.search,
                              onChanged: widget.onChanged,
                              onSubmitted: widget.onSubmitted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (widget.showsCancelButton && _hasFocus)
          Semantics(
            button: true,
            label: 'Cancel',
            child: GestureDetector(
              onTap: _cancel,
              child: FrostedGlass(
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(child: Text('✕', style: palette.text(17))),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MagnifierPainter extends CustomPainter {
  _MagnifierPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final radius = size.width * 0.38;
    canvas.drawCircle(Offset(radius + 1, radius + 1), radius, paint);
    canvas.drawLine(
      Offset(radius * 1.75 + 1, radius * 1.75 + 1),
      Offset(size.width - 1, size.height - 1),
      paint,
    );
  }

  @override
  bool shouldRepaint(_MagnifierPainter old) => old.color != color;
}
