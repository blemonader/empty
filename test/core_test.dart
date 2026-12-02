import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:empty/core/app_model.dart';
import 'package:empty/core/app_store.dart';
import 'package:empty/core/app_controller.dart';
import 'package:empty/core/diary_example.dart';

class FailingStore extends AppStore {
  bool fail = false;
  @override
  Future<void> saveAll(
    AppDefinition app,
    Map<String, List<Map<String, dynamic>>> records,
  ) async {
    if (fail) throw StateError('disk unavailable');
    await super.saveAll(app, records);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Future<AppController> diary({AppStore? store}) async {
    final c = AppController(store: store);
    await c.load();
    c.app = diaryExample();
    c.showPage(c.app.homePageId);
    return c;
  }

  test(
    'legacy layout migration preserves original and persists new IDs',
    () async {
      SharedPreferences.setMockInitialValues({
        'component_list_data': jsonEncode([
          {
            'text': '旧组件',
            'height': 90,
            'width': null,
            'left': 10,
            'top': 80,
            'colorHex': '#FFC0CB',
          },
        ]),
      });
      final c = AppController();
      await c.load();
      expect(c.error, isNull);
      expect(c.page.nodes.single.text, '旧组件');
      await c.persist();
      final reload = AppController();
      await reload.load();
      expect(reload.page.nodes.single.id, c.page.nodes.single.id);
      expect(
        (await SharedPreferences.getInstance()).getString(
          'component_list_data',
        ),
        isNotNull,
      );
    },
  );
  test(
    'diary actions validate, create, reopen, update, query and delete',
    () async {
      final c = await diary();
      final collection = c.app.collections.single.id;
      final editor = c.app.pages[1], details = c.app.pages[2];
      await c.execute(c.page.nodes[1].events['tap']!);
      expect(c.page.id, editor.id);
      final save = editor.nodes[2].events['tap']!;
      await c.execute(save);
      expect(c.page.id, editor.id);
      expect(c.records[collection] ?? [], isEmpty);
      c.updateInput('title', '第一天');
      c.updateInput('body', '今天很好');
      await c.execute(save);
      expect(c.page.id, c.app.homePageId);
      final record = c.records[collection]!.single;
      final reloaded = AppController();
      await reloaded.load();
      expect(reloaded.records[collection]!.single['body'], '今天很好');
      await c.execute(
        c.page.nodes[2].events['itemTap']!,
        item: record,
        collection: collection,
      );
      expect(c.page.id, details.id);
      expect(c.resolve('{{record.title}}'), '第一天');
      await c.execute(details.nodes[2].events['tap']!);
      expect(c.input('title'), '第一天');
      c.updateInput('title', '修改后');
      await c.execute(save);
      expect(c.records[collection]!.length, 1);
      expect(c.page.id, details.id);
      expect(c.resolve('{{record.title}}'), '修改后');
      await c.execute([
        AppAction(
          'query',
          args: {
            'collection': collection,
            'name': 'found',
            'field': 'title',
            'equals': '修改后',
          },
        ),
        AppAction(
          'condition',
          args: {'value': '{{record.title}}', 'equals': '修改后'},
          yes: [
            AppAction('set', args: {'name': 'matched', 'value': 'yes'}),
          ],
        ),
      ]);
      expect((c.variables['found'] as List).length, 1);
      expect(c.variables['matched'], 'yes');
      c.confirmDelete = (_) async => false;
      await c.execute(details.nodes[3].events['tap']!);
      expect(c.records[collection]!.length, 1);
      expect(c.page.id, details.id);
      c.confirmDelete = (_) async => true;
      await c.execute(details.nodes[3].events['tap']!);
      expect(c.records[collection], isEmpty);
      expect(c.page.id, c.app.homePageId);
    },
  );
  test('undo/redo only change configuration and keep record data', () async {
    final c = await diary();
    final collection = c.app.collections.single.id;
    c.records[collection] = [
      {'id': 'entry', 'title': '保留'},
    ];
    c.change((app) => app.pages.first.nodes.add(AppNode(text: '新文本')));
    expect(c.canUndo, isTrue);
    c.undo();
    expect(c.page.nodes.any((n) => n.text == '新文本'), isFalse);
    expect(c.records[collection]!.single['title'], '保留');
    c.redo();
    expect(c.page.nodes.last.text, '新文本');
    await c.persist();
  });
  test(
    'backup is complete, validates before replacement and config-only keeps data',
    () async {
      final c = await diary();
      final id = c.app.collections.single.id;
      c.records[id] = [
        {'id': 'entry', 'title': '备份内容'},
      ];
      final full = c.exportBackup();
      c.records.clear();
      await c.restore(full);
      expect(c.records[id]!.single['title'], '备份内容');
      final config = c.exportBackup(includeData: false);
      c.records[id]!.add({'id': 'second'});
      await c.restore(config);
      expect(c.records[id]!.length, 2);
      final before = c.exportBackup();
      await expectLater(c.restore('{"format":"wrong"}'), throwsFormatException);
      expect(c.exportBackup(), before);
      final invalid = object(jsonDecode(full));
      object(invalid['app'])['version'] = 99;
      invalid['app'] = {...object(invalid['app']), 'version': 99};
      await expectLater(c.restore(jsonEncode(invalid)), throwsFormatException);
      expect(c.exportBackup(), before);
    },
  );
  test('save failure rolls back records and stops navigation', () async {
    final store = FailingStore();
    final c = await diary(store: store);
    await c.execute(c.page.nodes[1].events['tap']!);
    c.updateInput('title', '不可丢失');
    store.fail = true;
    await c.execute(c.page.nodes[2].events['tap']!);
    expect(c.page.name, '写日记');
    expect(c.records[c.app.collections.single.id], isEmpty);
    expect(c.notice, contains('disk unavailable'));
  });
  test('corrupt saved data is not overwritten on load', () async {
    SharedPreferences.setMockInitialValues({AppStore.snapshotKey: '{broken'});
    final c = AppController();
    await c.load();
    expect(c.error, isNotNull);
    expect(
      (await SharedPreferences.getInstance()).getString(AppStore.snapshotKey),
      '{broken',
    );
  });
  test(
    'nested component copies have unique IDs and round trip all actions',
    () {
      final original = AppNode(
        type: 'container',
        children: [
          AppNode(
            type: 'button',
            events: {
              'tap': [
                AppAction(
                  'condition',
                  yes: [
                    AppAction('message', args: {'message': '好'}),
                  ],
                ),
              ],
            },
          ),
        ],
      );
      final copy = original.copy(freshIds: true);
      expect(copy.children.single.id, isNot(original.children.single.id));
      expect(
        copy.children.single.events['tap']!.single.yes.single.type,
        'message',
      );
      expect(AppNode.fromJson(copy.toJson()).type, 'container');
    },
  );
  test('preview record changes are isolated and never persisted', () async {
    final c = await diary();
    await c.persist();
    c.beginPreview();
    await c.execute(c.page.nodes[1].events['tap']!);
    c.updateInput('title', '预览中的测试');
    await c.execute(c.page.nodes[2].events['tap']!);
    expect(c.records.values.single.single['title'], '预览中的测试');
    final loaded = AppController();
    await loaded.load();
    expect(loaded.records, isEmpty);
    c.endPreview();
    expect(c.records, isEmpty);
    expect(c.preview, isFalse);
  });
  test(
    'deleting an animation target cleans references and undo restores them',
    () async {
      final c = AppController();
      await c.load();
      final target = AppNode(text: '目标');
      final button = AppNode(
        type: 'button',
        events: {
          'tap': [
            AppAction('animate', args: {'target': target.id}),
          ],
        },
      );
      c.change((app) => app.pages.first.nodes.addAll([target, button]));
      c.deleteNode(target.id);
      expect(c.app.node(button.id)!.events['tap'], isEmpty);
      c.app.validateReferences();
      c.undo();
      expect(c.app.node(target.id), isNotNull);
      expect(
        c.app.node(button.id)!.events['tap']!.single.args['target'],
        target.id,
      );
      await c.persist();
    },
  );
  test(
    'invalid animation settings in a backup cannot replace the application',
    () async {
      final c = await diary();
      final before = c.exportBackup();
      final data = object(jsonDecode(before));
      final app = object(data['app']);
      final page = object((app['pages'] as List).first);
      final node = object((page['nodes'] as List).first);
      node['props'] = {
        'animation': {'duration': 'broken'},
      };
      (page['nodes'] as List)[0] = node;
      (app['pages'] as List)[0] = page;
      data['app'] = app;
      await expectLater(c.restore(jsonEncode(data)), throwsA(isA<TypeError>()));
      expect(c.exportBackup(), before);
    },
  );
}
