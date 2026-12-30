import 'package:pigeon/pigeon.dart';

// Regenerate with:
//   dart run pigeon --input pigeons/messages.dart
@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/core/messages.g.dart',
    swiftOut:
        'ios/native_glass_kit/Sources/native_glass_kit/Core/Messages.g.swift',
    dartPackageName: 'native_glass_kit',
  ),
)
enum GlassStyleData { regular, clear }

/// One piece of glass inside a surface. Coordinates are in logical pixels,
/// relative to the platform view's own bounds.
class GlassShapeData {
  GlassShapeData({
    required this.id,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.capsule,
    required this.topLeft,
    required this.topRight,
    required this.bottomLeft,
    required this.bottomRight,
    required this.style,
    required this.interactive,
    this.tint,
  });

  int id;
  double left;
  double top;
  double width;
  double height;
  bool capsule;
  double topLeft;
  double topRight;
  double bottomLeft;
  double bottomRight;
  GlassStyleData style;
  bool interactive;
  int? tint;
}

class GlassSurfaceData {
  GlassSurfaceData({
    required this.shapes,
    required this.fill,
    required this.halo,
    required this.spacing,
    this.dark,
  });

  List<GlassShapeData> shapes;

  /// The only shape fills the view (minus [halo]); its rect is ignored, so it
  /// resizes together with the view, without a message.
  bool fill;
  double halo;
  double spacing;

  /// Null follows the system.
  bool? dark;
}

@HostApi()
abstract class GlassSurfaceHostApi {
  void update(GlassSurfaceData data);
}

/// How glass under a finger differs from glass at rest: how far its middle has
/// moved, and how much it has grown.
class GlassMotionData {
  GlassMotionData({
    required this.dx,
    required this.dy,
    required this.scaleX,
    required this.scaleY,
  });

  double dx;
  double dy;
  double scaleX;
  double scaleY;
}

@FlutterApi()
abstract class GlassSurfaceFlutterApi {
  void onTap(int shapeId);
  void onMoved(int shapeId, GlassMotionData motion);

  /// Glass turned light or dark to stand out from what is behind it.
  void onAppearanceChanged(int shapeId, bool isDark);
}

/// An icon: an SF Symbol by name, or a rendered image.
class GlassIconData {
  GlassIconData({
    this.symbol,
    this.png,
    required this.scale,
    required this.isTemplate,
  });

  String? symbol;
  Uint8List? png;

  /// Pixels per point of [png].
  double scale;

  /// Draw only the shape, in the control's own color.
  bool isTemplate;
}

sealed class GlassControlData {}

class GlassSwitchData extends GlassControlData {
  GlassSwitchData({
    required this.value,
    required this.enabled,
    this.accent,
    this.semanticLabel,
  });

  bool value;
  bool enabled;
  int? accent;
  String? semanticLabel;
}

class GlassSliderData extends GlassControlData {
  GlassSliderData({
    required this.value,
    required this.min,
    required this.max,
    required this.enabled,
    this.accent,
    this.semanticLabel,
  });

  double value;
  double min;
  double max;
  bool enabled;
  int? accent;
  String? semanticLabel;
}

class GlassSegmentData {
  GlassSegmentData({this.label, this.icon, this.selectedIcon});

  String? label;
  GlassIconData? icon;
  GlassIconData? selectedIcon;
}

class GlassSegmentedData extends GlassControlData {
  GlassSegmentedData({
    required this.segments,
    required this.selectedIndex,
    required this.enabled,
    required this.showsTrack,
    this.selectedColor,
  });

  List<GlassSegmentData> segments;
  int selectedIndex;
  bool enabled;

  /// False leaves out UIKit's own grey behind the segments.
  bool showsTrack;
  int? selectedColor;
}

class GlassTabData {
  GlassTabData({
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.badge,
  });

  String label;
  GlassIconData icon;
  GlassIconData? selectedIcon;
  String? badge;
}

class GlassTabBarData extends GlassControlData {
  GlassTabBarData({
    required this.tabs,
    required this.selectedIndex,
    required this.showsLabels,
    required this.tintsSelected,
    this.accent,
  });

  List<GlassTabData> tabs;
  int selectedIndex;
  bool showsLabels;
  bool tintsSelected;
  int? accent;
}

class GlassSearchBarData extends GlassControlData {
  GlassSearchBarData({
    required this.text,
    required this.placeholder,
    required this.showsCancelButton,
    this.accent,
  });

  String text;
  String placeholder;
  bool showsCancelButton;
  int? accent;
}

class GlassMenuItemData {
  GlassMenuItemData({
    required this.id,
    required this.label,
    this.subtitle,
    this.icon,
    required this.isDestructive,
    required this.isDisabled,
    required this.isChecked,
    required this.children,
    required this.isInline,
  });

  int id;
  String label;
  String? subtitle;
  GlassIconData? icon;
  bool isDestructive;
  bool isDisabled;
  bool isChecked;

  /// Not empty for a submenu or section.
  List<GlassMenuItemData> children;

  /// Shows [children] as a section in the same menu.
  bool isInline;
}

class GlassMenuButtonData extends GlassControlData {
  GlassMenuButtonData({
    this.label,
    this.icon,
    required this.items,
    required this.enabled,
    this.semanticLabel,
    this.tint,
  });

  String? label;
  GlassIconData? icon;
  List<GlassMenuItemData> items;
  bool enabled;
  String? semanticLabel;
  int? tint;
}

class GlassControlConfig {
  GlassControlConfig({
    required this.control,
    required this.halo,
    required this.isRtl,
    required this.isOnGlass,
    this.dark,
  });

  GlassControlData control;
  double halo;
  bool isRtl;

  /// Glass on glass is drawn flat.
  bool isOnGlass;
  bool? dark;
}

@HostApi()
abstract class GlassControlHostApi {
  void update(GlassControlConfig config);

  /// Gives or takes the keyboard focus. Only a search bar has it.
  void setFocus(bool focused);
}

@FlutterApi()
abstract class GlassControlFlutterApi {
  void onToggled(bool value);
  void onSlide(double value, bool isFinal);

  /// A tab, segment or menu item, by index or id.
  void onSelected(int index);
  void onTextChanged(String text);
  void onSubmitted(String text);
  void onFocusChanged(bool focused);
  void onCancelled();
}

enum GlassActionStyleData { normal, cancel, destructive }

class GlassActionData {
  GlassActionData({
    required this.label,
    required this.style,
    required this.isPreferred,
  });

  String label;
  GlassActionStyleData style;
  bool isPreferred;
}

class GlassDialogData {
  GlassDialogData({
    this.title,
    this.message,
    required this.actions,
    required this.isActionSheet,
    this.dark,
    this.anchorLeft,
    this.anchorTop,
    this.anchorWidth,
    this.anchorHeight,
  });

  String? title;
  String? message;
  List<GlassActionData> actions;
  bool isActionSheet;
  bool? dark;
  double? anchorLeft;
  double? anchorTop;
  double? anchorWidth;
  double? anchorHeight;
}

@HostApi()
abstract class GlassDialogHostApi {
  /// The index of the chosen action, or null when dismissed.
  @async
  int? show(GlassDialogData data);
}
