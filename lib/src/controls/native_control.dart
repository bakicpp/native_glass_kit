import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/glass_icon.dart';
import '../core/glass_layer.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import '../core/tap_or_hold_recognizer.dart';
import '../surface/native_surface.dart' show glassHalo;

/// What a control does when the native side reports something.
class NativeControlEvents {
  const NativeControlEvents({
    this.onToggled,
    this.onSlide,
    this.onSelected,
    this.onTextChanged,
    this.onSubmitted,
    this.onFocusChanged,
    this.onCancelled,
  });

  final ValueChanged<bool>? onToggled;
  final void Function(double value, bool isFinal)? onSlide;
  final ValueChanged<int>? onSelected;
  final ValueChanged<String>? onTextChanged;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<bool>? onFocusChanged;
  final VoidCallback? onCancelled;
}

/// A UIKit control the size of its parent.
class NativeControl extends StatefulWidget {
  const NativeControl({
    super.key,
    required this.describe,
    required this.events,
    this.iconSize = 24,
    this.takesHorizontalDrags = false,
  });

  /// Makes the data for the native side, with icons from the given set.
  final GlassControlData Function(GlassIconSet icons) describe;
  final NativeControlEvents events;
  final double iconSize;
  final bool takesHorizontalDrags;

  @override
  State<NativeControl> createState() => NativeControlState();
}

class NativeControlState extends State<NativeControl>
    implements GlassControlFlutterApi {
  GlassControlConfig? _config;
  GlassControlConfig? _sent;
  GlassControlHostApi? _host;
  String? _suffix;
  bool _focusWhenReady = false;

  /// Takes or gives up the keyboard focus.
  void setFocus(bool focused) {
    final host = _host;
    if (host == null) {
      _focusWhenReady = focused;
    } else {
      unawaited(host.setFocus(focused));
    }
  }

  void _attach(int viewId) {
    if (!mounted) return;
    _suffix = '$viewId';
    _host = GlassControlHostApi(messageChannelSuffix: _suffix!);
    GlassControlFlutterApi.setUp(this, messageChannelSuffix: _suffix!);
    _flush(); // The data may have changed while the view was being made.
    if (_focusWhenReady) setFocus(true);
  }

  void _flush() {
    final host = _host;
    final config = _config;
    if (host == null || config == null || config == _sent) return;
    _sent = config;
    unawaited(host.update(config));
  }

  /// The control already shows the new value. If the app doesn't take it over,
  /// the control has to go back to what the app says.
  void _afterChange() {
    _sent = null;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _flush();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void onToggled(bool value) {
    widget.events.onToggled?.call(value);
    _afterChange();
  }

  @override
  void onSlide(double value, bool isFinal) {
    widget.events.onSlide?.call(value, isFinal);
    if (isFinal) _afterChange();
  }

  @override
  void onSelected(int index) {
    widget.events.onSelected?.call(index);
    _afterChange();
  }

  @override
  void onTextChanged(String text) => widget.events.onTextChanged?.call(text);

  @override
  void onSubmitted(String text) => widget.events.onSubmitted?.call(text);

  @override
  void onFocusChanged(bool focused) =>
      widget.events.onFocusChanged?.call(focused);

  @override
  void onCancelled() => widget.events.onCancelled?.call();

  @override
  void dispose() {
    _host = null;
    if (_suffix != null) {
      GlassControlFlutterApi.setUp(null, messageChannelSuffix: _suffix!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icons = GlassIconSet(
      widget.iconSize,
      MediaQuery.devicePixelRatioOf(context),
    );
    final control = widget.describe(icons);
    final ready = icons.ready;
    if (ready == null) {
      _config = GlassControlConfig(
        control: control,
        halo: glassHalo,
        isRtl: Directionality.of(context) == TextDirection.rtl,
        isOnGlass: GlassLayer.isOnGlass(context),
        dark: GlassTheme.brightnessOf(context) == Brightness.dark,
      );
      _flush();
    } else {
      // Keep what is on screen until the new icons are drawn.
      ready.whenComplete(() {
        if (mounted) setState(() {});
      });
    }
    final config = _config;
    if (config == null) return const SizedBox.expand();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -glassHalo,
          top: -glassHalo,
          right: -glassHalo,
          bottom: -glassHalo,
          child: UiKitView(
            viewType: 'native_glass_kit/control',
            layoutDirection: Directionality.of(context),
            creationParams: _sent ??= config,
            creationParamsCodec: GlassControlHostApi.pigeonChannelCodec,
            onPlatformViewCreated: _attach,
            gestureRecognizers: {
              Factory<OneSequenceGestureRecognizer>(
                () => TapOrHoldRecognizer(
                  takesHorizontalDrags: widget.takesHorizontalDrags,
                ),
              ),
            },
          ),
        ),
      ],
    );
  }
}
