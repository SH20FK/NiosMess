import 'package:material_ui/material_ui.dart';

/// The outline every [PulseAvatar] is drawn with, chosen in
/// Appearance → Shape.
///
/// [circle] is what the app shipped with and stays the default; [squircle] is
/// the rounded square the expressive surfaces use. The geometry lives here so
/// that the clip of a photo, the fill behind the initials, the optional border
/// and any ring a caller draws behind the avatar all share one set of numbers.
enum AvatarShape {
  circle,
  squircle;

  /// Corner radius for an avatar whose square edge is [size].
  ///
  /// A circle uses half the edge; the rounded square keeps about a third of
  /// it, which reads as a soft square rather than a pill at avatar sizes.
  double cornerRadius(double size) => switch (this) {
    AvatarShape.circle => size / 2,
    AvatarShape.squircle => size * 0.34,
  };

  BorderRadius borderRadiusFor(double size) =>
      BorderRadius.all(Radius.circular(cornerRadius(size)));

  /// The outline of an avatar with a [size] edge, optionally stroked by
  /// [side]. Used for the fill behind the initials, for the border a caller
  /// asks for, and for rings drawn around the avatar.
  ShapeBorder borderFor(double size, {BorderSide side = BorderSide.none}) =>
      switch (this) {
        AvatarShape.circle => CircleBorder(side: side),
        AvatarShape.squircle => RoundedSuperellipseBorder(
          side: side,
          borderRadius: borderRadiusFor(size),
        ),
      };

  /// Cuts [child] to this outline. A photo or a video sits in a box of [size]
  /// and has to be clipped to the avatar's edges.
  Widget clip(Widget child, double size) => switch (this) {
    AvatarShape.circle => ClipOval(child: child),
    AvatarShape.squircle => ClipPath(
      clipper: ShapeBorderClipper(shape: borderFor(size)),
      child: child,
    ),
  };
}
