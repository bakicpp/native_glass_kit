import 'package:flutter/widgets.dart';

/// The two materials of Liquid Glass.
enum GlassStyle {
  /// Adapts to what is behind it and keeps its content readable.
  regular,

  /// More transparent, for controls over photos and video.
  clear,
}

/// The outline of a piece of glass.
@immutable
class GlassShape {
  /// Fully rounded ends. A square becomes a circle.
  const GlassShape.capsule() : radius = null;

  /// The same [radius] on every corner.
  GlassShape.rounded(double radius) : radius = BorderRadius.circular(radius);

  /// A radius per corner.
  const GlassShape.corners(BorderRadius this.radius);

  /// The corners, or null for a capsule.
  final BorderRadius? radius;

  /// The same outline as a Flutter border, to clip or draw with.
  OutlinedBorder toBorder() => radius == null
      ? const StadiumBorder()
      : RoundedSuperellipseBorder(borderRadius: radius!);

  @override
  bool operator ==(Object other) =>
      other is GlassShape && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;
}
