import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_glass_kit/native_glass_kit.dart';
import 'package:native_glass_kit/src/core/messages.g.dart';

import 'src/helpers.dart';

const _medium = GlassSheetDetent.medium();
const _large = GlassSheetDetent.large();
const _content = GlassSheetDetent.content();

Future<void> open(
  WidgetTester tester, {
  Widget? body,
  List<GlassSheetDetent> detents = const [_content],
  GlassSheetDetent? initialDetent,
  bool isDismissible = true,
}) async {
  tester.view
    ..physicalSize = const Size(400, 800)
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 60, bottom: 34)
    ..viewPadding = const FakeViewPadding(top: 60, bottom: 34);
  addTearDown(tester.view.reset);
  late BuildContext page;
  await tester.pumpWidget(
    app(
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    ),
  );
  showGlassSheet<void>(
    context: page,
    detents: detents,
    initialDetent: initialDetent,
    isDismissible: isDismissible,
    header: const GlassSheetHeader(title: Text('Title')),
    builder: (_) =>
        body ?? const SizedBox(height: 200, child: Center(child: Text('Body'))),
  );
  await tester.pumpAndSettle();
}

double top(WidgetTester tester) =>
    tester.getTopLeft(find.byType(GlassSheetHeader)).dy;

Widget list() => ListView.builder(
  itemCount: 40,
  itemExtent: 50,
  itemBuilder: (context, i) => Text('Row $i'),
);

void main() {
  testWidgets('a short sheet follows the finger point by point', (
    tester,
  ) async {
    await open(tester);
    // 68 header, 200 content, 8 to the screen's edge.
    expect(top(tester), 800 - 34 - 8 - 268);
    final start = top(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Body')),
    );
    await finger.moveBy(const Offset(0, 30)); // Beyond the touch slop.
    await tester.pump();
    final caught = top(tester);
    for (var i = 1; i <= 3; i++) {
      await finger.moveBy(const Offset(0, 20));
      await tester.pump();
      expect(top(tester), moreOrLessEquals(caught + 20 * i, epsilon: 0.5));
    }
    await finger.moveBy(const Offset(0, -60));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(top(tester), moreOrLessEquals(start, epsilon: 0.5));
  });

  testWidgets('a list pulls the sheet up, scrolls, and pulls it down again', (
    tester,
  ) async {
    await open(tester, body: list(), detents: const [_medium, _large]);
    final medium = top(tester);
    expect(medium, moreOrLessEquals(800 - 34 - 8 - 416, epsilon: 1));

    await tester.drag(find.text('Row 2'), const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(top(tester), 60);
    expect(tester.getSize(find.byType(LiquidGlass).first).width, 400);
    final row = tester.getTopLeft(find.text('Row 5')).dy;

    await tester.drag(find.text('Row 5'), const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(top(tester), 60, reason: 'the list should scroll now');
    expect(tester.getTopLeft(find.text('Row 5')).dy, lessThan(row));

    await tester.fling(find.text('Row 6'), const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(top(tester), moreOrLessEquals(medium, epsilon: 1));

    await tester.fling(find.text('Row 1'), const Offset(0, 200), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Title'), findsNothing);
  });

  testWidgets('opens at the detent asked for', (tester) async {
    await open(
      tester,
      detents: const [_content, _large],
      initialDetent: _large,
    );
    expect(top(tester), 60);
    await tester.drag(find.text('Title'), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(top(tester), moreOrLessEquals(800 - 34 - 8 - 268, epsilon: 1));
  });

  testWidgets('one that cannot be dismissed gives a little and returns', (
    tester,
  ) async {
    await open(tester, isDismissible: false);
    final start = top(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Body')),
    );
    await finger.moveBy(const Offset(0, 30));
    await finger.moveBy(const Offset(0, 300));
    await tester.pump();
    expect(top(tester), inExclusiveRange(start, start + 20));
    await finger.up();
    await tester.pumpAndSettle();
    expect(top(tester), moreOrLessEquals(start, epsilon: 0.5));
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    expect(find.text('Title'), findsOneWidget);
  });

  testWidgets('stays above the keyboard', (tester) async {
    await open(tester);
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: 300)
      ..padding = const FakeViewPadding(top: 60);
    await tester.pumpAndSettle();
    expect(top(tester), 800 - 300 - 8 - 268);
  });

  testWidgets('content gets no room for the status bar', (tester) async {
    late EdgeInsets padding;
    await open(
      tester,
      body: Builder(
        builder: (context) {
          padding = MediaQuery.paddingOf(context);
          return const SizedBox(height: 100);
        },
      ),
    );
    expect(padding.top, 0);
  });

  testWidgets('the close button closes', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Title'), findsNothing);
  });

  testWidgets('glass on the sheet is flat', (tester) async {
    final ios = FakeIos(tester);
    await open(
      tester,
      body: GlassGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassButton(onPressed: () {}, child: const Text('Flat')),
            const GlassSearchBar(),
          ],
        ),
      ),
    );
    // The sheet itself and the search bar.
    expect(ios.created.values.whereType<GlassSurfaceData>(), hasLength(1));
    final control = ios.created.values.whereType<GlassControlConfig>().single;
    expect(control.isOnGlass, isTrue);
  });
}
