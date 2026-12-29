import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_glass_kit/native_glass_kit.dart';

import 'src/helpers.dart';

Color? colorOf(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;

void main() {
  testWidgets('glass is frosted, takes taps and colors its text', (
    tester,
  ) async {
    var taps = 0;
    final glass = LiquidGlass(onTap: () => taps++, child: const Text('Play'));
    await tester.pumpWidget(app(glass));
    expect(find.byType(FrostedGlass), findsOneWidget);
    expect(find.byType(UiKitView), findsNothing);
    expect(colorOf(tester, 'Play'), const Color(0xFF000000));

    await tester.tap(find.text('Play'));
    expect(taps, 1);

    await tester.pumpWidget(app(glass, brightness: Brightness.dark));
    expect(colorOf(tester, 'Play'), const Color(0xFFFFFFFF));
  });

  testWidgets('high contrast drops the blur', (tester) async {
    const glass = LiquidGlass(child: Text('Play'));
    await tester.pumpWidget(app(glass));
    expect(find.byType(BackdropFilter), findsOneWidget);
    await tester.pumpWidget(app(glass, highContrast: true));
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('clear glass is dark with high contrast, for white content', (
    tester,
  ) async {
    const glass = LiquidGlass(style: GlassStyle.clear, child: Text('Play'));
    await tester.pumpWidget(app(glass));
    expect(colorOf(tester, 'Play'), const Color(0xFF000000));
    await tester.pumpWidget(app(glass, highContrast: true));
    expect(colorOf(tester, 'Play'), const Color(0xFFFFFFFF));
  });

  testWidgets('glass without a child fills what it is given', (tester) async {
    await tester.pumpWidget(
      app(const SizedBox(width: 80, height: 40, child: LiquidGlass())),
    );
    expect(tester.getSize(find.byType(LiquidGlass)), const Size(80, 40));
  });

  testWidgets('buttons press, unless disabled', (tester) async {
    final semantics = tester.ensureSemantics();
    var presses = 0;
    Widget button(VoidCallback? onPressed) => app(
      GlassButton.icon(
        onPressed: onPressed,
        semanticLabel: 'Add',
        icon: const Text('+'),
      ),
    );
    await tester.pumpWidget(button(() => presses++));
    await tester.tap(find.text('+'));
    expect(presses, 1);
    expect(tester.getSize(find.byType(GlassButton)), const Size.square(44));
    // One node for a screen reader, not a nameless button around a named one.
    expect(
      tester.getSemantics(find.text('+')),
      matchesSemantics(
        label: 'Add',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );

    await tester.pumpWidget(button(null));
    await tester.tap(find.text('+'), warnIfMissed: false);
    expect(presses, 1);
    semantics.dispose();
  });

  testWidgets('a tab bar with icons only is still read out', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      app(
        GlassTabBar(
          selectedIndex: 1,
          onTap: (_) {},
          showLabels: false,
          tabs: const [
            GlassTab(label: 'Home', icon: icon),
            GlassTab(label: 'Profile', icon: icon),
          ],
        ),
      ),
    );
    expect(find.text('Profile'), findsNothing);
    expect(find.bySemanticsLabel('Profile'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('switch', (tester) async {
    final changes = <bool>[];
    Widget build({required bool value, bool enabled = true}) => app(
      GlassSwitch(
        value: value,
        onChanged: enabled ? changes.add : null,
        semanticLabel: 'Wi-Fi',
      ),
    );
    await tester.pumpWidget(build(value: false));
    await tester.tap(find.byType(GlassSwitch));
    await tester.pumpWidget(build(value: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GlassSwitch));
    expect(changes, [true, false]);

    await tester.pumpWidget(build(value: true, enabled: false));
    await tester.tap(find.byType(GlassSwitch), warnIfMissed: false);
    expect(changes, hasLength(2));
  });

  testWidgets('slider follows a drag and ends once', (tester) async {
    var value = 20.0;
    final ends = <double>[];
    await tester.pumpWidget(
      app(
        SizedBox(
          width: 300,
          child: StatefulBuilder(
            builder: (context, setState) => GlassSlider(
              min: 10,
              max: 30,
              value: value,
              onChanged: (v) => setState(() => value = v),
              onChangeEnd: ends.add,
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(GlassSlider), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(value, 30);
    expect(ends, [30]);
  });

  testWidgets('segmented control', (tester) async {
    final chosen = <int>[];
    await tester.pumpWidget(
      app(
        SizedBox(
          width: 300,
          child: GlassSegmentedControl(
            segments: const [GlassSegment('Day'), GlassSegment('Week')],
            selectedIndex: 0,
            onChanged: chosen.add,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Week'));
    expect(chosen, [1]);
  });

  testWidgets('segments with a style, a count and a dot', (tester) async {
    final chosen = <int>[];
    final handle = tester.ensureSemantics();
    Widget build(int selected) => app(
      SizedBox(
        width: 300,
        child: GlassSegmentedControl(
          style: const GlassSegmentStyle(
            textStyle: TextStyle(fontSize: 15, color: Color(0xFF888888)),
            selectedTextStyle: TextStyle(color: Color(0xFFFFFFFF)),
            detailStyle: TextStyle(fontSize: 13),
            height: 54,
          ),
          segments: const [
            GlassSegment('Soon', detail: '3'),
            GlassSegment(
              'Something long that is live',
              detail: '43',
              dotColor: Color(0xFFBDF756),
            ),
          ],
          selectedIndex: selected,
          onChanged: chosen.add,
        ),
      ),
    );
    TextStyle style(String text) => tester.widget<Text>(find.text(text)).style!;

    await tester.pumpWidget(build(0));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(GlassSegmentedControl)).height, 54);
    expect(style('Soon').color, const Color(0xFFFFFFFF));
    expect(
      (style('3').fontSize, style('3').color),
      (13, const Color(0xFFFFFFFF)),
    );
    expect(style('43').color, const Color(0xFF888888));
    expect(
      find.bySemanticsLabel('Something long that is live 43'),
      findsOneWidget,
    );

    await tester.tap(find.text('43'));
    expect(chosen, [1]);
    await tester.pumpWidget(build(1));
    expect(style('43').color, const Color(0xFFFFFFFF));
    handle.dispose();
  });

  testWidgets('tab bar reports every tap, and none by itself', (tester) async {
    final taps = <int>[];
    var adds = 0;
    await tester.pumpWidget(
      app(
        GlassTabBar(
          tabs: const [
            GlassTab(label: 'Home', icon: icon),
            GlassTab(label: 'Inbox', icon: icon, badge: '3'),
          ],
          selectedIndex: 0,
          onTap: taps.add,
          action: GlassTabAction(
            icon: const Text('+'),
            semanticLabel: 'New',
            onPressed: () => adds++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Inbox'));
    await tester.tap(find.text('Home'));
    await tester.tap(find.text('+'));
    expect(taps, [1, 0]);
    expect(adds, 1);
  });

  testWidgets('tab bar stays clear of the Android navigation buttons', (
    tester,
  ) async {
    const key = Key('bar');
    await tester.pumpWidget(
      app(
        MediaQuery(
          data: const MediaQueryData(padding: EdgeInsets.only(bottom: 48)),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GlassTabBar(
              key: key,
              tabs: const [
                GlassTab(label: 'A', icon: icon),
                GlassTab(label: 'B', icon: icon),
              ],
              selectedIndex: 0,
              onTap: (_) {},
            ),
          ),
        ),
      ),
    );
    final glass = tester.getRect(find.byType(FrostedGlass));
    expect(tester.getRect(find.byKey(key)).bottom - glass.bottom, 60);
  });

  testWidgets('search bar', (tester) async {
    final log = <String>[];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        GlassSearchBar(
          controller: controller,
          placeholder: 'Search',
          showsCancelButton: true,
          onChanged: (text) => log.add('text $text'),
          onSubmitted: (text) => log.add('submit $text'),
          onFocusChanged: (focused) => log.add('focus $focused'),
          onCancelled: () => log.add('cancel'),
        ),
      ),
    );
    expect(find.text('Search'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'kyoto');
    await tester.pump();
    expect(controller.text, 'kyoto');
    expect(find.text('Search'), findsNothing);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.showKeyboard(find.byType(EditableText));
    await tester.pump();
    await tester.tap(find.text('✕'));
    await tester.pump();
    expect(controller.text, '');
    expect(log, [
      'focus true',
      'text kyoto',
      'submit kyoto',
      'focus false',
      'focus true',
      'text ',
      'cancel',
      'focus false',
    ]);
  });

  testWidgets('menu with a submenu, a disabled item and a section', (
    tester,
  ) async {
    final chosen = <String>[];
    await tester.pumpWidget(
      app(
        GlassMenuButton(
          label: 'Sort',
          entries: [
            GlassMenuItem(label: 'Name', onSelected: () => chosen.add('name')),
            const GlassMenuItem(label: 'Locked', onSelected: null),
            GlassSubmenu(
              label: 'More',
              children: [
                GlassMenuItem(
                  label: 'Size',
                  onSelected: () => chosen.add('size'),
                ),
              ],
            ),
            GlassMenuSection(
              title: 'Danger',
              children: [
                GlassMenuItem(
                  label: 'Delete',
                  isDestructive: true,
                  onSelected: () => chosen.add('delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(find.text('Sort'));
      await tester.pumpAndSettle();
    }

    await open();
    expect(find.text('Danger'), findsOneWidget);
    await tester.tap(find.text('Locked'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Size'));
    await tester.pumpAndSettle();
    expect(find.text('Size'), findsNothing);

    await open();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await open();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Name'), findsNothing);
    expect(chosen, ['size', 'delete']);
  });

  group('presentation', () {
    Future<List<Object?>> opener(
      WidgetTester tester,
      Future<Object?> Function(BuildContext) show,
    ) async {
      final results = <Object?>[];
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => GestureDetector(
              onTap: () async => results.add(await show(context)),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      return results;
    }

    testWidgets('alert waits for a choice', (tester) async {
      final results = await opener(
        tester,
        (context) => showGlassAlert<int>(
          context: context,
          title: 'Delete?',
          message: 'For good.',
          actions: const [
            GlassAction('Keep', style: GlassActionStyle.cancel),
            GlassAction('Delete', value: 7),
          ],
        ),
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(results, isEmpty);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(results, [7]);
      expect(find.text('Delete?'), findsNothing);
    });

    testWidgets('action sheet closes on a tap outside', (tester) async {
      final results = await opener(
        tester,
        (context) => showGlassActionSheet<int>(
          context: context,
          actions: const [GlassAction('Share', value: 1)],
        ),
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(results, [null]);
    });

    testWidgets('sheet closes on a long drag, not on a short one', (
      tester,
    ) async {
      final results = await opener(
        tester,
        (context) => showGlassSheet<int>(
          context: context,
          builder: (context) =>
              const SizedBox(height: 300, child: Center(child: Text('Sheet'))),
        ),
      );
      final top = tester.getTopLeft(find.text('Sheet'));
      await tester.timedDrag(
        find.text('Sheet'),
        const Offset(0, 60),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Sheet')), top);

      await tester.timedDrag(
        find.text('Sheet'),
        const Offset(0, 250),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sheet'), findsNothing);
      expect(results, [null]);
    });

    testWidgets('sheet gives back what it is closed with', (tester) async {
      final results = await opener(
        tester,
        (context) => showGlassSheet<int>(
          context: context,
          builder: (context) => GestureDetector(
            onTap: () => Navigator.pop(context, 3),
            child: const Text('Done'),
          ),
        ),
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(results, [3]);
    });
  });
}
