import 'dart:async';

import 'package:flutter/gestures.dart';

/// Gives a touch to the native view on a tap or a short hold, and leaves a
/// drag to Flutter.
///
/// Taking every touch at once would stop lists from scrolling when the finger
/// lands on glass. `UIScrollView` waits the same way before it lets its
/// content have a touch.
class TapOrHoldRecognizer extends OneSequenceGestureRecognizer {
  TapOrHoldRecognizer({this.takesHorizontalDrags = false});

  /// Also gives sideways drags to the native view, for sliders and the like.
  final bool takesHorizontalDrags;

  static const Duration holdDelay = Duration(milliseconds: 100);

  Timer? _timer;
  Offset _start = Offset.zero;
  bool _decided = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _start = event.position;
    _decided = false;
    _timer?.cancel();
    _timer = Timer(holdDelay, () => _decide(GestureDisposition.accepted));
  }

  void _decide(GestureDisposition disposition) {
    if (_decided) return;
    _decided = true;
    _timer?.cancel();
    resolve(disposition);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      final moved = event.position - _start;
      final slop = computeHitSlop(event.kind, gestureSettings);
      if (takesHorizontalDrags &&
          moved.dx.abs() > slop / 2 &&
          moved.dx.abs() > moved.dy.abs()) {
        // Half the slop, to be ahead of a page view or a back swipe.
        _decide(GestureDisposition.accepted);
      } else if (moved.distance > slop) {
        _decide(GestureDisposition.rejected);
      }
    } else if (event is PointerUpEvent) {
      _decide(GestureDisposition.accepted);
    } else if (event is PointerCancelEvent) {
      _decide(GestureDisposition.rejected);
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _timer?.cancel();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'glass tap or hold';
}
