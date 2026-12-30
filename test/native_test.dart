import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_glass_kit/native_glass_kit.dart';
import 'package:native_glass_kit/src/core/messages.g.dart';
import 'package:native_glass_kit/src/surface/native_surface.dart';

import 'src/helpers.dart';

void main() {
  testWidgets('a control is made once, then updated', (tester) async {
    final ios = FakeIos(tester);
    Widget build(bool value, Brightness brightness) => app(
      brightness: brightness,
      GlassSwitch(
        value: value,
        onChanged: (_) {},
        accent: const Color(0xFF112233),
        semanticLabel: 'Wi-Fi',
      ),
    );
    await tester.pumpWidget(build(false, Brightness.light));
    await tester.pump();
    expect(ios.control.halo, glassHalo);
    expect(ios.control.dark, false);
    final data = ios.control.control as GlassSwitchData;
    expect((data.value, data.enabled), (false, true));
    expect((data.accent, data.semanticLabel), (0xFF112233, 'Wi-Fi'));

    // The view is larger than the switch by the halo.
    expect(tester.getSize(find.byType(GlassSwitch)), const Size(64, 32));
    expect(
      tester.getSize(find.byType(UiKitView)),
      const Size(64 + 2 * glassHalo, 32 + 2 * glassHalo),
    );

    await tester.pumpWidget(build(true, Brightness.dark));
    await tester.pumpWidget(build(true, Brightness.dark));
    expect(ios.created, hasLength(1));
    final update = ios.updates.single as GlassControlConfig;
    expect(update.dark, true);
    expect((update.control as GlassSwitchData).value, true);
  });

  testWidgets('a control the app overrules goes back', (tester) async {
    final ios = FakeIos(tester);
    final changes = <bool>[];
    await tester.pumpWidget(
      app(GlassSwitch(value: true, onChanged: changes.add)),
    );
    await tester.pump();
    await ios.send('GlassControlFlutterApi.onToggled', [false]);
    await tester.pump();
    expect(changes, [false]);
    final update = ios.updates.single as GlassControlConfig;
    expect((update.control as GlassSwitchData).value, true);
  });

  testWidgets('a slider reports changes and its end', (tester) async {
    final ios = FakeIos(tester);
    final log = <String>[];
    await tester.pumpWidget(
      app(
        GlassSlider(
          value: 0,
          onChanged: (v) => log.add('$v'),
          onChangeEnd: (v) => log.add('end $v'),
        ),
      ),
    );
    await tester.pump();
    await ios.send('GlassControlFlutterApi.onSlide', [0.5, false]);
    await ios.send('GlassControlFlutterApi.onSlide', [0.75, true]);
    expect(log, ['0.5', 'end 0.75']);
  });

  testWidgets('plain segments go to iOS as text', (tester) async {
    final ios = FakeIos(tester);
    final chosen = <int>[];
    await tester.pumpWidget(
      app(
        GlassSegmentedControl(
          segments: const [GlassSegment('Day'), GlassSegment('Week')],
          selectedIndex: 0,
          onChanged: chosen.add,
        ),
      ),
    );
    await tester.pump();
    final data = ios.control.control as GlassSegmentedData;
    expect(data.segments.map((s) => (s.label, s.icon, s.selectedIcon)), [
      ('Day', null, null),
      ('Week', null, null),
    ]);
    expect((data.showsTrack, data.selectedColor), (true, null));
    await ios.send('GlassControlFlutterApi.onSelected', [1]);
    expect(chosen, [1]);
  });

  testWidgets('styled segments go to iOS as pictures, once', (tester) async {
    final ios = FakeIos(tester);
    Widget build(int selected) => app(
      GlassSegmentedControl(
        style: const GlassSegmentStyle(
          textStyle: TextStyle(fontSize: 15, color: Color(0xFF888888)),
          selectedTextStyle: TextStyle(color: Color(0xFFFFFFFF)),
          trackColor: Color(0x00000000),
          selectedColor: Color(0x3DFFFFFF),
          height: 54,
          padding: EdgeInsets.all(2),
        ),
        segments: const [
          GlassSegment('Soon', detail: '3'),
          GlassSegment('Live', detail: '43', dotColor: Color(0xFFBDF756)),
        ],
        selectedIndex: selected,
        onChanged: (_) {},
      ),
    );
    Future<void> show(int selected) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(build(selected));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      await tester.pump();
    }

    await show(0);
    final data = ios.control.control as GlassSegmentedData;
    expect((data.showsTrack, data.selectedColor), (false, 0x3DFFFFFF));
    expect(data.segments.map((s) => s.label), ['Soon 3', 'Live 43']);
    for (final segment in data.segments) {
      expect(segment.icon!.isTemplate, false);
      // The color differs, so the pictures do.
      expect(segment.icon!.png, isNot(segment.selectedIcon!.png));
    }
    // A picture is as wide as its text, not square like an icon.
    final image = await tester.runAsync(
      () => decodeImageFromList(data.segments.last.icon!.png!),
    );
    expect(image!.width, greaterThan(image.height * 2));
    expect(tester.getSize(find.byType(GlassSegmentedControl)).height, 54);

    // Another choice alone sends the same pictures, so nothing is redrawn.
    await show(1);
    final update = ios.updates.last as GlassControlConfig;
    final next = update.control as GlassSegmentedData;
    expect(next.selectedIndex, 1);
    expect(next.segments, data.segments);
  });

  testWidgets('a menu calls back the chosen item, however deep', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    final chosen = <String>[];
    await tester.pumpWidget(
      app(
        GlassMenuButton(
          icon: icon,
          semanticLabel: 'More',
          entries: [
            GlassMenuItem(label: 'A', onSelected: () => chosen.add('A')),
            GlassSubmenu(
              label: 'Sub',
              children: [
                GlassMenuItem(label: 'B', onSelected: () => chosen.add('B')),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    final data = ios.control.control as GlassMenuButtonData;
    expect(data.icon?.symbol, 'star');
    final deep = data.items[1].children.single;
    expect(deep.label, 'B');
    await ios.send('GlassControlFlutterApi.onSelected', [deep.id]);
    expect(chosen, ['B']);
  });

  testWidgets('a search bar keeps its controller and focus in step', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    final controller = TextEditingController(text: 'a');
    addTearDown(controller.dispose);
    final key = GlobalKey<GlassSearchBarState>();
    await tester.pumpWidget(
      app(GlassSearchBar(key: key, controller: controller)),
    );
    await tester.pump();
    await ios.send('GlassControlFlutterApi.onTextChanged', ['ab']);
    expect(controller.text, 'ab');

    controller.text = 'reset';
    await tester.pump();
    final update = ios.updates.last! as GlassControlConfig;
    expect((update.control as GlassSearchBarData).text, 'reset');

    key.currentState!
      ..focus()
      ..unfocus();
    expect(ios.focusChanges, [true, false]);
  });

  testWidgets('a tab bar can show icons only, untinted', (tester) async {
    final ios = FakeIos(tester);
    await tester.pumpWidget(
      app(
        GlassTabBar(
          selectedIndex: 0,
          onTap: (_) {},
          showLabels: false,
          tintSelected: false,
          tabs: const [
            GlassTab(label: 'Home', icon: icon),
            GlassTab(label: 'Profile', icon: icon),
          ],
        ),
      ),
    );
    await tester.pump();
    final data = ios.control.control as GlassTabBarData;
    expect((data.showsLabels, data.tintsSelected), (false, false));
    expect(data.tabs.last.label, 'Profile'); // For screen readers.
  });

  testWidgets('an avatar is cut to a circle and keeps its colors', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final recorder = PictureRecorder();
      Canvas(recorder).drawColor(const Color(0xFFFF0000), BlendMode.src);
      final red = await recorder.endRecording().toImage(40, 20);
      final png = (await red.toByteData(format: ImageByteFormat.png))!;
      final avatar = GlassIcon.avatar(MemoryImage(png.buffer.asUint8List()));
      final data = await avatar.resolve(10, 2);
      expect((data.isTemplate, data.scale), (false, 2));

      final codec = await instantiateImageCodec(data.png!);
      final drawn = (await codec.getNextFrame()).image;
      expect((drawn.width, drawn.height), (20, 20));
      final pixels = (await drawn.toByteData())!;
      int alphaAt(int x, int y) => pixels.getUint8((y * 20 + x) * 4 + 3);
      expect(alphaAt(0, 0), 0);
      expect(alphaAt(10, 10), 255);
      expect(alphaAt(10, 1), 255, reason: 'a wide photo fills the circle');
    });
  });

  testWidgets('a focused search bar scrolls clear of the keyboard', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => Padding(
            padding: MediaQuery.viewInsetsOf(context),
            child: ListView(
              children: const [
                SizedBox(height: 500),
                GlassSearchBar(),
                SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await ios.send('GlassControlFlutterApi.onFocusChanged', [true]);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    await tester.pump();
    await tester.pump();
    expect(
      tester.getRect(find.byType(GlassSearchBar)).bottom,
      lessThanOrEqualTo(300),
    );
  });

  testWidgets('glass reports taps, and its content turns with it', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    var taps = 0;
    late Brightness seen;
    final glass = LiquidGlass(
      onTap: () => taps++,
      shape: GlassShape.rounded(12),
      child: Builder(
        builder: (context) {
          seen = GlassTheme.brightnessOf(context);
          return const SizedBox(width: 100, height: 50);
        },
      ),
    );
    await tester.pumpWidget(app(glass));
    await tester.pump();
    final shape = ios.surface.shapes.single;
    expect((ios.surface.fill, shape.interactive), (true, true));
    expect((shape.capsule, shape.topLeft), (false, 12));
    expect(tester.getSize(find.byType(LiquidGlass)), const Size(100, 50));

    await ios.send('GlassSurfaceFlutterApi.onTap', [shape.id]);
    expect(taps, 1);

    expect(seen, Brightness.light);
    await ios.send('GlassSurfaceFlutterApi.onAppearanceChanged', [
      shape.id,
      true,
    ]);
    expect(seen, Brightness.dark);

    // A new theme starts over, until the glass reports again.
    await tester.pumpWidget(app(glass, brightness: Brightness.dark));
    await tester.pumpWidget(app(glass));
    expect(seen, Brightness.light);
  });

  testWidgets('a group is one view that knows where its pieces are', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    final taps = <int>[];
    Widget build(double gap, int count) => app(
      GlassGroup(
        spacing: 20,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            for (var i = 0; i < count; i++)
              LiquidGlass(
                onTap: () => taps.add(i),
                child: const SizedBox.square(dimension: 40),
              ),
          ],
        ),
      ),
    );
    List<double> lefts(Object? data) => [
      for (final shape in (data! as GlassSurfaceData).shapes)
        shape.left - glassHalo,
    ];
    await tester.pumpWidget(build(10, 3));
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsOneWidget);
    expect(ios.created, hasLength(1));
    final shapes = (ios.updates.lastOrNull ?? ios.surface) as GlassSurfaceData;
    expect(lefts(shapes), [0, 50, 100]);
    expect(shapes.shapes.first.top, glassHalo);

    await ios.send('GlassSurfaceFlutterApi.onTap', [shapes.shapes[1].id]);
    expect(taps, [1]);

    await tester.pumpWidget(build(30, 2));
    await tester.pumpAndSettle();
    expect(lefts(ios.updates.last), [0, 70]);
    expect(ios.created, hasLength(1));
  });

  testWidgets('a button fades its content while a finger is on it', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    final button = GlassButton(onPressed: () {}, child: const Text('Go'));
    double opacity() =>
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
    for (final widget in [button, GlassGroup(child: button)]) {
      await tester.pumpWidget(app(widget));
      await tester.pump();
      ios.updates.clear();
      expect(opacity(), 1);

      final finger = await tester.startGesture(
        tester.getCenter(find.byType(GlassButton)),
      );
      await tester.pump();
      expect(opacity(), 0.5);
      await finger.moveBy(const Offset(0, 40)); // Now it is a scroll.
      await tester.pump();
      expect(opacity(), 1);
      await finger.up();
      await tester.pumpAndSettle();
      expect(ios.updates, isEmpty, reason: 'the glass itself is the same');
    }
  });

  testWidgets(
    'text with a style of its own keeps its letter spacing',
    (tester) async {
      FakeIos(tester);
      double? spacing(String text) => tester
          .widget<RichText>(
            find.descendant(
              of: find.text(text),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!
          .letterSpacing;
      const small = TextStyle(fontSize: 13);
      await tester.pumpWidget(
        app(
          Column(
            children: [
              GlassButton(onPressed: () {}, child: const Text('plain')),
              GlassButton(
                onPressed: () {},
                child: const Text('styled', style: small),
              ),
              GlassButton(
                onPressed: () {},
                child: const Row(children: [Text('row', style: small)]),
              ),
            ],
          ),
        ),
      );
      expect(spacing('plain'), -0.43);
      expect(spacing('styled'), isNull);
      expect(spacing('row'), isNull);

      showGlassSheet<void>(
        context: tester.element(find.text('plain')),
        builder: (_) => const Text('sheet', style: small),
      );
      await tester.pumpAndSettle();
      expect(spacing('sheet'), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('glass that is not interactive leaves its touches to Flutter', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    var taps = 0;
    final pieces = Row(
      children: [
        LiquidGlass(
          isInteractive: false,
          onTap: () => taps++,
          child: const SizedBox.square(dimension: 60, child: Text('tile')),
        ),
        GlassButton(
          isInteractive: false,
          onPressed: () => taps += 10,
          child: const Text('button'),
        ),
      ],
    );
    for (final widget in [pieces, GlassGroup(child: pieces)]) {
      taps = 0;
      ios.created.clear();
      ios.updates.clear();
      await tester.pumpWidget(app(widget));
      await tester.pump();
      final shapes = [
        for (final data in [...ios.created.values, ...ios.updates])
          ...(data! as GlassSurfaceData).shapes,
      ];
      expect(shapes, isNotEmpty);
      expect(shapes.any((shape) => shape.interactive), isFalse);

      await tester.tap(find.text('tile'), warnIfMissed: false);
      await tester.tap(find.text('button'), warnIfMissed: false);
      expect(taps, 11);
      expect(ios.gestures, isNot(contains('accept')));
    }
  });

  testWidgets('native: false draws the fallback', (tester) async {
    final ios = FakeIos(tester);
    await tester.pumpWidget(
      app(
        const GlassGroup(native: false, child: LiquidGlass(child: Text('a'))),
      ),
    );
    expect(find.byType(FrostedGlass), findsOneWidget);
    expect(ios.created, isEmpty);
  });

  testWidgets('an alert gives back the value of the chosen action', (
    tester,
  ) async {
    final ios = FakeIos(tester)..dialogAnswer = 1;
    late BuildContext context;
    await tester.pumpWidget(
      app(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox.square(dimension: 10);
          },
        ),
      ),
    );
    const actions = [
      GlassAction('No', style: GlassActionStyle.cancel, value: 'no'),
      GlassAction('Yes', isPreferred: true, value: 'yes'),
    ];
    expect(
      await showGlassAlert(context: context, title: 'T', actions: actions),
      'yes',
    );
    expect(ios.dialog!.title, 'T');
    expect(ios.dialog!.actions.first.style, GlassActionStyleData.cancel);

    ios.dialogAnswer = null;
    final dismissed = await showGlassActionSheet(
      context: context,
      actions: actions,
      anchor: context,
    );
    expect(dismissed, null);
    expect(ios.dialog!.anchorWidth, 10);
  });

  group('touches', () {
    Widget list(Widget child) =>
        app(ListView(children: [child, const SizedBox(height: 2000)]));
    Widget glass() => LiquidGlass(
      onTap: () {},
      child: const SizedBox(height: 100, width: 300),
    );
    double offset(WidgetTester tester) => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;

    testWidgets('a tap goes to the glass', (tester) async {
      final ios = FakeIos(tester);
      await tester.pumpWidget(list(glass()));
      await tester.pump();
      await tester.tap(find.byType(LiquidGlass));
      expect(ios.gestures, ['accept']);
    });

    testWidgets('a drag scrolls the list', (tester) async {
      final ios = FakeIos(tester);
      await tester.pumpWidget(list(glass()));
      await tester.pump();
      await tester.drag(find.byType(LiquidGlass), const Offset(0, -80));
      expect(offset(tester), greaterThan(50));
      expect(ios.gestures, isNot(contains('accept')));
    });

    testWidgets('a hold goes to the glass, and the list stays', (tester) async {
      final ios = FakeIos(tester);
      await tester.pumpWidget(list(glass()));
      await tester.pump();
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(LiquidGlass)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(ios.gestures, ['accept']);
      await finger.moveBy(const Offset(0, -80));
      await finger.up();
      expect(offset(tester), 0);
    });

    testWidgets('a slider takes a sideways drag at once', (tester) async {
      final ios = FakeIos(tester);
      await tester.pumpWidget(list(GlassSlider(value: 0, onChanged: (_) {})));
      await tester.pump();
      await tester.drag(find.byType(GlassSlider), const Offset(60, 5));
      expect(ios.gestures, ['accept']);
    });

    testWidgets('the halo belongs to what is behind it', (tester) async {
      final ios = FakeIos(tester);
      var behind = 0;
      await tester.pumpWidget(
        app(
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => behind++,
            child: SizedBox.square(
              dimension: 300,
              child: Center(child: glass()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tapAt(
        tester.getTopLeft(find.byType(LiquidGlass)) + const Offset(50, -20),
      );
      expect(behind, 1);
      expect(ios.gestures, isNot(contains('accept')));
    });
  });

  testWidgets('what is on the glass moves with it under a finger', (
    tester,
  ) async {
    final ios = FakeIos(tester);
    await tester.pumpWidget(
      app(
        GlassGroup(
          child: LiquidGlass(
            onTap: () {},
            child: const SizedBox(width: 100, height: 50, key: Key('icon')),
          ),
        ),
      ),
    );
    await tester.pump();
    final icon = find.byKey(const Key('icon'));
    final rest = tester.getRect(icon);
    final shape = (ios.updates.last! as GlassSurfaceData).shapes.single;

    await ios.send('GlassSurfaceFlutterApi.onMoved', [
      shape.id,
      GlassMotionData(dx: -5, dy: 2, scaleX: 1.4, scaleY: 1.2),
    ]);
    await tester.pump();
    expect(
      tester.getRect(icon),
      rectMoreOrLessEquals(
        Rect.fromCenter(
          center: rest.center + const Offset(-5, 2),
          width: 140,
          height: 60,
        ),
      ),
    );
    // The glass itself is UIKit's to move.
    expect((ios.updates.last! as GlassSurfaceData).shapes.single, shape);
  });
}
