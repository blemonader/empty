import 'package:flutter/material.dart';

class AppBarEditPage extends StatefulWidget {
  final bool initialHasAppBar;
  final Color initialColor;
  final Function(bool, Color) onSave;

  const AppBarEditPage({
    super.key,
    required this.initialHasAppBar,
    required this.initialColor,
    required this.onSave,
  });

  @override
  _AppBarEditPageState createState() => _AppBarEditPageState();
}

class _AppBarEditPageState extends State<AppBarEditPage> {
  late bool _hasAppBar;
  late Color _appBarColor;

  final List<Color> _presetColors = [
    Colors.blue, Colors.red, Colors.green, Colors.purple,
    Colors.orange, Colors.pink, Colors.teal, Colors.indigo,
    Colors.black, Colors.grey, Colors.amber, Colors.cyan,
  ];

  @override
  void initState() {
    super.initState();
    _hasAppBar = widget.initialHasAppBar;
    _appBarColor = widget.initialColor;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("导航栏设置"),
        backgroundColor: _appBarColor,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 开关导航栏
          SwitchListTile(
            title: const Text("显示导航栏"),
            value: _hasAppBar,
            onChanged: (value) {
              setState(() => _hasAppBar = value);
            },
          ),
          
          const SizedBox(height: 32),
          
          // 导航栏颜色选择
          const Text("导航栏颜色"),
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
                  setState(() => _appBarColor = color);
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                    border: _appBarColor == color
                        ? Border.all(color: Colors.blue, width: 3)
                        : null,
                  ),
                ),
              );
            },
          ),
          
          const SizedBox(height: 32),
          
          // 跳转到颜色设置页面
          ElevatedButton(
            onPressed: () {
              // 这里可以跳转到更详细的颜色设置页面
              // Navigator.push(...);
            },
            child: const Text("更多颜色选项"),
          ),
          
          const SizedBox(height: 16),
          
          // 预留按钮位置
          const Text("预留功能按钮："),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: () {
              // 预留功能1
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.grey),
            child: const Text("预留功能1"),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: () {
              // 预留功能2
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.grey),
            child: const Text("预留功能2"),
          ),
          
          const SizedBox(height: 32),
          
          // 保存按钮
          ElevatedButton(
            onPressed: () {
              widget.onSave(_hasAppBar, _appBarColor);
              Navigator.pop(context); // 返回上一页
            },
            child: const Text("保存设置"),
          ),
        ],
      ),
    );
  }
}