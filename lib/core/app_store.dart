import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_model.dart';

class AppStore {
  static const snapshotKey = 'app_snapshot_v1';
  Future<void> _pending = Future.value();
  Future<void> _write(String key, String json) {
    final result = _pending.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(key, json)) throw StateError('本地保存失败');
    });
    _pending = result.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return result;
  }

  Future<void> saveAll(
    AppDefinition app,
    Map<String, List<Map<String, dynamic>>> records,
  ) => _write(
    snapshotKey,
    jsonEncode({'app': app.toJson(), 'records': records}),
  );
  Future<AppDefinition> loadDefinition() async {
    final prefs = await SharedPreferences.getInstance();
    final snapshot = prefs.getString(snapshotKey);
    if (snapshot != null) {
      return AppDefinition.fromJson(object(jsonDecode(snapshot))['app']);
    }
    final app = AppDefinition.blank();
    final legacy = prefs.getString('component_list_data');
    if (legacy != null) {
      app.pages.first.nodes = (jsonDecode(legacy) as List).map((value) {
        final j = object(value);
        return AppNode(
          id: j['id'] as String?,
          text: j['text'] as String? ?? '',
          x: number(j['left'], 10),
          y: number(j['top'], 80),
          width: number(j['width'], 300),
          height: number(j['height'], 90),
          props: {'color': j['colorHex'] ?? '#FFFFFF'},
        );
      }).toList();
      app.pages.first.appBar = prefs.getBool('hasAppBar') ?? false;
      app.pages.first.background =
          prefs.getString('backgroundColor') ?? '#FFFFFF';
      app.primaryColor = prefs.getString('primaryColor') ?? app.primaryColor;
    }
    return app;
  }

  Future<Map<String, List<Map<String, dynamic>>>> loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final snapshot = prefs.getString(snapshotKey);
    if (snapshot != null) {
      return parseRecords(object(jsonDecode(snapshot))['records']);
    }
    return {};
  }

  static Map<String, List<Map<String, dynamic>>> parseRecords(dynamic json) =>
      object(json).map((k, v) {
        final rows = (v as List).map((r) => object(r)).toList();
        final ids = <String>{};
        for (final r in rows) {
          if (r['id'] is! String || !ids.add(r['id'] as String)) {
            throw const FormatException('记录缺少唯一标识');
          }
        }
        return MapEntry(k, rows);
      });
}
