import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/messages.g.dart';

/// Moves [child] along with the native glass it is on, as that grows and
/// stretches under a finger.
class FollowsGlass extends StatelessWidget {
  const FollowsGlass({super.key, required this.motion, required this.child});

  /// Null for glass at rest.
  final ValueListenable<GlassMotionData?> motion;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: motion,
    builder: (_, motion, child) => Transform(
      alignment: Alignment.center,
      transformHitTests: false,
      transform: motion == null
          ? Matrix4.identity()
          : (Matrix4.translationValues(motion.dx, motion.dy, 0)..multiply(
              Matrix4.diagonal3Values(motion.scaleX, motion.scaleY, 1),
            )),
      child: child,
    ),
    child: child,
  );
}
