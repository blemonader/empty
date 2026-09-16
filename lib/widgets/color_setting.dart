// lib/pages/color_settings_page.dart
import 'package:flutter/material.dart';
import '../widgets/color_picker.dart';
import '../utils/storage_util.dart';

class ColorSettingsPage extends StatefulWidget {
  const ColorSettingsPage({super.key});

  @override
  _ColorSettingsPageState createState() => _ColorSettingsPageState();
}

class _ColorSettingsPageState extends State<ColorSettingsPage> {
  Color _appBarColor = Colors.blue;
  Color _backgroundColor = Colors.white;
  Color _primaryColor = Colors.blue;

  @override
  void initState() {
    super.initState();
    _loadColors();
  }

  Future<void> _loadColors() async {
    // 从本地存储读取颜色设置
    final prefs = await StorageUtil.getPrefs();
    setState(() {
      _appBarColor = _parseColor(prefs.getString('appBarColor') ?? '#FF5F5F5F');
      _backgroundColor = _parseColor(
        prefs.getString('backgroundColor') ?? '#FFFFFFFF',
      );
      _primaryColor = _parseColor(
        prefs.getString('primaryColor') ?? '#FF2196F3',
      );
    });
  }

  Future<void> _saveColors() async {
    final prefs = await StorageUtil.getPrefs();
    await prefs.setString('appBarColor', _colorToHex(_appBarColor));
    await prefs.setString('backgroundColor', _colorToHex(_backgroundColor));
    await prefs.setString('primaryColor', _colorToHex(_primaryColor));
  }

  Color _parseColor(String hex) {
    return Color(int.parse(hex.substring(1), radix: 16) + 0xFF000000);
  }

  String _colorToHex(Color color) {
    return '#${color.value.toRadixString(16).substring(2).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("颜色设置"), backgroundColor: _appBarColor),
      body: Container(
        color: _backgroundColor,
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            const SizedBox(height: 16),
            const Text("导航栏颜色"),
            ColorPickerWidget(
              initialColor: _appBarColor,
              onColorChanged: (color) => setState(() => _appBarColor = color),
            ),
            const SizedBox(height: 32),
            const Text("背景颜色"),
            ColorPickerWidget(
              initialColor: _backgroundColor,
              onColorChanged: (color) =>
                  setState(() => _backgroundColor = color),
            ),
            const SizedBox(height: 32),
            const Text("主题颜色"),
            ColorPickerWidget(
              initialColor: _primaryColor,
              onColorChanged: (color) => setState(() => _primaryColor = color),
            ),
            const SizedBox(height: 32),
            ElevatedButton(onPressed: _saveColors, child: const Text("保存设置")),
          ],
        ),
      ),
    );
  }
}
