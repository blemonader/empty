import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:empty/core/app_controller.dart';
import 'package:empty/core/diary_example.dart';
import 'package:empty/pages/edit_page.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label,
  );
  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  Future<void> enter(WidgetTester t, String label, String value) async {
    final f = field(label);
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        f,
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
    }
    await t.ensureVisible(f);
    await t.enterText(f, value);
    await t.pump();
  }

  Future<void> menu(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.dragFrom(const Offset(8, 300), const Offset(140, 0));
      await t.pump(const Duration(milliseconds: 60));
    }
    await t.pumpAndSettle();
  }

  testWidgets(
    'user builds a working input and save button from a blank app through editor UI',
    (t) async {
      final c = AppController();
      await c.load();
      await t.pumpWidget(MaterialApp(home: EditPage(controller: c)));
      await t.pumpAndSettle();
      await menu(t);
      await tap(t, find.text('数据集合'));
      await tap(t, find.text('创建集合'));
      await enter(t, '集合名称', '笔记');
      await tap(t, find.text('保存'));
      expect(c.app.collections.single.name, '笔记');
      await t.pageBack();
      await t.pumpAndSettle();
      await menu(t);
      await tap(t, find.text('页面管理'));
      await tap(t, find.text('新增页面'));
      await enter(t, '页面名称', '记录页');
      await tap(t, find.text('自由拖拽'));
      await tap(t, find.text('纵向排列').last);
      await tap(t, find.text('保存'));
      await tap(t, find.text('记录页'));
      expect(c.page.name, '记录页');
      expect(c.editing, isTrue);
      await tap(t, find.byTooltip('新增组件'));
      await tap(t, find.text('输入框'));
      await tap(t, find.byTooltip('组件属性'));
      await enter(t, '输入提示', '标题');
      await enter(t, '输入字段名', 'title');
      await tap(t, find.text('保存组件'));
      await tap(t, find.byTooltip('新增组件'));
      await tap(t, find.text('按钮'));
      await tap(t, find.byTooltip('组件属性'));
      await enter(t, '显示文字（支持模板）', '保存笔记');
      await tap(t, find.text('动作'));
      await tap(t, find.text('单击'));
      await tap(t, find.text('添加动作'));
      await tap(t, find.text('跳转页面'));
      await tap(t, find.text('保存记录').last);
      await tap(
        t,
        find.byWidgetPredicate(
          (w) =>
              w is DropdownButtonFormField<String> &&
              w.decoration.labelText == '数据集合',
        ),
      );
      await tap(t, find.text('笔记').last);
      await tap(t, find.text('完成'));
      await tap(t, find.text('保存动作'));
      await tap(t, find.text('保存组件'));
      await tap(t, find.byTooltip('完成编辑').first);
      expect(c.editing, isFalse);
      await t.enterText(find.byKey(const ValueKey('input-title')), '从空白搭建的笔记');
      await tap(t, find.text('保存笔记'));
      await t.pump(const Duration(milliseconds: 950));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pumpAndSettle();
      expect(
        c.records[c.app.collections.single.id]!.single['title'],
        '从空白搭建的笔记',
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
  testWidgets('mobile and narrow layouts render and produce review previews', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    final fontFile = File('C:/Windows/Fonts/msyh.ttc');
    if (fontFile.existsSync()) {
      final loader = FontLoader('ReviewChinese')
        ..addFont(
          Future.value(ByteData.sublistView(fontFile.readAsBytesSync())),
        );
      await t.runAsync(() => loader.load());
    }
    final iconFile = File(
      'D:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    );
    if (iconFile.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(ByteData.sublistView(iconFile.readAsBytesSync())),
        );
      await t.runAsync(() => loader.load());
    }
    final c = AppController();
    await c.load();
    c.app = diaryExample();
    c.showPage(c.app.homePageId);
    c.records[c.app.collections.single.id] = [
      {
        'id': 'preview',
        'title': '今天，开始记录',
        'body': '搭建属于自己的日记本。',
        'updatedAt': '2026-12-02',
      },
    ];
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'ReviewChinese', useMaterial3: true),
        home: RepaintBoundary(
          key: key,
          child: EditPage(controller: c),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> capture(String name) async {
      await t.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/previews/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await capture('diary-home');
    c.select(c.page.nodes.first.id);
    await t.pumpAndSettle();
    await capture('editor-mobile');
    expect(t.takeException(), isNull);
    t.view.physicalSize = const Size(320, 640);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
}
