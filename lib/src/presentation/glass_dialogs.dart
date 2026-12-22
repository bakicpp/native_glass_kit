import 'package:flutter/widgets.dart';

import '../core/glass_support.dart';
import '../core/glass_theme.dart';
import '../core/messages.g.dart';
import '../fallback/frosted_glass.dart';
import '../fallback/palette.dart';
import '../surface/glass_shape.dart';

enum GlassActionStyle {
  normal,

  /// Leaves things as they are. An alert or sheet has at most one.
  cancel,

  /// Deletes or loses something.
  destructive,
}

/// A button in an alert or action sheet. Choosing it gives back [value].
@immutable
class GlassAction<T> {
  const GlassAction(
    this.label, {
    this.value,
    this.style = GlassActionStyle.normal,
    this.isPreferred = false,
  });

  final String label;
  final T? value;
  final GlassActionStyle style;

  /// Makes this the main button of an alert.
  final bool isPreferred;
}

/// Shows an alert: `UIAlertController` on iOS 26 and later.
///
/// Gives back the value of the chosen action, or null.
Future<T?> showGlassAlert<T>({
  required BuildContext context,
  String? title,
  String? message,
  required List<GlassAction<T>> actions,
  bool? native,
}) => _show(
  context: context,
  title: title,
  message: message,
  actions: actions,
  isActionSheet: false,
  native: native,
);

/// Shows a list of actions: a `UIAlertController` action sheet on iOS 26 and
/// later.
///
/// Give the [anchor], the context of the button that opened it, to let the
/// sheet grow out of that button. An iPad needs it.
///
/// Gives back the value of the chosen action, or null.
Future<T?> showGlassActionSheet<T>({
  required BuildContext context,
  String? title,
  String? message,
  required List<GlassAction<T>> actions,
  BuildContext? anchor,
  bool? native,
}) => _show(
  context: context,
  title: title,
  message: message,
  actions: actions,
  isActionSheet: true,
  anchor: anchor,
  native: native,
);

Future<T?> _show<T>({
  required BuildContext context,
  required String? title,
  required String? message,
  required List<GlassAction<T>> actions,
  required bool isActionSheet,
  required bool? native,
  BuildContext? anchor,
}) async {
  assert(actions.isNotEmpty, 'There would be no way to close it.');
  assert(
    actions.where((a) => a.style == GlassActionStyle.cancel).length <= 1,
    'UIKit allows one cancel action.',
  );
  if (!((native ?? true) && GlassSupport.isNative)) {
    return _showFlutter(context, title, message, actions, isActionSheet);
  }

  final box = anchor?.findRenderObject() as RenderBox?;
  final rect = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final index = await GlassDialogHostApi().show(
    GlassDialogData(
      title: title,
      message: message,
      isActionSheet: isActionSheet,
      dark: GlassTheme.brightnessOf(context) == Brightness.dark,
      anchorLeft: rect?.left,
      anchorTop: rect?.top,
      anchorWidth: rect?.width,
      anchorHeight: rect?.height,
      actions: [
        for (final action in actions)
          GlassActionData(
            label: action.label,
            isPreferred: action.isPreferred,
            style: switch (action.style) {
              GlassActionStyle.normal => GlassActionStyleData.normal,
              GlassActionStyle.cancel => GlassActionStyleData.cancel,
              GlassActionStyle.destructive => GlassActionStyleData.destructive,
            },
          ),
      ],
    ),
  );
  return index == null ? null : actions[index].value;
}

Future<T?> _showFlutter<T>(
  BuildContext context,
  String? title,
  String? message,
  List<GlassAction<T>> actions,
  bool isActionSheet,
) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final brightness = GlassTheme.brightnessOf(context);
  final theme = GlassTheme.maybeOf(context);
  return navigator.push(
    RawDialogRoute<T>(
      barrierDismissible: isActionSheet,
      barrierLabel: 'Dismiss',
      barrierColor: const Color(0x33000000),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, _) => themes.wrap(
        GlassTheme(
          brightness: brightness,
          tint: theme?.tint,
          accent: theme?.accent,
          child: SafeArea(
            minimum: const EdgeInsets.all(12),
            child: Align(
              alignment: isActionSheet
                  ? Alignment.bottomCenter
                  : Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isActionSheet ? 420 : 300,
                ),
                child: _DialogBody(
                  title: title,
                  message: message,
                  actions: actions,
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, _, child) {
        final eased = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return isActionSheet
            ? SlideTransition(
                position: Tween(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(eased),
                child: child,
              )
            : FadeTransition(
                opacity: eased,
                child: ScaleTransition(
                  scale: Tween(begin: 1.08, end: 1.0).animate(eased),
                  child: child,
                ),
              );
      },
    ),
  );
}

class _DialogBody<T> extends StatelessWidget {
  const _DialogBody({
    required this.title,
    required this.message,
    required this.actions,
  });

  final String? title;
  final String? message;
  final List<GlassAction<T>> actions;

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    // Two short choices sit side by side, as on iOS.
    final isRow =
        actions.length == 2 && actions.every((a) => a.label.length < 12);
    final buttons = [for (final action in actions) _button(context, action)];
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: FrostedGlass(
        shape: GlassShape.rounded(34),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  child: Text(
                    title!,
                    style: palette.text(17, weight: FontWeight.w600),
                  ),
                ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Text(message!, style: palette.text(15)),
                ),
              if (isRow)
                Row(
                  spacing: 8,
                  children: [
                    for (final button in buttons) Expanded(child: button),
                  ],
                )
              else
                ...buttons,
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(BuildContext context, GlassAction<T> action) {
    final palette = GlassPalette.of(context);
    final fill = action.isPreferred
        ? palette.accent
        : palette.label.withValues(alpha: 0.08);
    final color = switch (action.style) {
      GlassActionStyle.destructive => palette.red,
      _ => action.isPreferred ? readableOn(fill) : palette.label,
    };
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop(action.value),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: fill,
          ),
          child: Text(
            action.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: palette.text(17, weight: FontWeight.w500, color: color),
          ),
        ),
      ),
    );
  }
}
