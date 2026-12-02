import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'app_model.dart';
import 'app_store.dart';

class RouteFrame {
  final String pageId;
  final Map<String, dynamic> record;
  final String collectionId;
  RouteFrame(
    this.pageId, {
    Map<String, dynamic>? record,
    this.collectionId = '',
  }) : record = record ?? {};
}

class AppController extends ChangeNotifier {
  AppController({AppStore? store}) : store = store ?? AppStore();
  final AppStore store;
  AppDefinition app = AppDefinition.blank();
  Map<String, List<Map<String, dynamic>>> records = {};
  final List<AppDefinition> _undo = [], _redo = [];
  final List<RouteFrame> routes = [];
  final Map<String, Map<String, String>> forms = {};
  final Map<String, dynamic> variables = {};
  final Map<String, int> animationRuns = {};
  String? selectedId;
  bool editing = false, preview = false, loading = true, running = false;
  String? error;
  String? notice;
  bool debugGestures = false;
  final List<String> gestureLog = [];
  void setGestureDebug(bool value) {
    debugGestures = value;
    if (value) {
      logGesture('开始记录');
    } else {
      notifyListeners();
    }
  }

  void logGesture(String message) {
    if (!kDebugMode || !debugGestures) return;
    gestureLog.insert(
      0,
      '${DateTime.now().toIso8601String().substring(11, 23)} $message',
    );
    if (gestureLog.length > 50) gestureLog.removeLast();
    notifyListeners();
  }

  bool _disposed = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  int formRevision = 0;
  double viewportWidth = 390;
  Future<bool> Function(String)? confirmDelete;
  Map<String, List<Map<String, dynamic>>>? _previewData;
  Map<String, Map<String, String>>? _previewForms;
  Map<String, dynamic>? _previewVariables;
  List<RouteFrame>? _previewRoutes;
  void beginPreview() {
    if (preview) return;
    _previewData = records;
    records = AppStore.parseRecords(jsonDecode(jsonEncode(records)));
    _previewForms = {for (final e in forms.entries) e.key: Map.from(e.value)};
    _previewVariables = Map.from(variables);
    _previewRoutes = List.from(routes);
    forms.clear();
    variables.clear();
    animationRuns.clear();
    editing = false;
    selectedId = null;
    preview = true;
    showPage(app.homePageId);
    formRevision++;
  }

  void endPreview() {
    if (!preview) return;
    records = _previewData!;
    forms
      ..clear()
      ..addAll(_previewForms!);
    variables
      ..clear()
      ..addAll(_previewVariables!);
    routes
      ..clear()
      ..addAll(_previewRoutes!);
    animationRuns.clear();
    _previewData = null;
    _previewForms = null;
    _previewVariables = null;
    _previewRoutes = null;
    preview = false;
    formRevision++;
    _repairRoute();
    notifyListeners();
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  RouteFrame get route => routes.last;
  AppPage get page => app.page(route.pageId);
  AppNode? get selected => selectedId == null ? null : app.node(selectedId!);
  Map<String, String> get form => forms.putIfAbsent(route.pageId, () => {});

  Future<void> load() async {
    error = null;
    try {
      final definition = await store.loadDefinition();
      final data = await store.loadRecords();
      app = definition;
      records = data;
      routes
        ..clear()
        ..add(RouteFrame(app.homePageId));
    } catch (e) {
      error = '读取失败，原始数据已保留：$e';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> persist() async {
    if (error != null) throw StateError('读取失败时不能覆盖原始数据');
    if (preview) return;
    try {
      await store.saveAll(app, records);
    } catch (e) {
      notice = '保存失败，当前修改仍在内存中。请在设置中重试。';
      notifyListeners();
      rethrow;
    }
  }

  void _save() {
    persist().catchError((Object e) {});
  }

  void change(void Function(AppDefinition) mutation) {
    if (loading || error != null) return;
    if (running) {
      notice = '请等待当前动作执行完成';
      notifyListeners();
      return;
    }
    if (preview) endPreview();
    _undo.add(app.copy());
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
    mutation(app);
    notifyListeners();
    _save();
  }

  void undo() {
    if (!canUndo) return;
    if (preview) endPreview();
    _redo.add(app.copy());
    app = _undo.removeLast();
    _repairRoute();
    notifyListeners();
    _save();
  }

  void redo() {
    if (!canRedo) return;
    if (preview) endPreview();
    _undo.add(app.copy());
    app = _redo.removeLast();
    _repairRoute();
    notifyListeners();
    _save();
  }

  void _repairRoute() {
    routes.removeWhere((r) => !app.pages.any((p) => p.id == r.pageId));
    if (routes.isEmpty) routes.add(RouteFrame(app.homePageId));
    if (selectedId != null && app.node(selectedId!) == null) selectedId = null;
  }

  void select(String? id) {
    if (preview) {
      final pageId = route.pageId;
      endPreview();
      showPage(pageId);
    }
    selectedId = id;
    editing = true;
    preview = false;
    notifyListeners();
  }

  void finish() {
    editing = false;
    selectedId = null;
    notifyListeners();
  }

  void showPage(String id) {
    routes
      ..clear()
      ..add(RouteFrame(id));
    selectedId = null;
    notifyListeners();
  }

  void navigate(String id, {Map<String, dynamic>? record, String? collection}) {
    app.page(id);
    routes.add(
      RouteFrame(
        id,
        record: record ?? route.record,
        collectionId: collection ?? route.collectionId,
      ),
    );
    forms.remove(id);
    formRevision++;
    selectedId = null;
    notifyListeners();
  }

  void back() {
    if (routes.length > 1) {
      routes.removeLast();
      formRevision++;
      selectedId = null;
      notifyListeners();
    }
  }

  void updateInput(String field, String value) {
    form[field] = value;
  }

  String input(String field) => form[field] ?? '${route.record[field] ?? ''}';
  dynamic resolve(String expression, {Map<String, dynamic>? item}) {
    dynamic token(String value) {
      if (value == 'now') return DateTime.now().toIso8601String();
      if (value == 'record.id') return route.record['id'] ?? '';
      if (value.startsWith('input.')) return input(value.substring(6));
      if (value.startsWith('record.')) {
        return route.record[value.substring(7)] ?? '';
      }
      if (value.startsWith('item.')) return item?[value.substring(5)] ?? '';
      if (value.startsWith('var.')) return variables[value.substring(4)] ?? '';
      return '';
    }

    final exact = RegExp(r'^\{\{([^{}]+)\}\}$').firstMatch(expression);
    if (exact != null) return token(exact.group(1)!.trim());
    return expression.replaceAllMapped(
      RegExp(r'\{\{([^{}]+)\}\}'),
      (m) => '${token(m.group(1)!.trim())}',
    );
  }

  List<Map<String, dynamic>> query(
    String collection, {
    String field = '',
    String equals = '',
  }) {
    final rows = records[collection] ?? [];
    return rows
        .where((r) => field.isEmpty || '${r[field] ?? ''}' == equals)
        .toList()
        .reversed
        .toList();
  }

  Future<void> execute(
    List<AppAction> actions, {
    Map<String, dynamic>? item,
    String? collection,
  }) async {
    if (editing || running || error != null) return;
    running = true;
    try {
      await _execute(actions, item: item, collection: collection);
    } catch (e) {
      notice = '$e';
    } finally {
      running = false;
      notifyListeners();
    }
  }

  Future<bool> _execute(
    List<AppAction> actions, {
    Map<String, dynamic>? item,
    String? collection,
    int depth = 0,
  }) async {
    if (depth > 20) throw StateError('动作嵌套过深');
    for (final a in actions) {
      String arg(String key, [String fallback = '']) =>
          '${a.args[key] ?? fallback}';
      String value(String key, [String fallback = '']) =>
          '${resolve(arg(key, fallback), item: item)}';
      switch (a.type) {
        case 'navigate':
          navigate(arg('page'), record: item, collection: collection);
          break;
        case 'back':
          back();
          break;
        case 'newRecord':
          routes[routes.length - 1] = RouteFrame(route.pageId);
          form.clear();
          formRevision++;
          break;
        case 'clearForm':
          form.clear();
          for (final n
              in page.nodes
                  .expand((n) => n.descendants)
                  .where((n) => ['input', 'multiline'].contains(n.type))) {
            form[n.prop('field', n.id)] = '';
          }
          formRevision++;
          break;
        case 'set':
          variables[arg('name')] = resolve(arg('value'), item: item);
          break;
        case 'validate':
          if (value('value').trim().isEmpty) {
            notice = arg('message', '请填写必填内容');
            return false;
          }
          break;
        case 'condition':
          final matches = arg('operator') == 'notEmpty'
              ? value('value').trim().isNotEmpty
              : value('value') == value('equals');
          if (!await _execute(
            matches ? a.yes : a.no,
            item: item,
            collection: collection,
            depth: depth + 1,
          )) {
            return false;
          }
          break;
        case 'message':
          notice = value('message');
          break;
        case 'query':
          variables[arg('name', 'results')] = query(
            arg('collection'),
            field: arg('field'),
            equals: value('equals'),
          );
          break;
        case 'save':
          final collectionId = arg('collection');
          final schema = app.collections.firstWhere(
            (c) => c.id == collectionId,
          );
          final mapping = object(a.args['fields'] ?? {});
          final fields = <String, dynamic>{};
          for (final field in schema.fields) {
            fields[field] = resolve(
              '${mapping[field] ?? '{{input.$field}}'}',
              item: item,
            );
          }
          final recordId =
              '${resolve(arg('id').isEmpty ? (route.collectionId == collectionId ? '{{record.id}}' : '') : arg('id'), item: item)}';
          final rows = records.putIfAbsent(collectionId, () => []);
          final index = rows.indexWhere((r) => r['id'] == recordId);
          final now = DateTime.now().toIso8601String();
          final record = <String, dynamic>{
            ...fields,
            'id': index < 0 ? newId() : recordId,
            'createdAt': index < 0 ? now : rows[index]['createdAt'],
            'updatedAt': now,
          };
          final before = jsonEncode(records);
          if (index < 0) {
            rows.add(record);
          } else {
            rows[index] = record;
          }
          try {
            await persist();
          } catch (e) {
            records = AppStore.parseRecords(jsonDecode(before));
            rethrow;
          }
          for (var i = 0; i < routes.length; i++) {
            if (routes[i].collectionId == collectionId &&
                routes[i].record['id'] == record['id']) {
              routes[i] = RouteFrame(
                routes[i].pageId,
                record: record,
                collectionId: collectionId,
              );
            }
          }
          routes[routes.length - 1] = RouteFrame(
            route.pageId,
            record: record,
            collectionId: collectionId,
          );
          break;
        case 'delete':
          final collectionId = arg('collection');
          final id =
              '${resolve(arg('id').isEmpty ? (item != null ? '{{item.id}}' : '{{record.id}}') : arg('id'), item: item)}';
          if (id.isEmpty) throw StateError('请先选择要删除的记录');
          if (a.args['confirm'] != false &&
              confirmDelete != null &&
              !await confirmDelete!('删除后无法通过设计撤销恢复此记录。确定删除？')) {
            return false;
          }
          final before = jsonEncode(records);
          final rows = records[collectionId] ?? [];
          if (!rows.any((r) => r['id'] == id)) throw StateError('记录不存在');
          rows.removeWhere((r) => r['id'] == id);
          try {
            await persist();
          } catch (e) {
            records = AppStore.parseRecords(jsonDecode(before));
            rethrow;
          }
          break;
        case 'animate':
          animationRuns[arg('target')] =
              (animationRuns[arg('target')] ?? 0) + 1;
          break;
        default:
          throw StateError('不支持的动作：${a.type}');
      }
      notifyListeners();
    }
    return true;
  }

  void replaceNode(AppNode replacement) {
    change((app) {
      for (final p in app.pages) {
        bool replace(List<AppNode> nodes) {
          final i = nodes.indexWhere((n) => n.id == replacement.id);
          if (i >= 0) {
            nodes[i] = replacement;
            return true;
          }
          for (final n in nodes) {
            if (replace(n.children)) return true;
          }
          return false;
        }

        if (replace(p.nodes)) break;
      }
    });
  }

  List<AppNode> siblings(String id) {
    List<AppNode>? find(List<AppNode> nodes) {
      if (nodes.any((n) => n.id == id)) return nodes;
      for (final n in nodes) {
        final found = find(n.children);
        if (found != null) return found;
      }
      return null;
    }

    for (final p in app.pages) {
      final found = find(p.nodes);
      if (found != null) return found;
    }
    throw StateError('组件不存在');
  }

  String exportBackup({bool includeData = true}) =>
      const JsonEncoder.withIndent('  ').convert({
        'format': 'empty-backup',
        'version': 1,
        'app': app.toJson(),
        if (includeData) 'records': records,
      });
  Future<void> restore(String raw) async {
    if (running) throw StateError('请等待当前动作执行完成后再恢复备份');
    final j = object(jsonDecode(raw));
    if (j['format'] != 'empty-backup' || j['version'] != 1) {
      throw const FormatException('不是受支持的备份');
    }
    final next = AppDefinition.fromJson(j['app']);
    next.validateReferences();
    final data = j.containsKey('records')
        ? AppStore.parseRecords(j['records'])
        : _previewData ?? records;
    await store.saveAll(next, data);
    if (preview) endPreview();
    app = next;
    records = data;
    _undo.clear();
    _redo.clear();
    forms.clear();
    variables.clear();
    animationRuns.clear();
    routes
      ..clear()
      ..add(RouteFrame(app.homePageId));
    selectedId = null;
    editing = false;
    error = null;
    notice = null;
    formRevision++;
    notifyListeners();
  }

  void removeAnimationReferences(Set<String> ids) {
    void clean(List<AppAction> list) {
      list.removeWhere(
        (a) => a.type == 'animate' && ids.contains(a.args['target']),
      );
      for (final a in list) {
        clean(a.yes);
        clean(a.no);
      }
    }

    for (final n in app.allNodes) {
      for (final list in n.events.values) {
        clean(list);
      }
    }
  }

  void deleteNode(String id) {
    final removed = app.node(id);
    if (removed == null) return;
    change((app) {
      removeAnimationReferences(removed.descendants.map((n) => n.id).toSet());
      siblings(id).removeWhere((n) => n.id == id);
      if (selectedId != null &&
          removed.descendants.any((n) => n.id == selectedId)) {
        selectedId = null;
      }
    });
  }
}
