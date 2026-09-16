import 'package:flutter/material.dart';
import '../models/component_model.dart';
import '../utils/storage_util.dart';
import '../widgets/color_setting.dart';
import '../widgets/draggable_resizable_widget.dart';
import '../widgets_edit/appbar_edit_page.dart';
import '../widgets_edit/component_edit_page.dart';



// 主页类
class EditPage extends StatefulWidget {
  const EditPage({super.key});

  @override
  State<EditPage> createState() => _EditPageState();
}


class _EditPageState extends State<EditPage> {
  // 内存中的组件列表
  List<CompModel> componentList = [];
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // 滑动触发侧边栏专用
  int _slideCount = 0;
  DateTime? _lastSlideTime; //?表示可以为空
  bool _isStartFromLeftEdge = false;

  // 导航栏相关状态
  bool _hasAppBar = false; // 是否显示导航栏
  Color _appBarColor = Colors.blue; // 导航栏颜色

  @override
  void initState() {
    super.initState();
    // 页面初始化：读取本地数据
    _loadData();
    _loadAppBarSettings(); // 加载导航栏设置
  }

  /// 加载本地所有组件
  Future<void> _loadData() async {
    final list = await StorageUtil.getComponentList();
    setState(() {
      componentList = list;
    });
  }

  /// 新增一个自定义组件
  Future<void> _addNewComponent() async {
    // 构建新组件数据
    final newComp = CompModel(
      text: "动态组件 ${componentList.length + 1}",
      height: 90,
      colorHex: "#FFC0CB", // 浅粉色
    );

    setState(() {
      componentList.add(newComp);
    });

    // 同步保存到本地
    await StorageUtil.saveComponentList(componentList);
  }

  /// 删除指定下标组件
  Future<void> _deleteComponent(int index) async {
    setState(() {
      componentList.removeAt(index);
    });
    // 删除后同步保存
    await StorageUtil.saveComponentList(componentList);
  }

  /// 十六进制颜色字符串 → Flutter Color
  Color _hexToColor(String hex) {
    return Color(int.parse(hex.substring(1), radix: 16) + 0xFF000000);
  }

  /// 加载导航栏设置
  Future<void> _loadAppBarSettings() async {
    final prefs = await StorageUtil.getPrefs();
    setState(() {
      _hasAppBar = prefs.getBool('hasAppBar') ?? false;
      final colorHex = prefs.getString('appBarColor') ?? '#FF2196F3';
      _appBarColor = Color(
        int.parse(colorHex.substring(1), radix: 16) + 0xFF000000,
      );
    });
  }

  /// 保存导航栏设置
  Future<void> _saveAppBarSettings() async {
    final prefs = await StorageUtil.getPrefs();
    await prefs.setBool('hasAppBar', _hasAppBar);
    await prefs.setString(
      'appBarColor',
      '#${_appBarColor.value.toRadixString(16).substring(2).toUpperCase()}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // 滑动开始时记录起始位置
      onHorizontalDragStart: (details) {
        _isStartFromLeftEdge = details.localPosition.dx < 20;
      },
      // 滑动结束时判断方向和计数
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        final isRightSlide = velocity > 0;

        if (_isStartFromLeftEdge && isRightSlide) {
          final now = DateTime.now();

          // BUG 修复：必须先判断是否超时，再决定计数
          if (_lastSlideTime != null) {
            // 距离上一次超过 1 秒 → 重置计数
            if (now.difference(_lastSlideTime!).inMilliseconds > 1000) {
              _slideCount = 0;
            }
          }

          // 每次有效滑动都 +1
          _slideCount++;
          _lastSlideTime = now;

          // 达到 3 次就打开
          if (_slideCount >= 3) {
            _slideCount = 0;
            _lastSlideTime = null; // 重置
            _scaffoldKey.currentState?.openDrawer();
          }
        }
      },
      child: Scaffold(
        key: _scaffoldKey,

        // 根据状态动态渲染导航栏
        appBar: _hasAppBar
            ? AppBar(
                title: const Text("自定义组件编辑器"),
                backgroundColor: _appBarColor, // 使用自定义颜色
                automaticallyImplyLeading: false,
              )
            : null,
        body: SizedBox(
          // 确保手势检测区域覆盖整个屏幕
          width: double.infinity,
          height: double.infinity,
          // 动态渲染组件
          child: componentList.isEmpty
              ? Center(
                  /*child: Text(
                    "_lastSlideTime: $_lastSlideTime _slideCount: $_slideCount",
                  ),*/
                )
              : Stack(
                  fit: StackFit.expand,
                  children: componentList.asMap().entries.map((entry) {
                    int index = entry.key;
                    CompModel model = entry.value;
                    return DraggableResizableWidget(
                      model: model,
                      index: index,
                      //自定义的回调函数，由draggable_resizable_widget.dart中的组件调用
                      //传入修改后的组件数据newModel和组件下标idx，来更新组件列表和保存到本地
                      onUpdate: (idx, newModel) async {
                        setState(() {
                          componentList[idx] = newModel;
                        });
                        await StorageUtil.saveComponentList(componentList);
                      },
                      onDelete: (idx) async {
                        setState(() {
                          componentList.removeAt(idx);
                        });
                        await StorageUtil.saveComponentList(componentList);
                      },
                      // 双指缩放：打开组件编辑页面
                      onOpenEdit: (idx, compModel) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ComponentEditPage(
                              initialText: compModel.text,
                              initialColor: _hexToColor(compModel.colorHex),
                              onSave: (newText, newColor) {
                                final newColorHex =
                                    '#${newColor.value.toRadixString(16).substring(2).toUpperCase()}';
                                setState(() {
                                  componentList[idx] = CompModel(
                                    text: newText,
                                    height: compModel.height,
                                    colorHex: newColorHex,
                                    left: compModel.left,
                                    top: compModel.top,
                                    width: compModel.width,
                                  );
                                });
                                StorageUtil.saveComponentList(componentList);
                              },
                              onDelete: () async {
                                setState(() {
                                  componentList.removeAt(idx);
                                });
                                await StorageUtil.saveComponentList(
                                  componentList,
                                );
                              },
                            ),
                          ),
                        );
                      },
                    );
                  }).toList(),
                  //转成map再转回list，是为了在map里拿到组件的下标index，来传给组件以便修改和删除时知道修改哪个组件
                  //entries.map((参数) => 组件).toList()是map的遍历方法，参数是一个键值对，包含了index和组件数据model，通过参数.key和参数.value来访问它们
                ),
        ),

        // 左侧导航栏
        drawer: Drawer(
          width: 160, // 自定义Drawer宽度（Flutter 3.10+ 支持直接设置宽度）
          elevation: 0, // 无阴影
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              //对齐方式：起始边对齐（左对齐）
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const SizedBox(height: 40),
                GestureDetector(
                  onDoubleTap: () {
                    // 双击进入导航栏编辑页面
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AppBarEditPage(
                          initialHasAppBar: _hasAppBar,
                          initialColor: _appBarColor,
                          onSave: (newHasAppBar, newColor) {
                            setState(() {
                              _hasAppBar = newHasAppBar;
                              _appBarColor = newColor;
                            });
                            _saveAppBarSettings();
                          },
                        ),
                      ),
                    );
                  },
                  child: ListTile(
                    title: _hasAppBar
                        ? const Text("取消导航栏")
                        : const Text("开启导航栏"),
                    onTap: () {
                      setState(() => _hasAppBar = !_hasAppBar);
                      _saveAppBarSettings(); // 保存到本地
                    },
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero, // 去掉默认内边距
                  //leading: const Icon(Icons.home),
                  title: const Text("新增组件"),
                  onTap: _addNewComponent,
                ),
                // 在 edit_page.dart 的 Drawer 中添加
                ListTile(
                  title: const Text("颜色设置"),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ColorSettingsPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        drawerEnableOpenDragGesture: false, // 禁止边缘滑动打开抽屉，改为自定义的滑动触发方式
      ),
    );
  }
}
