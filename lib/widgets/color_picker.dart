// lib/widgets/color_picker.dart
import 'package:flutter/material.dart';

//本class是颜色选择组件
//在color_setting.dart中被用于选择颜色的组件
//是有状态组件
//重写了createState方法，返回一个状态对象_ColorPickerWidgetState，在状态对象类里重写了build方法。
class ColorPickerWidget extends StatefulWidget {
  final Color initialColor;
  final ValueChanged<Color> onColorChanged;

  const ColorPickerWidget({
    super.key,
    required this.initialColor,
    required this.onColorChanged,
  });

  @override
  _ColorPickerWidgetState createState() => _ColorPickerWidgetState();
}

class _ColorPickerWidgetState extends State<ColorPickerWidget> {
  late Color _selectedColor;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.initialColor;
  }

  // 预设颜色列表
  final List<Color> _presetColors = [
    Colors.red,
    Colors.orange,
    Colors.yellow,
    Colors.green,
    Colors.blue,
    Colors.indigo,
    Colors.purple,
    Colors.pink,
    Colors.black,
    Colors.grey,
    Colors.white,
    Colors.cyan,
    Colors.amber,
    Colors.lime,
    Colors.teal,
    Colors.deepPurple,
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text("选择颜色"),
        const SizedBox(height: 16),
        // 预设颜色网格
        GridView.builder(
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: _presetColors.length,
          itemBuilder: (context, index) {
            final color = _presetColors[index];
            return GestureDetector(
              onTap: () {
                setState(() => _selectedColor = color);
                widget.onColorChanged(color);
              },
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  border: _selectedColor == color
                      ? Border.all(color: Colors.blue, width: 3)
                      : null,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        // 自定义颜色输入
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  labelText: "十六进制颜色",
                  hintText: "#FFC0CB",
                ),
                onChanged: (value) {
                  if (value.length >= 7) {
                    try {
                      final color = Color(
                        int.parse(value.substring(1), radix: 16) + 0xFF000000,
                      );
                      setState(() => _selectedColor = color);
                      widget.onColorChanged(color);
                    } catch (_) {}
                  }
                },
              ),
            ),
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                color: _selectedColor,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
