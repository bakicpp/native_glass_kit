import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/glass_icon.dart';
import '../core/glass_support.dart';
import '../core/messages.g.dart';
import '../fallback/frosted_glass.dart';
import '../fallback/palette.dart';
import '../surface/glass_shape.dart';
import 'native_control.dart';

/// Something in the menu of a [GlassMenuButton].
sealed class GlassMenuEntry {
  const GlassMenuEntry();
}

/// A choice in a menu.
class GlassMenuItem extends GlassMenuEntry {
  const GlassMenuItem({
    required this.label,
    required this.onSelected,
    this.subtitle,
    this.icon,
    this.isDestructive = false,
    this.isChecked = false,
  });

  final String label;

  /// Null shows the item but doesn't let it be chosen.
  final VoidCallback? onSelected;
  final String? subtitle;
  final GlassIcon? icon;
  final bool isDestructive;
  final bool isChecked;
}

/// Entries set apart by a line, with an optional [title].
class GlassMenuSection extends GlassMenuEntry {
  const GlassMenuSection({this.title = '', required this.children});

  final String title;
  final List<GlassMenuEntry> children;
}

/// An entry that opens a menu of its own.
class GlassSubmenu extends GlassMenuEntry {
  const GlassSubmenu({required this.label, this.icon, required this.children});

  final String label;
  final GlassIcon? icon;
  final List<GlassMenuEntry> children;
}

/// A glass button that opens a menu: `UIMenu` on iOS 26 and later, which grows
/// out of the button.
class GlassMenuButton extends StatelessWidget {
  const GlassMenuButton({
    super.key,
    this.label,
    this.icon,
    this.semanticLabel,
    required this.entries,
    this.enabled = true,
    this.tint,
    this.native,
  }) : assert(label != null || icon != null);

  /// Without a label the button is round.
  final String? label;
  final GlassIcon? icon;

  /// What a screen reader says. Defaults to [label].
  final String? semanticLabel;
  final List<GlassMenuEntry> entries;
  final bool enabled;
  final Color? tint;

  /// False always draws the Flutter fallback.
  final bool? native;

  static const double _iconSize = 22;

  Size _measure(BuildContext context) {
    if (label == null) return const Size.square(44);
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: GlassPalette.of(context).text(17, weight: FontWeight.w500),
      ),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    final width =
        painter.width.ceil() + (icon == null ? 0 : _iconSize + 8) + 44;
    painter.dispose();
    return Size(width.toDouble(), 44);
  }

  @override
  Widget build(BuildContext context) {
    final isNative = (native ?? true) && GlassSupport.isNative;
    if (!isNative) return _FlutterMenuButton(this, _measure(context));

    final actions = <VoidCallback?>[];
    List<GlassMenuItemData> convert(
      List<GlassMenuEntry> entries,
      GlassIconSet icons,
    ) => [
      for (final entry in entries)
        switch (entry) {
          GlassMenuItem() => GlassMenuItemData(
            id: (actions..add(entry.onSelected)).length - 1,
            label: entry.label,
            subtitle: entry.subtitle,
            icon: icons[entry.icon],
            isDestructive: entry.isDestructive,
            isDisabled: entry.onSelected == null,
            isChecked: entry.isChecked,
            children: const [],
            isInline: false,
          ),
          GlassMenuSection(:final title, :final children) => GlassMenuItemData(
            id: -1,
            label: title,
            isDestructive: false,
            isDisabled: false,
            isChecked: false,
            children: convert(children, icons),
            isInline: true,
          ),
          GlassSubmenu(:final label, :final icon, :final children) =>
            GlassMenuItemData(
              id: -1,
              label: label,
              icon: icons[icon],
              isDestructive: false,
              isDisabled: false,
              isChecked: false,
              children: convert(children, icons),
              isInline: false,
            ),
        },
    ];

    return SizedBox.fromSize(
      size: _measure(context),
      child: NativeControl(
        iconSize: _iconSize,
        events: NativeControlEvents(
          onSelected: (id) {
            if (id >= 0 && id < actions.length) actions[id]?.call();
          },
        ),
        describe: (icons) {
          actions.clear();
          return GlassMenuButtonData(
            label: label,
            icon: icons[icon],
            items: convert(entries, icons),
            enabled: enabled,
            semanticLabel: semanticLabel,
            tint: tint?.toARGB32(),
          );
        },
      ),
    );
  }
}

class _FlutterMenuButton extends StatelessWidget {
  const _FlutterMenuButton(this.button, this.size);

  final GlassMenuButton button;
  final Size size;

  void _open(BuildContext context) {
    final navigator = Navigator.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final anchor =
        box.localToGlobal(
          Offset.zero,
          ancestor: navigator.context.findRenderObject(),
        ) &
        box.size;
    navigator.push(
      _MenuRoute(
        anchor: anchor,
        entries: button.entries,
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        palette: GlassPalette.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    final tint = button.tint;
    var color = tint != null && tint.a > 0.5 ? readableOn(tint) : palette.label;
    if (!button.enabled) color = color.withValues(alpha: 0.35);
    return Semantics(
      container: true,
      button: true,
      enabled: button.enabled,
      label: button.semanticLabel,
      child: GestureDetector(
        onTap: button.enabled ? () => _open(context) : null,
        child: SizedBox.fromSize(
          size: size,
          child: FrostedGlass(
            tint: tint,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                if (button.icon != null)
                  GlassIconView(
                    button.icon!,
                    size: GlassMenuButton._iconSize,
                    color: color,
                  ),
                if (button.label != null)
                  Text(
                    button.label!,
                    maxLines: 1,
                    style: palette.text(
                      17,
                      weight: FontWeight.w500,
                      color: color,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRoute extends PopupRoute<void> {
  _MenuRoute({
    required this.anchor,
    required this.entries,
    required this.themes,
    required this.palette,
  });

  final Rect anchor;
  final List<GlassMenuEntry> entries;
  final CapturedThemes themes;
  final GlassPalette palette;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Dismiss menu';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    CustomSingleChildLayout(
      delegate: _MenuLayout(anchor, MediaQuery.paddingOf(context)),
      child: ScaleTransition(
        alignment: Alignment.topCenter,
        scale: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: FadeTransition(
          opacity: animation,
          child: FrostedGlass(
            shape: GlassShape.rounded(24),
            child: _MenuList(entries: entries, palette: palette),
          ),
        ),
      ),
    ),
  );
}

class _MenuLayout extends SingleChildLayoutDelegate {
  _MenuLayout(this.anchor, this.padding);

  static const double _margin = 8;

  final Rect anchor;
  final EdgeInsets padding;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: 200,
        maxWidth: math.max(200, math.min(280, constraints.maxWidth - 16)),
        maxHeight: constraints.maxHeight - padding.vertical - 2 * _margin,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final maxX = math.max(_margin, size.width - childSize.width - _margin);
    final x = (anchor.center.dx - childSize.width / 2).clamp(_margin, maxX);
    final bottom = size.height - padding.bottom - _margin;
    var y = anchor.bottom + _margin;
    if (y + childSize.height > bottom) {
      y = anchor.top - _margin - childSize.height;
    }
    final top = padding.top + _margin;
    return Offset(x, y.clamp(top, math.max(top, bottom - childSize.height)));
  }

  @override
  bool shouldRelayout(_MenuLayout old) =>
      old.anchor != anchor || old.padding != padding;
}

class _MenuList extends StatefulWidget {
  const _MenuList({required this.entries, required this.palette});

  final List<GlassMenuEntry> entries;
  final GlassPalette palette;

  @override
  State<_MenuList> createState() => _MenuListState();
}

class _MenuListState extends State<_MenuList> {
  GlassSubmenu? _open;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_open case final submenu?) ...[
          _row(
            label: '‹  ${submenu.label}',
            onTap: () => setState(() => _open = null),
            isStrong: true,
          ),
          _line(),
        ],
        ..._rows(_open?.children ?? widget.entries),
      ],
    ),
  );

  List<Widget> _rows(List<GlassMenuEntry> entries) => [
    for (final (i, entry) in entries.indexed)
      ...switch (entry) {
        GlassMenuItem() => [
          _row(
            label: entry.label,
            subtitle: entry.subtitle,
            icon: entry.icon,
            isDestructive: entry.isDestructive,
            isChecked: entry.isChecked,
            onTap: entry.onSelected == null
                ? null
                : () {
                    Navigator.of(context).pop();
                    entry.onSelected!();
                  },
          ),
        ],
        GlassSubmenu() => [
          _row(
            label: entry.label,
            icon: entry.icon,
            opensMore: true,
            onTap: () => setState(() => _open = entry),
          ),
        ],
        GlassMenuSection(:final title, :final children) => [
          if (i > 0) _line(),
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
              child: Text(
                title,
                style: widget.palette.text(
                  13,
                  color: widget.palette.secondaryLabel,
                ),
              ),
            ),
          ..._rows(children),
          if (i < entries.length - 1 && entries[i + 1] is! GlassMenuSection)
            _line(),
        ],
      },
  ];

  Widget _line() => Container(
    height: 1,
    margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
    color: widget.palette.separator,
  );

  Widget _row({
    required String label,
    String? subtitle,
    GlassIcon? icon,
    bool isDestructive = false,
    bool isChecked = false,
    bool isStrong = false,
    bool opensMore = false,
    required VoidCallback? onTap,
  }) {
    final palette = widget.palette;
    var color = isDestructive ? palette.red : palette.label;
    if (onTap == null) color = color.withValues(alpha: 0.35);
    return Semantics(
      button: true,
      enabled: onTap != null,
      checked: isChecked ? true : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            spacing: 12,
            children: [
              if (icon != null) GlassIconView(icon, size: 20, color: color),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: palette.text(
                        16,
                        color: color,
                        weight: isStrong ? FontWeight.w600 : null,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: palette.text(13, color: palette.secondaryLabel),
                      ),
                  ],
                ),
              ),
              if (isChecked || opensMore)
                Text(isChecked ? '✓' : '›', style: palette.text(16)),
            ],
          ),
        ),
      ),
    );
  }
}
