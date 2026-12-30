import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/glass_layer.dart';
import '../core/glass_support.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import 'native_surface.dart';

/// Draws all the [LiquidGlass] below it as one native surface.
///
/// Pieces closer to each other than [spacing] flow together, the way buttons
/// in an iOS toolbar do. A group also costs one native view instead of one
/// per piece, so use it wherever several pieces of glass sit side by side.
///
/// Don't put a scrolling list of glass inside a group: the group has to stay
/// where its pieces are. Put the group inside the list instead.
class GlassGroup extends StatefulWidget {
  const GlassGroup({
    super.key,
    this.spacing = 0,
    this.native,
    required this.child,
  });

  /// How close pieces have to be before they start to merge.
  final double spacing;

  /// False always draws the Flutter fallback. Null and true use native glass
  /// where there is any.
  final bool? native;

  final Widget child;

  @override
  State<GlassGroup> createState() => GlassGroupState();
}

class GlassGroupState extends State<GlassGroup> {
  final Map<int, RenderGlassAnchor> _anchors = {};
  final GlobalKey _areaKey = GlobalKey();
  bool _syncScheduled = false;
  bool? _dark;

  late final NativeSurfaceController _controller = NativeSurfaceController(
    _describe(const []),
    onShapeTap: (id) => _anchors[id]?.onTap?.call(),
    onShapeAppearance: (id, isDark) => _anchors[id]?.onAppearance(isDark),
    onShapeMoved: (id, motion) => _anchors[id]?.motion.value = motion,
  );

  bool get _isNative => (widget.native ?? true) && GlassSupport.isNative;

  GlassSurfaceData _describe(List<GlassShapeData> shapes) => GlassSurfaceData(
    shapes: shapes,
    fill: false,
    halo: glassHalo,
    spacing: widget.spacing,
    dark: _dark,
  );

  void register(RenderGlassAnchor anchor) {
    _anchors[anchor.id] = anchor;
    scheduleSync();
  }

  void unregister(RenderGlassAnchor anchor) {
    _anchors.remove(anchor.id);
    scheduleSync();
  }

  /// Measures the pieces at the end of this frame, when layout is final.
  void scheduleSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (mounted) _sync();
    });
  }

  void _sync() {
    final area = _areaKey.currentContext?.findRenderObject();
    if (area is! RenderBox || !area.hasSize) return;
    _controller.data = _describe([
      for (final anchor in _anchors.values)
        if (anchor.attached && anchor.hasSize) anchor.describe(area),
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dark = GlassTheme.brightnessOf(context) == Brightness.dark;
    scheduleSync();
  }

  @override
  void didUpdateWidget(GlassGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    scheduleSync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // On glass the pieces are flat, and there is nothing to group.
    if (widget.native != true && GlassLayer.isOnGlass(context)) {
      return widget.child;
    }
    if (!_isNative) return GlassGroupScope(group: null, child: widget.child);
    return Stack(
      key: _areaKey,
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        Positioned(
          left: -glassHalo,
          top: -glassHalo,
          right: -glassHalo,
          bottom: -glassHalo,
          child: NativeSurface(controller: _controller),
        ),
        GlassGroupScope(group: this, child: widget.child),
      ],
    );
  }
}

/// Lets [LiquidGlass] find the group it is in. [group] is null where a group
/// uses the fallback, so its glass does too.
class GlassGroupScope extends InheritedWidget {
  const GlassGroupScope({super.key, required this.group, required super.child});

  final GlassGroupState? group;

  static GlassGroupScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassGroupScope>();

  @override
  bool updateShouldNotify(GlassGroupScope oldWidget) =>
      group != oldWidget.group;
}

/// Marks where a piece of glass is, for the group that draws it.
class GlassAnchor extends SingleChildRenderObjectWidget {
  const GlassAnchor({
    super.key,
    required this.group,
    required this.template,
    required this.onTap,
    required this.onAppearance,
    required this.motion,
    super.child,
  });

  final GlassGroupState group;

  /// The glass, without its position.
  final GlassShapeData template;
  final VoidCallback? onTap;
  final ValueChanged<bool> onAppearance;
  final ValueNotifier<GlassMotionData?> motion;

  @override
  RenderGlassAnchor createRenderObject(BuildContext context) =>
      RenderGlassAnchor(group, template, onTap, onAppearance, motion);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassAnchor renderObject,
  ) => renderObject.update(group, template, onTap, onAppearance);
}

class RenderGlassAnchor extends RenderProxyBox {
  RenderGlassAnchor(
    this._group,
    this._template,
    this.onTap,
    this.onAppearance,
    this.motion,
  );

  GlassGroupState _group;
  GlassShapeData _template;
  VoidCallback? onTap;
  ValueChanged<bool> onAppearance;

  /// Lives as long as the glass does.
  final ValueNotifier<GlassMotionData?> motion;

  int get id => _template.id;

  void update(
    GlassGroupState group,
    GlassShapeData template,
    VoidCallback? onTap,
    ValueChanged<bool> onAppearance,
  ) {
    this.onTap = onTap;
    this.onAppearance = onAppearance;
    if (group == _group && template == _template) return;
    if (attached) _group.unregister(this);
    _group = group;
    _template = template;
    if (attached) _group.register(this);
  }

  GlassShapeData describe(RenderBox area) {
    final rect = MatrixUtils.transformRect(
      getTransformTo(area),
      Offset.zero & size,
    ).translate(glassHalo, glassHalo);
    final shape = _template;
    return GlassShapeData(
      id: shape.id,
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      capsule: shape.capsule,
      topLeft: shape.topLeft,
      topRight: shape.topRight,
      bottomLeft: shape.bottomLeft,
      bottomRight: shape.bottomRight,
      style: shape.style,
      interactive: shape.interactive,
      tint: shape.tint,
    );
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _group.register(this);
  }

  @override
  void detach() {
    _group.unregister(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    _group.scheduleSync();
  }
}
