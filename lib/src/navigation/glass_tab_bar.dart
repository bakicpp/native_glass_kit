import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../controls/glass_button.dart';
import '../controls/native_control.dart';
import '../core/glass_icon.dart';
import '../core/glass_support.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import '../fallback/frosted_glass.dart';
import '../fallback/palette.dart';

/// One tab of a [GlassTabBar].
@immutable
class GlassTab {
  const GlassTab({
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.badge,
  });

  /// Read out by screen readers, also where [GlassTabBar.showLabels] hides it.
  final String label;
  final GlassIcon icon;

  /// Shown while the tab is open. Defaults to [icon].
  final GlassIcon? selectedIcon;

  /// A small red label, such as a count. Empty shows a dot-sized badge.
  final String? badge;
}

/// The round button next to the tabs.
@immutable
class GlassTabAction {
  const GlassTabAction({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.tint,
  });

  /// Any widget: it sits on a [GlassButton].
  final Widget icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Color? tint;
}

/// A floating tab bar: `UITabBar` on iOS 26 and later.
///
/// It takes the bottom safe area into account by itself. Let the page run
/// under it, or there is nothing for the glass to refract:
///
/// ```dart
/// Scaffold(
///   extendBody: true,
///   bottomNavigationBar: GlassTabBar(...),
/// )
/// ```
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onTap,
    this.action,
    this.accent,
    this.showLabels = true,
    this.tintSelected = true,
    this.native,
  }) : assert(tabs.length > 1);

  final List<GlassTab> tabs;
  final int selectedIndex;

  /// Called for every tap on a tab. For the tab that is already open the index
  /// equals [selectedIndex]: the moment to scroll to the top.
  final ValueChanged<int> onTap;
  final GlassTabAction? action;

  /// The color of the open tab. Defaults to [GlassTheme.accent].
  final Color? accent;

  /// False shows icons only.
  final bool showLabels;

  /// False leaves the open tab as black or white as the others, whichever the
  /// glass calls for. Then [GlassTab.selectedIcon] helps to tell it apart.
  final bool tintSelected;

  /// False always draws the Flutter fallback.
  final bool? native;

  static const double _height = 62;
  static const double _margin = 21;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? GlassTheme.maybeOf(context)?.accent;
    final isNative = (native ?? true) && GlassSupport.isNative;
    final safeArea = MediaQuery.paddingOf(context);
    // iOS lets the bar reach into the home indicator's space. Android has
    // buttons there.
    final bottom =
        defaultTargetPlatform == TargetPlatform.iOS && safeArea.bottom > 0
        ? safeArea.bottom - 13
        : safeArea.bottom + 12;

    final bar = isNative
        ? NativeControl(
            takesHorizontalDrags: true,
            iconSize: 26,
            events: NativeControlEvents(onSelected: onTap),
            describe: (icons) => GlassTabBarData(
              tabs: [
                for (final tab in tabs)
                  GlassTabData(
                    label: tab.label,
                    icon:
                        icons[tab.icon] ??
                        GlassIconData(scale: 1, isTemplate: true),
                    selectedIcon: icons[tab.selectedIcon],
                    badge: tab.badge,
                  ),
              ],
              selectedIndex: selectedIndex,
              showsLabels: showLabels,
              tintsSelected: tintSelected,
              accent: color?.toARGB32(),
            ),
          )
        : _FlutterTabBar(this, color);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        safeArea.left + _margin,
        0,
        safeArea.right + _margin,
        bottom,
      ),
      child: SizedBox(
        height: _height,
        child: Row(
          spacing: 10,
          children: [
            Expanded(child: bar),
            if (action case final action?)
              GlassButton.icon(
                size: _height,
                semanticLabel: action.semanticLabel,
                onPressed: action.onPressed,
                tint: action.tint,
                native: native,
                icon: action.icon,
              ),
          ],
        ),
      ),
    );
  }
}

class _FlutterTabBar extends StatelessWidget {
  const _FlutterTabBar(this.bar, this.color);

  final GlassTabBar bar;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    final tabs = bar.tabs;
    return FrostedGlass(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional(
                -1 + 2 * bar.selectedIndex / (tabs.length - 1),
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / tabs.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    color: palette.label.withValues(alpha: 0.09),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final (i, tab) in tabs.indexed)
                  Expanded(child: _tab(palette, i, tab)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(GlassPalette palette, int index, GlassTab tab) {
    final isSelected = index == bar.selectedIndex;
    final foreground = isSelected && bar.tintSelected
        ? color ?? palette.accent
        : palette.label;
    final icon = isSelected ? tab.selectedIcon ?? tab.icon : tab.icon;
    return Semantics(
      button: true,
      selected: isSelected,
      label: bar.showLabels ? null : tab.label,
      value: tab.badge,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => bar.onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 2,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                GlassIconView(icon, size: 26, color: foreground),
                if (tab.badge case final badge?)
                  PositionedDirectional(
                    start: 16,
                    top: -4,
                    child: ExcludeSemantics(
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          shape: const StadiumBorder(),
                          color: palette.red,
                        ),
                        child: Text(
                          badge,
                          style: palette.text(
                            11,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (bar.showLabels)
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: palette.text(
                  10,
                  weight: FontWeight.w600,
                  color: foreground,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
