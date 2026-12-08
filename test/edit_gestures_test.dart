import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:empty/core/app_controller.dart';
import 'package:empty/core/app_model.dart';
import 'package:empty/pages/edit_page.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
  }

  Finder node(AppNode n) => find.byKey(ValueKey(n.id));
  ScrollPosition viewport(WidgetTester t, AppController c) => t
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(PageStorageKey('canvas-${c.page.id}')),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;
  Future<void> drag(
    WidgetTester t,
    Offset start,
    Offset delta, {
    bool hold = false,
    bool cancel = false,
  }) async {
    final g = await t.startGesture(start, kind: PointerDeviceKind.touch);
    await t.pump(Duration(milliseconds: hold ? 650 : 20));
    await g.moveBy(delta / 2);
    await t.pump(const Duration(milliseconds: 16));
    await g.moveBy(delta / 2);
    await t.pump(const Duration(milliseconds: 16));
    if (cancel) {
      await g.cancel();
    } else {
      await g.up();
    }
    await t.pumpAndSettle();
  }

  test(
    'old free pages default to fixed while flow pages keep runtime scrolling',
    () {
      final free = AppPage().toJson()..remove('scrollable');
      final column = AppPage(layout: 'column').toJson()..remove('scrollable');
      expect(AppPage.fromJson(free).scrollable, isFalse);
      expect(AppPage.fromJson(column).scrollable, isTrue);
      final optIn = AppPage(scrollable: true);
      expect(AppPage.fromJson(optIn.toJson()).scrollable, isTrue);
    },
  );
  testWidgets(
    'fixed homepage has no scroll extent and body drag moves the component',
    (t) async {
      phone(t);
      final c = AppController();
      await c.load();
      final component = AppNode(
        type: 'button',
        text: '组件主体',
        x: 60,
        y: 120,
        width: 200,
        height: 160,
      );
      c.page.nodes = [component];
      await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
      await t.pumpAndSettle();
      expect(viewport(t, c).maxScrollExtent, 0);
      await drag(t, t.getRect(node(component)).center, const Offset(0, -80));
      expect(viewport(t, c).pixels, 0);
      expect(c.app.node(component.id)!.y, 120);
      c.select(component.id);
      await t.pumpAndSettle();
      await drag(
        t,
        t.getRect(node(component)).center,
        const Offset(40, 90),
        hold: true,
      );
      expect(c.app.node(component.id)!.x, closeTo(100, 3));
      expect(c.app.node(component.id)!.y, closeTo(210, 3));
      expect(viewport(t, c).pixels, 0);
      c.undo();
      await t.pumpAndSettle();
      expect(c.app.node(component.id)!.y, 120);
      await t.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
  final cases = <String, List<Offset>>{
    '左边': [const Offset(0, 0.5), const Offset(-30, 0)],
    '右边': [const Offset(1, 0.5), const Offset(30, 0)],
    '上边': [const Offset(0.5, 0), const Offset(0, -30)],
    '下边': [const Offset(0.5, 1), const Offset(0, 30)],
    '左上角': [const Offset(0, 0), const Offset(-30, -30)],
    '右上角': [const Offset(1, 0), const Offset(30, -30)],
    '左下角': [const Offset(0, 1), const Offset(-30, 30)],
    '右下角': [const Offset(1, 1), const Offset(30, 30)],
  };
  for (final entry in cases.entries) {
    testWidgets('${entry.key} resizes after a held touch without scrolling', (
      t,
    ) async {
      phone(t);
      final c = AppController();
      await c.load();
      final component = AppNode(
        type: 'button',
        x: 60,
        y: 120,
        width: 200,
        height: 160,
      );
      c.page.nodes = [component];
      c.select(component.id);
      await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
      await t.pumpAndSettle();
      final r = t.getRect(node(component));
      final f = entry.value[0];
      final start = Offset(
        r.left + 2 + (r.width - 4) * f.dx,
        r.top + 2 + (r.height - 4) * f.dy,
      );
      await drag(t, start, entry.value[1], hold: true);
      final updated = c.app.node(component.id)!;
      expect(updated.width, 200 + (f.dx == 0.5 ? 0 : 30));
      expect(updated.height, 160 + (f.dy == 0.5 ? 0 : 30));
      expect(updated.x, 60 + (f.dx == 0 ? -30 : 0));
      expect(updated.y, 120 + (f.dy == 0 ? -30 : 0));
      expect(viewport(t, c).pixels, 0);
      expect(c.canUndo, isTrue);
      c.undo();
      await t.pumpAndSettle();
      expect(c.app.node(component.id)!.width, 200);
      expect(c.canUndo, isFalse);
      await t.pumpWidget(const SizedBox());
      c.dispose();
    });
  }
  testWidgets('cancelled resize and locked component never mutate the layout', (
    t,
  ) async {
    phone(t);
    final c = AppController();
    await c.load();
    final component = AppNode(
      type: 'button',
      x: 60,
      y: 120,
      width: 200,
      height: 160,
    );
    c.page.nodes = [component];
    c.select(component.id);
    await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
    await t.pumpAndSettle();
    await drag(
      t,
      t.getRect(node(component)).bottomRight - const Offset(2, 2),
      const Offset(30, 30),
      cancel: true,
    );
    expect(c.app.node(component.id)!.width, 200);
    expect(c.canUndo, isFalse);
    c.app.node(component.id)!.locked = true;
    c.select(component.id);
    await t.pumpAndSettle();
    await drag(t, t.getRect(node(component)).center, const Offset(30, 80));
    expect(c.app.node(component.id)!.y, 120);
    expect(viewport(t, c).pixels, 0);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
  testWidgets(
    'tall canvas uses explicit edit navigation and normal runtime scrolling',
    (t) async {
      phone(t);
      final c = AppController();
      await c.load();
      c.page.scrollable = true;
      c.page.canvasHeight = 2000;
      final component = AppNode(
        type: 'button',
        x: 60,
        y: 120,
        width: 200,
        height: 160,
      );
      c.page.nodes = [component];
      c.select(component.id);
      await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
      await t.pumpAndSettle();
      expect(viewport(t, c).maxScrollExtent, greaterThan(0));
      await drag(t, const Offset(330, 500), const Offset(0, -140));
      expect(viewport(t, c).pixels, 0);
      await t.tap(find.byTooltip('向下查看画布'));
      await t.pumpAndSettle();
      expect(viewport(t, c).pixels, greaterThan(0));
      c.finish();
      await t.pumpAndSettle();
      final before = viewport(t, c).pixels;
      await drag(t, const Offset(330, 500), const Offset(0, -140));
      expect(viewport(t, c).pixels, greaterThan(before));
      await t.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
  for (final layout in ['column', 'row']) {
    testWidgets(
      '$layout body drag reorders and edges resize without scrolling',
      (t) async {
        phone(t);
        final c = AppController();
        await c.load();
        c.page.layout = layout;
        c.page.scrollable = true;
        final components = List.generate(
          8,
          (i) =>
              AppNode(type: 'button', text: '组件 $i', width: 170, height: 120),
        );
        c.page.nodes = List.of(components);
        c.select(components.first.id);
        await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
        await t.pumpAndSettle();
        final positions = t
            .stateList<ScrollableState>(find.byType(Scrollable))
            .map((s) => s.position)
            .toList();
        await drag(
          t,
          t.getRect(node(components.first)).center,
          layout == 'column' ? const Offset(0, 140) : const Offset(185, 0),
          hold: true,
        );
        expect(c.page.nodes[1].id, components.first.id);
        for (final position in positions) {
          expect(position.pixels, 0);
        }
        final selected = c.app.node(components.first.id)!;
        final before = t.getRect(node(selected));
        await drag(
          t,
          Offset(before.right - 2, before.center.dy),
          const Offset(-30, 0),
          hold: true,
        );
        expect(c.app.node(selected.id)!.width, closeTo(before.width - 30, 0.1));
        expect(
          t.getRect(node(selected)).width,
          closeTo(before.width - 30, 0.1),
        );
        for (final position in positions) {
          expect(position.pixels, 0);
        }
        await t.pumpWidget(const SizedBox());
        c.dispose();
      },
    );
  }
  testWidgets('nested container scroll never steals a child body drag', (
    t,
  ) async {
    phone(t);
    final c = AppController();
    await c.load();
    final children = List.generate(
      6,
      (i) => AppNode(type: 'button', text: '子组件 $i', height: 100),
    );
    final parent = AppNode(
      type: 'container',
      x: 16,
      y: 60,
      width: 340,
      height: 320,
      children: List.of(children),
    );
    c.page.nodes = [parent];
    c.select(children.first.id);
    await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
    await t.pumpAndSettle();
    final positions = t
        .stateList<ScrollableState>(find.byType(Scrollable))
        .map((s) => s.position)
        .toList();
    await drag(
      t,
      t.getRect(node(children.first)).center,
      const Offset(0, 120),
      hold: true,
    );
    expect(c.app.node(parent.id)!.children[1].id, children.first.id);
    for (final p in positions) {
      expect(p.pixels, 0);
    }
    await t.tap(find.byTooltip('向下查看画布'));
    await t.pumpAndSettle();
    expect(positions.any((p) => p.pixels > 0), isTrue);
    expect(viewport(t, c).pixels, 0);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
}
