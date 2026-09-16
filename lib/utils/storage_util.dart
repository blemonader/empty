//convert 是dart:convert库中的一个函数，用于将 Dart 对象转换为 JSON 字符串，或者将 JSON 字符串解析为 Dart 对象。
//在这个代码中，我们使用了 jsonEncode 来将组件列表转换为 JSON 字符串，并使用 jsonDecode 来将 JSON 字符串解析回组件列表。
import 'dart:convert';


import 'package:shared_preferences/shared_preferences.dart';

//..表示当前目录的上一级目录。
import '../models/component_model.dart';

class StorageUtil {
  // 存储标识 key（全局唯一，不要重复）
  // Dart要求以_开头的变量是库私有的，外部无法直接访问。
  static const String _componentListKey = "component_list_data";


  static Future<bool> saveComponentList(List<CompModel> list) async {
    final sp = await SharedPreferences.getInstance();
    // 模型列表转 JSON 字符串
    final jsonList = list.map((item) => item.toJson()).toList();
    final jsonStr = jsonEncode(jsonList);
    return await sp.setString(_componentListKey, jsonStr);
  }

  /// 读取本地组件列表
  static Future<List<CompModel>> getComponentList() async {
    final sp = await SharedPreferences.getInstance();
    final jsonStr = sp.getString(_componentListKey);
    // 无数据返回空列表
    if (jsonStr == null || jsonStr.isEmpty) {
      return [];
    }
    // 字符串解析为模型列表
    final jsonList = jsonDecode(jsonStr) as List<dynamic>;
    return jsonList.map((item) => CompModel.fromJson(item)).toList();
  }

  /// 清空所有组件数据
  static Future<bool> clearAllComponent() async {
    final sp = await SharedPreferences.getInstance();
    return await sp.remove(_componentListKey);
  }

  static Future<SharedPreferences> getPrefs() async {
    return await SharedPreferences.getInstance();
  }
}
