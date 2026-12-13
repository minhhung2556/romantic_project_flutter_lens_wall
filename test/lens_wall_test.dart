import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lens_wall/flutter_lens_wall.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host({
  int count = 60,
  List<int>? opened,
  List<int>? focused,
  List<LensWallLevel>? levels,
  LensWallController? controller,
  List<int>? built,
  bool autofocus = false,
  bool disableAnimations = false,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(
        size: const Size(800, 600),
        disableAnimations: disableAnimations,
      ),
      child: Center(
        child: SizedBox(
          width: 800,
          height: 600,
          child: LensWall(
            itemCount: count,
            autofocus: autofocus,
            controller: controller,
            itemBuilder: (context, i) {
              built?.add(i);
              return const SizedBox.expand();
            },
            onOpen: opened?.add,
            onFocusChanged: focused?.add,
            onLevelChanged: levels?.add,
          ),
        ),
      ),
    ),
  );
}

Future<TestGesture> mouse(WidgetTester tester, Offset at) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await gesture.moveTo(at);
  return gesture;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('starts at level 0 and reports its state', (tester) async {
    final levels = <LensWallLevel>[];
    await tester.pumpWidget(host(levels: levels));
    await tester.pump();
    expect(levels, isNotEmpty);
    expect(levels.first.level, 0);
    expect(levels.first.total, 60);
    expect(levels.first.shown, lessThan(60));
  });

  testWidgets('builds an item only when its tile enters the wall', (
    tester,
  ) async {
    final built = <int>[];
    final controller = LensWallController();
    await tester.pumpWidget(host(built: built, controller: controller));
    await settle(tester);
    final first = built.toSet().length;
    expect(first, lessThan(60));
    expect(controller.zoomOut(), isTrue);
    await tester.pump();
    await settle(tester);
    expect(built.toSet().length, greaterThan(first));
  });

  testWidgets('controller zooms between levels', (tester) async {
    final controller = LensWallController();
    await tester.pumpWidget(host(controller: controller));
    await tester.pump();
    final count = controller.state.levelCount;
    expect(count, greaterThan(1));
    while (controller.zoomOut()) {
      await tester.pump();
    }
    expect(controller.state.level, count - 1);
    expect(controller.state.shown, 60);
    expect(controller.zoomOut(), isFalse);
    expect(controller.zoomIn(), isTrue);
  });

  testWidgets('mouse hover focuses a tile and click opens it', (tester) async {
    final opened = <int>[];
    final focused = <int>[];
    await tester.pumpWidget(host(opened: opened, focused: focused));
    await tester.pump();
    final gesture = await mouse(tester, const Offset(400, 300));
    await settle(tester);
    expect(focused, isNotEmpty);
    await gesture.down(const Offset(400, 300));
    await gesture.up();
    await tester.pump();
    expect(opened, hasLength(1));
    expect(opened.single, focused.last);
  });

  testWidgets('touch needs two taps to open', (tester) async {
    final opened = <int>[];
    await tester.pumpWidget(host(opened: opened));
    await tester.pump();
    await tester.tapAt(const Offset(400, 300));
    await settle(tester);
    expect(opened, isEmpty);
    await tester.tapAt(const Offset(400, 300));
    await tester.pump();
    expect(opened, hasLength(1));
  });

  testWidgets('keyboard: arrows move, Enter opens, minus zooms', (
    tester,
  ) async {
    final opened = <int>[];
    final focused = <int>[];
    final controller = LensWallController();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    await tester.pumpWidget(
      host(
        opened: opened,
        focused: focused,
        controller: controller,
        autofocus: true,
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    expect(focused.last, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    expect(focused.last, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened, [1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await tester.pump();
    expect(controller.state.level, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.pump();
    expect(controller.state.level, 0);
  });

  testWidgets('mouse wheel zooms out', (tester) async {
    final controller = LensWallController();
    await tester.pumpWidget(host(controller: controller));
    await tester.pump();
    await mouse(tester, const Offset(400, 300));
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: const Offset(400, 300),
        scrollDelta: const Offset(0, 100),
      ),
    );
    await tester.pump();
    expect(controller.state.level, 1);
  });

  testWidgets('pinch with two fingers zooms out', (tester) async {
    final controller = LensWallController();
    await tester.pumpWidget(host(controller: controller));
    await tester.pump();
    final a = await tester.startGesture(const Offset(300, 300));
    final b = await tester.startGesture(const Offset(500, 300));
    await a.moveTo(const Offset(380, 300));
    await b.moveTo(const Offset(420, 300));
    await a.up();
    await b.up();
    await tester.pump();
    expect(controller.state.level, 1);
  });

  testWidgets('disabled animations move the wall at once', (tester) async {
    final focused = <int>[];
    await tester.pumpWidget(host(focused: focused, disableAnimations: true));
    await tester.pump();
    final gesture = await mouse(tester, const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(focused, isNotEmpty);
    await gesture.moveTo(const Offset(100, 100));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(focused.length, greaterThan(1));
  });

  testWidgets('an empty wall builds nothing', (tester) async {
    await tester.pumpWidget(host(count: 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
