import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:empty/main.dart';
import 'package:empty/core/app_model.dart';
import 'package:empty/core/app_controller.dart';
import 'package:empty/core/diary_example.dart';
import 'package:empty/pages/edit_page.dart';
import 'package:empty/runtime/app_canvas.dart';
import 'package:empty/utils/gesture_sequence.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('gesture sequence resets after timeout and triggers exactly five', () {
    final s = GestureSequence();
    for (var i = 0; i < 4; i++) {
      expect(s.add(Duration(milliseconds: i * 100)), isFalse);
    }
    expect(s.add(const Duration(milliseconds: 400)), isTrue);
    expect(s.count, 0);
    s.add(const Duration(milliseconds: 500));
    s.add(const Duration(seconds: 2));
    expect(s.count, 1);
  });
  Future<void> click(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'blank canvas needs five edge swipes, then user adds a component',
    (tester) async {
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      expect(find.byType(NodeView), findsNothing);
      final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).first);
      for (var i = 0; i < 4; i++) {
        await tester.dragFrom(const Offset(8, 300), const Offset(140, 0));
        await tester.pump(const Duration(milliseconds: 80));
        expect(scaffold.isDrawerOpen, isFalse);
      }
      await tester.dragFrom(const Offset(8, 300), const Offset(140, 0));
      await tester.pumpAndSettle();
      expect(scaffold.isDrawerOpen, isTrue);
      await tester.tap(find.text('新增组件'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('文本'));
      await tester.pumpAndSettle();
      expect(find.byType(NodeView), findsOneWidget);
      expect(find.byTooltip('组件属性'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('runtime does not move, five taps edit and five taps finish', (
    tester,
  ) async {
    final c = AppController();
    await c.load();
    c.app.pages.first.nodes.add(
      AppNode(text: '目标', width: 240, height: 160, x: 50, y: 100),
    );
    await tester.pumpWidget(MaterialApp(home: EditPage(controller: c)));
    await tester.pumpAndSettle();
    final id = c.page.nodes.single.id;
    await tester.drag(find.text('目标'), const Offset(50, 30));
    expect(c.app.node(id)!.x, 50);
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(tester.getRect(find.byType(NodeView)).center);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(c.editing, isTrue);
    await tester.dragFrom(
      tester.getRect(find.byType(NodeView)).center,
      const Offset(70, 40),
    );
    await tester.pumpAndSettle();
    expect(c.app.node(id)!.x, greaterThan(50));
    await tester.dragFrom(
      tester.getRect(find.byType(NodeView)).bottomRight - const Offset(2, 2),
      const Offset(30, 20),
    );
    await tester.pumpAndSettle();
    expect(c.app.node(id)!.width, greaterThan(240));
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(tester.getRect(find.byType(NodeView)).center);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(c.editing, isFalse);
    final x = c.app.node(id)!.x;
    await tester.drag(find.text('目标'), const Offset(50, 0));
    expect(c.app.node(id)!.x, x);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
  testWidgets('reserved five taps suppress click and double click actions', (
    tester,
  ) async {
    var taps = 0, doubles = 0, edits = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: EventSurface(
          onFive: () => edits++,
          onTap: () => taps++,
          onDoubleTap: () => doubles++,
          child: const SizedBox(width: 200, height: 200),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byType(EventSurface));
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(edits, 1);
    expect(taps, 0);
    expect(doubles, 0);
    await tester.tap(find.byType(EventSurface));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byType(EventSurface));
    await tester.pump(const Duration(seconds: 1));
    expect(doubles, 1);
  });
  testWidgets('diary UI creates, reads, edits, reloads and deletes records', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final c = AppController();
    await c.load();
    c.app = diaryExample();
    c.showPage(c.app.homePageId);
    await tester.pumpWidget(MaterialApp(home: EditPage(controller: c)));
    await tester.pumpAndSettle();
    await click(tester, find.text('写一篇日记'));
    await tester.enterText(find.byKey(const ValueKey('input-title')), '十二月二日');
    await tester.enterText(
      find.byKey(const ValueKey('input-body')),
      '今天开始搭建自己的应用。',
    );
    await click(tester, find.text('保存日记'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
    expect(c.page.name, '我的日记');
    expect(find.text('十二月二日'), findsOneWidget);
    await click(tester, find.text('十二月二日'));
    expect(c.page.name, '日记详情');
    expect(find.text('今天开始搭建自己的应用。'), findsOneWidget);
    await click(tester, find.text('修改'));
    await tester.enterText(find.byKey(const ValueKey('input-title')), '修改过的日记');
    await click(tester, find.text('保存日记'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
    expect(find.text('修改过的日记'), findsOneWidget);
    expect(c.records.values.single.length, 1);
    final reload = AppController();
    await reload.load();
    expect(reload.records.values.single.single['title'], '修改过的日记');
    await click(tester, find.text('删除这篇日记'));
    expect(find.text('确定'), findsOneWidget);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
    expect(c.records.values.single, isEmpty);
    expect(c.page.name, '我的日记');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    reload.dispose();
  });
  testWidgets(
    'animated controls receive taps at their visible position in free and flow layouts',
    (t) async {
      final c = AppController();
      await c.load();
      await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
      await t.pumpAndSettle();
      for (final layout in ['free', 'column']) {
        c.page.layout = layout;
        c.page.nodes = [
          AppNode(
            type: 'button',
            text: '移动按钮',
            x: 50,
            y: 80,
            width: 200,
            height: 70,
            props: {
              'animationType': 'moveX',
              'animationTrigger': 'appear',
              'animation': {'from': 0, 'to': 120, 'duration': 100},
            },
            events: {
              'tap': [
                AppAction('set', args: {'name': 'hit', 'value': layout}),
              ],
            },
          ),
        ];
        c.showPage(c.page.id);
        await t.pumpAndSettle();
        await t.tap(find.text('移动按钮'));
        await t.pump(const Duration(milliseconds: 950));
        await t.pumpAndSettle();
        expect(c.variables['hit'], layout);
      }
      await t.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
  testWidgets(
    'nested component gestures target the child and scrolling does not click',
    (t) async {
      final c = AppController();
      await c.load();
      final child = AppNode(
        type: 'button',
        text: '子按钮',
        height: 100,
        events: {
          'tap': [
            AppAction('set', args: {'name': 'child', 'value': 'yes'}),
          ],
        },
      );
      c.page.nodes = [
        AppNode(
          type: 'container',
          text: '父容器',
          height: 400,
          children: [child],
          events: {
            'tap': [
              AppAction('set', args: {'name': 'parent', 'value': 'yes'}),
            ],
          },
        ),
      ];
      await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
      await t.pumpAndSettle();
      await t.tap(find.text('子按钮'));
      await t.pump(const Duration(milliseconds: 950));
      await t.pumpAndSettle();
      expect(c.variables['child'], 'yes');
      expect(c.variables['parent'], isNull);
      c.variables.clear();
      await t.drag(find.text('子按钮'), const Offset(0, -60));
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(c.variables, isEmpty);
      await t.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
}
