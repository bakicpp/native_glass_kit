import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../controls/glass_button.dart';
import '../core/glass_theme.dart';
import '../fallback/palette.dart';
import '../surface/glass_shape.dart';
import '../surface/liquid_glass.dart';

/// A height at which a sheet comes to rest.
@immutable
class GlassSheetDetent {
  /// As high as the content.
  const GlassSheetDetent.content() : _kind = _Kind.content, _value = 0;

  /// About half the screen.
  const GlassSheetDetent.medium() : _kind = _Kind.fraction, _value = 0.52;

  /// Up to the status bar. The sheet takes the full width here and turns
  /// opaque, as on iOS.
  const GlassSheetDetent.large() : _kind = _Kind.large, _value = 1;

  /// A part of the screen's height, from 0 to 1.
  const GlassSheetDetent.fraction(double fraction)
    : assert(fraction > 0 && fraction <= 1),
      _kind = _Kind.fraction,
      _value = fraction;

  /// A height in points.
  const GlassSheetDetent.height(double height)
    : assert(height > 0),
      _kind = _Kind.height,
      _value = height;

  final _Kind _kind;
  final double _value;

  @override
  bool operator ==(Object other) =>
      other is GlassSheetDetent &&
      other._kind == _kind &&
      other._value == _value;

  @override
  int get hashCode => Object.hash(_kind, _value);
}

enum _Kind { content, fraction, height, large }

/// Shows a sheet of Liquid Glass with Flutter content.
///
/// ```dart
/// showGlassSheet<void>(
///   context: context,
///   header: const GlassSheetHeader(title: Text('Filters')),
///   detents: const [GlassSheetDetent.medium(), GlassSheetDetent.large()],
///   builder: (context) => ListView(children: filters),
/// );
/// ```
///
/// The sheet rests at one of its [detents], from low to high, and opens at
/// [initialDetent] or the lowest. [GlassSheetDetent.content] can only be the
/// lowest. Dragging it down from there, or a tap outside, closes it unless
/// [isDismissible] is false.
///
/// A vertical list without a controller of its own moves with the sheet: it
/// scrolls once the sheet is all the way up, and pulls the sheet down from its
/// top. To pass a controller along, use `PrimaryScrollController.of(context)`.
///
/// Buttons and other glass on the sheet are drawn flat, as iOS does it.
/// Material widgets such as `TextField` and `ListTile` need a
/// `Material(type: MaterialType.transparency)` around them.
///
/// The sheet is a Flutter route on a native glass background, not a
/// `UISheetPresentationController`: that would need a second Flutter engine,
/// which can't share your app's state.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Widget? header,
  List<GlassSheetDetent> detents = const [GlassSheetDetent.content()],
  GlassSheetDetent? initialDetent,
  bool isDismissible = true,
  bool showsGrabber = true,
  bool? native,
}) {
  assert(detents.isNotEmpty);
  assert(
    detents.skip(1).every((detent) => detent._kind != _Kind.content),
    'GlassSheetDetent.content can only be the first detent',
  );
  assert(initialDetent == null || detents.contains(initialDetent));
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _GlassSheetRoute<T>(
      builder: builder,
      header: header,
      detents: detents,
      initialDetent: initialDetent ?? detents.first,
      isDismissible: isDismissible,
      showsGrabber: showsGrabber,
      native: native,
      theme: GlassTheme.maybeOf(context),
      brightness: GlassTheme.brightnessOf(context),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    ),
  );
}

/// The top of a sheet: a title between two round buttons. Give it to
/// [showGlassSheet] as the `header`, where it stays put while content scrolls.
class GlassSheetHeader extends StatelessWidget {
  const GlassSheetHeader({
    super.key,
    this.title,
    this.leading,
    this.trailing,
    this.closeLabel = 'Close',
  });

  final Widget? title;

  /// Defaults to a button that closes the sheet. For none, pass a
  /// `SizedBox.shrink()`.
  final Widget? leading;

  /// Mostly a `GlassButton.icon`, prominent for the main action.
  final Widget? trailing;

  /// What a screen reader says for the close button.
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: SizedBox(
        height: 44,
        child: NavigationToolbar(
          middleSpacing: 12,
          leading: Align(
            widthFactor: 1,
            child:
                leading ??
                GlassButton.icon(
                  semanticLabel: closeLabel,
                  onPressed: () => Navigator.maybePop(context),
                  icon: const _CloseIcon(),
                ),
          ),
          middle: title == null
              ? null
              : Semantics(
                  header: true,
                  child: DefaultTextStyle(
                    style: palette.text(17, weight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: title!,
                  ),
                ),
          trailing: trailing == null
              ? null
              : Align(widthFactor: 1, child: trailing),
        ),
      ),
    );
  }
}

class _CloseIcon extends StatelessWidget {
  const _CloseIcon();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(17),
    painter: _CrossPainter(IconTheme.of(context).color!),
  );
}

class _CrossPainter extends CustomPainter {
  _CrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final box = (Offset.zero & size).deflate(1);
    canvas
      ..drawLine(box.topLeft, box.bottomRight, paint)
      ..drawLine(box.topRight, box.bottomLeft, paint);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => old.color != color;
}

final SpringDescription _spring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 420),
);

class _GlassSheetRoute<T> extends PopupRoute<T> {
  _GlassSheetRoute({
    required this.builder,
    required this.header,
    required this.detents,
    required this.initialDetent,
    required this.isDismissible,
    required this.showsGrabber,
    required this.native,
    required this.theme,
    required this.brightness,
    required this.themes,
  });

  final WidgetBuilder builder;
  final Widget? header;
  final List<GlassSheetDetent> detents;
  final GlassSheetDetent initialDetent;
  final bool isDismissible;
  final bool showsGrabber;
  final bool? native;
  final GlassTheme? theme;
  final Brightness brightness;
  final CapturedThemes themes;

  /// How fast the finger let go, in sheet heights per second.
  double _releaseVelocity = 0;

  @override
  Color get barrierColor => const Color(0x33000000);

  @override
  bool get barrierDismissible => isDismissible;

  @override
  String get barrierLabel => 'Dismiss';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Simulation createSimulation({required bool forward}) => SpringSimulation(
    _spring,
    controller!.value,
    forward ? 1 : 0,
    forward ? 0 : _releaseVelocity,
    snapToEnd: true,
  );

  /// From 0, below the screen, to 1.
  AnimationController get position => controller!;

  void close(double velocity) {
    _releaseVelocity = velocity;
    navigator!.pop();
  }

  void reopen(double velocity) => controller!.animateWith(
    SpringSimulation(_spring, controller!.value, 1, velocity, snapToEnd: true),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    GlassTheme(
      brightness: brightness,
      tint: theme?.tint,
      accent: theme?.accent,
      child: _Sheet(route: this),
    ),
  );
}

class _Sheet extends StatefulWidget {
  const _Sheet({required this.route});

  final _GlassSheetRoute<Object?> route;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with TickerProviderStateMixin {
  static const double _margin = 8;
  static const double _radius = 38;

  final GlobalKey _boxKey = GlobalKey();
  late final _SheetScrollController _scroll = _SheetScrollController(this);

  /// How far the sheet has grown above its lowest detent, in points.
  late final AnimationController _growth = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// How far the finger pulls beyond the last stop, up or, below zero, down.
  late final AnimationController _pull = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// The height at the lowest detent. For [GlassSheetDetent.content] this is
  /// measured.
  double _base = 0;
  double _screen = 0;
  double _keyboard = 0;
  double _top = 0;
  double _bottom = 0;
  bool _scrolls = false;
  BorderRadius _corners = BorderRadius.circular(_radius);

  _GlassSheetRoute<Object?> get _route => widget.route;
  bool get _hugsContent => _route.detents.first._kind == _Kind.content;

  double get _room => math.max(0, _screen - _top - _keyboard);

  double _resolve(GlassSheetDetent detent) => switch (detent._kind) {
    _Kind.content => _base,
    _Kind.large => _room,
    _Kind.fraction => math.min(
      _screen * detent._value,
      math.max(0, _room - _margin),
    ),
    _Kind.height => math.min(detent._value, math.max(0, _room - _margin)),
  };

  /// Every height the sheet can rest at, low to high.
  List<double> get _stops {
    final stops = [
      for (final detent in _route.detents) math.max(_base, _resolve(detent)),
    ]..sort();
    return stops;
  }

  double get _height => math.min(_base + _growth.value, _stops.last);

  /// From 0 to 1 on the way up to [GlassSheetDetent.large].
  double _largeness(double height) {
    if (!_route.detents.any((detent) => detent._kind == _Kind.large)) return 0;
    final large = math.max(_base, _room);
    final below = _stops.lastWhere((stop) => stop < large, orElse: () => large);
    if (below == large) return 1;
    return ((height - below) / (large - below)).clamp(0, 1);
  }

  /// From the top of the resting sheet to the bottom of the screen.
  double get _travel => _height + _keyboard + _bottom + _margin;

  @override
  void initState() {
    super.initState();
    if (_hugsContent || _route.initialDetent != _route.detents.first) {
      // The first frame, still below the screen, tells how high the content is.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _measure();
        final start = math.max(_base, _resolve(_route.initialDetent));
        _growth.value = start - _base;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final media = MediaQuery.of(context);
    _screen = media.size.height;
    _keyboard = media.viewInsets.bottom;
    _top = math.max(media.padding.top, _margin);
    // On iOS the sheet reaches into the home indicator's space. Android has
    // buttons there.
    _bottom = defaultTargetPlatform == TargetPlatform.iOS || _keyboard > 0
        ? 0
        : media.padding.bottom;
    // Screens with a home indicator have round corners, for the sheet to match.
    final isRound =
        defaultTargetPlatform == TargetPlatform.iOS &&
        media.viewPadding.bottom > 0;
    _corners = BorderRadius.vertical(
      top: const Radius.circular(_radius),
      bottom: Radius.circular(isRound ? 54 : _radius),
    );
    if (!_hugsContent) _base = _resolve(_route.detents.first);
  }

  @override
  void dispose() {
    _growth.dispose();
    _pull.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _measure() {
    if (!_hugsContent || _growth.value > 0) return;
    final height = _boxKey.currentContext?.size?.height;
    if (height != null) _base = height;
  }

  void dragStart() {
    _measure();
    _growth.stop();
    _pull.stop();
    // Growth can be more than the keyboard now leaves room for.
    _growth.value = math.max(0, _height - _base);
  }

  /// Whether a finger on a list at its top moves the sheet, not the list.
  bool takesDrag(double delta) => delta > 0
      ? _route.isDismissible || _growth.value > 0
      : _route.position.value < 1 || _height < _stops.last;

  /// Moves the sheet with the finger. Up is below zero.
  void dragBy(double delta) {
    if (!_route.isActive) return;
    final controller = _route.position;
    var up = -delta;
    if (_pull.value * up < 0) {
      // First back from beyond the last stop.
      final back = up.abs() < _pull.value.abs() ? up : -_pull.value;
      _pull.value += back;
      up -= back;
    }
    if (up > 0) {
      final hidden = (1 - controller.value) * _travel;
      final shown = math.min(up, hidden);
      if (shown > 0) controller.value += shown / _travel;
      up -= shown;
      final grown = math.min(up, math.max(0.0, _stops.last - _height));
      if (grown > 0) _growth.value += grown;
      up -= grown;
    } else if (up < 0) {
      final shrunk = math.min(-up, math.max(0.0, _growth.value));
      if (shrunk > 0) _growth.value -= shrunk;
      up += shrunk;
      if (_route.isDismissible && up < 0) {
        controller.value = math.max(0, controller.value + up / _travel);
        up = 0;
      }
    }
    if (up != 0) _pull.value += up;
  }

  /// Lets go of the sheet at [velocity] points per second. Up is below zero.
  void dragEnd(double velocity) {
    if (!_route.isActive) return;
    if (_pull.value != 0) {
      _pull.animateWith(SpringSimulation(_spring, _pull.value, 0, 0));
    }
    final shown = _route.position.value;
    if (_route.isDismissible && (shown < 1 || _growth.value <= 0)) {
      if (velocity > 700 || (velocity > -300 && shown < 0.6)) {
        _route.close(math.min(0, -velocity / _travel));
        return;
      }
    }
    if (shown < 1) {
      _route.reopen(math.max(0, -velocity / _travel));
      return;
    }
    // Where the throw would end, roughly.
    final aim = _height - velocity * 0.15;
    final stop = _stops.reduce(
      (a, b) => (a - aim).abs() <= (b - aim).abs() ? a : b,
    );
    final growth = stop - _base;
    if (growth == _growth.value) return;
    _growth.animateWith(
      SpringSimulation(
        _spring,
        _growth.value,
        growth,
        -velocity,
        snapToEnd: true,
      ),
    );
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis == Axis.vertical && !_scrolls) {
      final scrolls = metrics.maxScrollExtent > metrics.minScrollExtent;
      if (scrolls) setState(() => _scrolls = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    // Only the sheet itself is hit: the rest of the page is empty.
    excludeFromSemantics: true,
    onVerticalDragStart: (_) => dragStart(),
    onVerticalDragUpdate: (details) => dragBy(details.primaryDelta!),
    onVerticalDragEnd: (details) => dragEnd(details.primaryVelocity ?? 0),
    onVerticalDragCancel: () => dragEnd(0),
    child: AnimatedBuilder(
      animation: Listenable.merge([_route.animation, _growth, _pull]),
      builder: _buildSheet,
      child: _content(context),
    ),
  );

  Widget _buildSheet(BuildContext context, Widget? content) {
    // Content sets its own height until the sheet grows beyond it.
    final isLoose = _hugsContent && _growth.value <= 0;
    final room = math.max(0.0, _room - _margin);
    final height = isLoose ? null : math.max(0.0, _height);
    final large = isLoose ? 0.0 : _largeness(height!);
    final margin = lerpDouble(_margin, 0, large)!;
    // A large sheet runs on below the screen, and hides its lower corners.
    final corner = _corners.bottomLeft.y;
    final below = lerpDouble(0, _keyboard + corner, large)!;
    final bottom = lerpDouble(_keyboard + _bottom + _margin, -corner, large)!;

    final hidden = 1 - _route.animation!.value;
    final travel = isLoose ? null : _travel;
    final pull =
        _pull.value.sign * 14 * (1 - math.exp(-_pull.value.abs() / 90));

    final media = MediaQuery.of(context);
    final inset = _keyboard > 0 ? 0.0 : media.padding.bottom;
    final contentInset = _bottom > 0
        ? lerpDouble(0, inset, large)!
        : math.max(0.0, inset - margin);

    final sheet = LiquidGlass(
      shape: GlassShape.corners(_corners),
      native: _route.native,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          if (large > 0)
            Positioned.fill(
              child: _Backing(corners: _corners, opacity: large),
            ),
          Padding(
            padding: EdgeInsets.only(bottom: below),
            child: MediaQuery(
              data: media
                  .removePadding(
                    removeLeft: true,
                    removeTop: true,
                    removeRight: true,
                  )
                  .removeViewInsets(removeBottom: true)
                  .copyWith(
                    padding: EdgeInsets.only(bottom: contentInset),
                    viewPadding: EdgeInsets.only(bottom: contentInset),
                  ),
              child: ClipRRect(
                // Where the glass runs on below, content needs no corners.
                borderRadius: _corners.copyWith(
                  bottomLeft: Radius.circular(math.max(0, corner - below)),
                  bottomRight: Radius.circular(math.max(0, corner - below)),
                ),
                // Clipping native controls costs time.
                clipBehavior: _scrolls ? Clip.antiAlias : Clip.none,
                child: content,
              ),
            ),
          ),
        ],
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: margin,
          right: margin,
          bottom: bottom + pull,
          child: _Hidden(
            fraction: hidden,
            travel: travel,
            extra: bottom,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 600,
                  minHeight: height == null ? 0 : height + below,
                  maxHeight: height == null ? room : height + below,
                ),
                child: Semantics(
                  key: _boxKey,
                  scopesRoute: true,
                  explicitChildNodes: true,
                  child: sheet,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _content(BuildContext context) => Builder(
    builder: (context) {
      final palette = GlassPalette.of(context);
      final header = _route.header;
      return Stack(
        fit: StackFit.passthrough,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (header != null)
                header
              else if (_route.showsGrabber)
                const SizedBox(height: 17),
              Flexible(
                child: DefaultTextStyle(
                  style: palette.text(17, isTracked: false),
                  child: IconTheme.merge(
                    data: IconThemeData(color: palette.label),
                    child: SizedBox(
                      width: double.infinity,
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: _onMetrics,
                        child: PrimaryScrollController(
                          controller: _scroll,
                          automaticallyInheritForPlatforms: TargetPlatform
                              .values
                              .toSet(),
                          child: Builder(builder: _route.builder),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_route.showsGrabber)
            Positioned(
              top: 6,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 36,
                  height: 5,
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    color: palette.label.withValues(alpha: 0.25),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// What makes the glass of a large sheet opaque.
class _Backing extends StatelessWidget {
  const _Backing({required this.corners, required this.opacity});

  final BorderRadius corners;
  final double opacity;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: GlassShape.corners(corners).toBorder(),
      color: GlassPalette.of(context).sheet.withValues(
        alpha: const Interval(0.2, 1, curve: Curves.easeIn).transform(opacity),
      ),
    ),
  );
}

/// Moves its child out of the bottom of the screen. With no [travel] the way
/// to go is the child's own height and [extra].
class _Hidden extends StatelessWidget {
  const _Hidden({
    required this.fraction,
    required this.travel,
    required this.extra,
    required this.child,
  });

  final double fraction;
  final double? travel;
  final double extra;
  final Widget child;

  @override
  Widget build(BuildContext context) => FractionalTranslation(
    translation: Offset(0, travel == null ? fraction : 0),
    child: Transform.translate(
      offset: Offset(0, fraction * (travel ?? extra)),
      child: child,
    ),
  );
}

/// The scroll controller that content picks up by itself, so that a list and
/// the sheet share one drag.
class _SheetScrollController extends ScrollController {
  _SheetScrollController(this._sheet);

  final _SheetState _sheet;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SheetScrollPosition(
    sheet: _sheet,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _SheetScrollPosition extends ScrollPositionWithSingleContext {
  _SheetScrollPosition({
    required this.sheet,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final _SheetState sheet;
  bool _movesSheet = false;

  @override
  void applyUserOffset(double delta) {
    if (axis == Axis.vertical &&
        pixels <= minScrollExtent &&
        sheet.takesDrag(delta)) {
      if (!_movesSheet) sheet.dragStart();
      _movesSheet = true;
      sheet.dragBy(delta);
    } else {
      super.applyUserOffset(delta);
    }
  }

  @override
  void goBallistic(double velocity) {
    if (_movesSheet) {
      _movesSheet = false;
      sheet.dragEnd(-velocity);
      super.goBallistic(0);
    } else {
      super.goBallistic(velocity);
    }
  }
}
