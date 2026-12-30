import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/messages.g.dart';
import '../core/tap_or_hold_recognizer.dart';

/// Room around the glass that belongs to the platform view.
///
/// Native glass draws a soft shadow outside its shape. Flutter only lifts what
/// it paints later (a dialog, the next page) above the native view where the
/// two overlap, so a shadow outside the view's bounds would shine through.
/// The shadow of iOS 26 glass fades out about 39 points away.
const double glassHalo = 48;

/// Sends a surface's configuration to its native view.
class NativeSurfaceController implements GlassSurfaceFlutterApi {
  NativeSurfaceController(
    this._data, {
    required this.onShapeTap,
    required this.onShapeAppearance,
    required this.onShapeMoved,
  });

  final ValueChanged<int> onShapeTap;
  final void Function(int shapeId, bool isDark) onShapeAppearance;
  final void Function(int shapeId, GlassMotionData motion) onShapeMoved;
  GlassSurfaceData _data;
  GlassSurfaceData? _sent;
  GlassSurfaceHostApi? _host;
  String? _suffix;

  GlassSurfaceData get data => _data;

  set data(GlassSurfaceData value) {
    _data = value;
    _flush();
  }

  GlassSurfaceData _creationData() => _sent = _data;

  void _attach(int viewId) {
    _suffix = '$viewId';
    _host = GlassSurfaceHostApi(messageChannelSuffix: _suffix!);
    GlassSurfaceFlutterApi.setUp(this, messageChannelSuffix: _suffix!);
    _flush(); // The data may have changed while the view was being made.
  }

  void _flush() {
    final host = _host;
    if (host == null || _data == _sent) return;
    _sent = _data;
    unawaited(host.update(_data));
  }

  @override
  void onTap(int shapeId) => onShapeTap(shapeId);

  @override
  void onAppearanceChanged(int shapeId, bool isDark) =>
      onShapeAppearance(shapeId, isDark);

  @override
  void onMoved(int shapeId, GlassMotionData motion) =>
      onShapeMoved(shapeId, motion);

  void dispose() {
    _host = null;
    if (_suffix != null) {
      GlassSurfaceFlutterApi.setUp(null, messageChannelSuffix: _suffix!);
    }
  }
}

/// The native view behind a surface.
class NativeSurface extends StatelessWidget {
  const NativeSurface({super.key, required this.controller});

  final NativeSurfaceController controller;

  @override
  Widget build(BuildContext context) => _GlassHitTest(
    controller: controller,
    child: ExcludeSemantics(
      child: UiKitView(
        viewType: 'native_glass_kit/surface',
        creationParams: controller._creationData(),
        creationParamsCodec: GlassSurfaceHostApi.pigeonChannelCodec,
        onPlatformViewCreated: controller._attach,
        gestureRecognizers: {
          Factory<OneSequenceGestureRecognizer>(TapOrHoldRecognizer.new),
        },
      ),
    ),
  );
}

/// Lets touches through to the native view only on interactive glass, so the
/// halo and the gaps in a group never take a tap from what is behind them.
class _GlassHitTest extends SingleChildRenderObjectWidget {
  const _GlassHitTest({required this.controller, super.child});

  final NativeSurfaceController controller;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlassHitTest(controller);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGlassHitTest renderObject,
  ) => renderObject.controller = controller;
}

class _RenderGlassHitTest extends RenderProxyBox {
  _RenderGlassHitTest(this.controller);

  NativeSurfaceController controller;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final data = controller.data;
    final isOnGlass = data.shapes.any((shape) {
      if (!shape.interactive) return false;
      final rect = data.fill
          ? (Offset.zero & size).deflate(data.halo)
          : Rect.fromLTWH(shape.left, shape.top, shape.width, shape.height);
      return rect.contains(position);
    });
    return isOnGlass && super.hitTest(result, position: position);
  }
}
