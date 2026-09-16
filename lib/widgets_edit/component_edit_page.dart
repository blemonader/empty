import 'package:flutter/material.dart';

/// 组件编辑页面：修改文字、修改颜色、删除组件
/// 仿照 AppBarEditPage 的模式
class ComponentEditPage extends StatefulWidget {
  final String initialText;
  final Color initialColor;
  final Function(String, Color) onSave;
  final VoidCallback onDelete;

  const ComponentEditPage({
    super.key,
    required this.initialText,
    required this.initialColor,
    required this.onSave,
    required this.onDelete,
  });

  @override
  _ComponentEditPageState createState() => _ComponentEditPageState();
}

class _ComponentEditPageState extends State<ComponentEditPage> {
  late TextEditingController _textController;
  late Color _componentColor;

  // 预设颜色列表
  final List<Color> _presetColors = [
    Colors.blue,
    Colors.red,
    Colors.green,
    Colors.purple,
    Colors.orange,
    Colors.pink,
    Colors.teal,
    Colors.indigo,
    Colors.black,
    Colors.grey,
    Colors.amber,
    Colors.cyan,
    Colors.yellow,
    Colors.brown,
    Colors.white,
    Colors.lightGreen,
  ];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialText);
    _componentColor = widget.initialColor;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // Color → 十六进制字符串 (用于存储)
  String _colorToHex(Color color) {
    return '#${color.value.toRadixString(16).substring(2).toUpperCase()}';
  }

  // 十六进制字符串 → Color (用于显示)
  Color _hexToColor(String hex) {
    return Color(int.parse(hex.substring(1), radix: 16) + 0xFF000000);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("编辑组件"),
        backgroundColor: _componentColor,
        foregroundColor:
            _componentColor.computeLuminance() > 0.5
                ? Colors.black
                : Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 组件文字输入
          const Text("组件文字"),
          const SizedBox(height: 8),
          TextField(
            controller: _textController,
            onChanged: (value) {
              setState(() {});
            },
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: "请输入组件文字",
            ),
          ),

          const SizedBox(height: 32),

          // 组件颜色选择
          const Text("组件颜色"),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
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
                  setState(() => _componentColor = color);
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                    border: _componentColor.value == color.value
                        ? Border.all(color: Colors.blue, width: 3)
                        : null,
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 32),

          // 删除组件预览
          const Text("预览效果"),
          const SizedBox(height: 8),
          Container(
            height: 100,
            width: double.infinity,
            color: _componentColor,
            child: Center(
              child: Text(
                _textController.text.isEmpty
                    ? "组件文字"
                    : _textController.text,
                style: TextStyle(
                  color: _componentColor.computeLuminance() > 0.5
                      ? Colors.black
                      : Colors.white,
                  fontSize: 18,
                ),
              ),
            ),
          ),

          const SizedBox(height: 32),

          // 保存按钮
          ElevatedButton(
            onPressed: () {
              widget.onSave(
                _textController.text.isEmpty
                    ? widget.initialText
                    : _textController.text,
                _componentColor,
              );
              Navigator.pop(context);
            },
            child: const Text("保存设置"),
          ),

          const SizedBox(height: 16),

          // 删除按钮
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              // 确认删除
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text("删除组件"),
                  content: const Text("确定要删除此组件吗？"),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text("取消"),
                    ),
                    TextButton(
                      onPressed: () {
                        widget.onDelete();
                        Navigator.pop(context); // 关闭确认对话框
                        Navigator.pop(context); // 返回上一页
                      },
                      child: const Text("删除"),
                    ),
                  ],
                ),
              );
            },
            child: const Text("删除组件"),
          ),
        ],
      ),
    );
  }
}
