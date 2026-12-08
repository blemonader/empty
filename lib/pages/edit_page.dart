import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../core/app_model.dart';
import '../core/app_controller.dart';
import '../core/diary_example.dart';
import '../utils/gesture_sequence.dart';
import '../runtime/app_canvas.dart';
import '../editor/node_editor.dart';
import '../editor/pages_screen.dart';
import '../editor/layers_screen.dart';
import '../editor/data_tools.dart';

class EditPage extends StatefulWidget {
  final AppController? controller;
  const EditPage({super.key, this.controller});
  @override
  State<EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<EditPage> {
  late final c = widget.controller ?? AppController();
  final scaffold = GlobalKey<ScaffoldState>();
  final slides = GestureSequence();
  Offset? edgeStart;
  Duration? edgeTime;
  int? edgePointer;
  @override
  void initState() {
    super.initState();
    c.addListener(changed);
    c.confirmDelete = (message) => confirm(context, '删除记录', message);
    if (c.loading) c.load();
  }

  void changed() {
    if (!mounted) return;
    setState(() {});
    if (c.notice != null) {
      final message = c.notice!;
      c.notice = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      });
    }
  }

  @override
  void dispose() {
    c.confirmDelete = null;
    c.removeListener(changed);
    if (widget.controller == null) c.dispose();
    super.dispose();
  }

  Future<void> properties(AppNode node) async {
    final result = await Navigator.push<AppNode>(
      context,
      MaterialPageRoute(
        builder: (_) => NodeEditor(node: node, app: c.app),
      ),
    );
    if (result != null && mounted) c.replaceNode(result);
  }

  void closeDrawer() {
    if (scaffold.currentState?.isDrawerOpen ?? false) Navigator.pop(context);
  }

  Future<void> addComponent() async {
    closeDrawer();
    if (c.preview) {
      final pageId = c.page.id;
      c.endPreview();
      c.showPage(pageId);
    }
    final type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('添加组件到当前页面或选中容器')),
            for (final entry in componentTypes.entries)
              ListTile(
                title: Text(entry.value),
                trailing: const Icon(Icons.add),
                onTap: () => Navigator.pop(context, entry.key),
              ),
          ],
        ),
      ),
    );
    if (type == null || !mounted) return;
    final selected = c.selected;
    final node = AppNode(
      type: type,
      text: componentTypes[type]!,
      height: type == 'multiline'
          ? 220
          : type == 'list' || type == 'container'
          ? 320
          : 64,
      y: 24 + c.page.nodes.length * 24,
      props: {
        'color': type == 'button' ? '#355C49' : '#FFFFFF',
        'textColor': type == 'button' ? '#FFFFFF' : '#202820',
      },
    );
    if (type == 'input' || type == 'multiline') {
      node.props['field'] = 'field${c.app.allNodes.length + 1}';
    }
    if (type == 'container') node.props['layout'] = 'column';
    if (type == 'list') node.text = '暂无记录';
    c.change((app) {
      if (selected?.type == 'container') {
        app.node(selected!.id)!.children.add(node);
      } else {
        c.page.nodes.add(node);
      }
    });
    c.select(node.id);
  }

  Future<void> openScreen(Widget page) async {
    closeDrawer();
    c.endPreview();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (mounted) setState(() {});
  }

  void preview() {
    closeDrawer();
    FocusManager.instance.primaryFocus?.unfocus();
    c.beginPreview();
  }

  Future<void> example() async {
    closeDrawer();
    if (!await confirm(
      context,
      '加载日记本示例',
      '这会替换当前页面与集合定义，可撤销。已有记录保留。也可以先到备份页面导出当前应用。',
    )) {
      return;
    }
    final demo = diaryExample();
    c.change((app) {
      app.name = demo.name;
      app.homePageId = demo.homePageId;
      app.pages = demo.pages;
      app.collections = demo.collections;
    });
    c.showPage(demo.homePageId);
    c.finish();
  }

  Widget drawer() => Drawer(
    width: 320,
    child: SafeArea(
      child: ListView(
        children: [
          ListTile(
            title: Text(
              c.app.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            subtitle: const Text('编辑你的应用'),
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('布局编辑'),
            onTap: () {
              closeDrawer();
              c.select(null);
            },
          ),
          ListTile(
            leading: const Icon(Icons.add_box_outlined),
            title: const Text('新增组件'),
            onTap: addComponent,
          ),
          ListTile(
            leading: const Icon(Icons.layers_outlined),
            title: const Text('组件层级'),
            onTap: () => openScreen(
              LayersScreen(controller: c, onProperties: properties),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: const Text('页面管理'),
            onTap: () => openScreen(PagesScreen(controller: c)),
          ),
          ListTile(
            leading: const Icon(Icons.storage_outlined),
            title: const Text('数据集合'),
            onTap: () => openScreen(CollectionsScreen(controller: c)),
          ),
          const Divider(),
          for (final page in c.app.pages)
            ListTile(
              dense: true,
              selected: c.route.pageId == page.id,
              leading: Icon(
                page.id == c.app.homePageId
                    ? Icons.home_outlined
                    : Icons.chevron_right,
              ),
              title: Text(page.name),
              onTap: () {
                closeDrawer();
                c.showPage(page.id);
              },
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.play_arrow_outlined),
            title: const Text('从首页预览'),
            onTap: preview,
          ),
          ListTile(
            leading: const Icon(Icons.undo),
            title: const Text('撤销设计修改'),
            enabled: c.canUndo,
            onTap: c.undo,
          ),
          ListTile(
            leading: const Icon(Icons.redo),
            title: const Text('重做设计修改'),
            enabled: c.canRedo,
            onTap: c.redo,
          ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('应用名称与主题'),
            onTap: () => openScreen(AppSettingsScreen(controller: c)),
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('备份与恢复'),
            onTap: () => openScreen(BackupScreen(controller: c)),
          ),
          ListTile(
            leading: const Icon(Icons.save_outlined),
            title: const Text('重新保存'),
            onTap: () async {
              try {
                await c.persist();
                if (mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('已保存')));
                }
              } catch (_) {}
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text('加载日记本示例'),
            onTap: example,
          ),
          if (kDebugMode)
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('手势诊断（调试版）'),
              onTap: () => openScreen(GestureDebugScreen(controller: c)),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              '五次快速右滑打开此面板；五连击组件进入编辑。编辑工具栏中的 ✓ 完成编辑。\n\n自由布局拖动组件主体移动，四边和四角均可缩放。排列布局拖动主体调整顺序。编辑时用画布箭头查看超出屏幕的部分。容器可嵌套，选中容器后添加组件。\n\n运行时业务点击会等待连击结束；预览中保留可见的退出按钮。',
            ),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (c.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (c.error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('应用数据读取失败')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(c.error!),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => openScreen(BackupScreen(controller: c)),
                child: const Text('从备份恢复'),
              ),
            ],
          ),
        ),
      );
    }
    final showBar = c.editing || c.preview || c.page.appBar;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (edgePointer != null) {
          edgePointer = null;
          edgeStart = null;
          slides.reset();
          return;
        }
        if (e.localPosition.dx <= 28) {
          edgePointer = e.pointer;
          edgeStart = e.localPosition;
          edgeTime = e.timeStamp;
        }
      },
      onPointerCancel: (_) {
        edgePointer = null;
        edgeStart = null;
        slides.reset();
      },
      onPointerUp: (e) {
        if (e.pointer != edgePointer || edgeStart == null) return;
        final delta = e.localPosition - edgeStart!;
        final elapsed = e.timeStamp - edgeTime!;
        edgePointer = null;
        edgeStart = null;
        if (delta.dx >= 60 &&
            delta.dx > delta.dy.abs() * 2 &&
            elapsed <= const Duration(milliseconds: 650)) {
          final opened = slides.add(e.timeStamp);
          c.logGesture(
            '右滑 dx=${delta.dx.round()} dy=${delta.dy.round()} ${elapsed.inMilliseconds}ms；${opened ? '打开面板' : '计数 ${slides.count}'}',
          );
          if (opened) {
            FocusManager.instance.primaryFocus?.unfocus();
            scaffold.currentState?.openDrawer();
          }
        } else {
          c.logGesture(
            '右滑无效 dx=${delta.dx.round()} dy=${delta.dy.round()} ${elapsed.inMilliseconds}ms',
          );
          slides.reset();
        }
      },
      child: PopScope(
        canPop: c.routes.length <= 1 && !c.editing && !c.preview,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) {
            if (c.editing) {
              c.finish();
            } else if (c.preview) {
              c.endPreview();
              c.select(null);
            } else {
              c.back();
            }
          }
        },
        child: Scaffold(
          key: scaffold,
          drawerEnableOpenDragGesture: false,
          drawer: drawer(),
          appBar: showBar
              ? AppBar(
                  automaticallyImplyLeading: false,
                  leading: c.editing
                      ? IconButton(
                          tooltip: '编辑面板',
                          icon: const Icon(Icons.menu),
                          onPressed: () => scaffold.currentState?.openDrawer(),
                        )
                      : c.preview
                      ? IconButton(
                          tooltip: '退出预览',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            c.endPreview();
                            c.select(null);
                          },
                        )
                      : c.routes.length > 1
                      ? IconButton(
                          tooltip: '返回',
                          icon: const Icon(Icons.arrow_back),
                          onPressed: c.back,
                        )
                      : null,
                  title: Text(
                    c.editing
                        ? '编辑 · ${c.page.name}'
                        : c.preview
                        ? '预览 · ${c.page.name}'
                        : c.page.name,
                  ),
                  actions: c.editing
                      ? [
                          IconButton(
                            tooltip: '新增组件',
                            onPressed: addComponent,
                            icon: const Icon(Icons.add),
                          ),
                          if (c.selected != null)
                            IconButton(
                              tooltip: '组件属性',
                              onPressed: () => properties(c.selected!),
                              icon: const Icon(Icons.tune),
                            ),
                          PopupMenuButton<String>(
                            tooltip: '编辑操作',
                            icon: const Icon(Icons.more_vert),
                            onSelected: (value) {
                              if (value == 'undo') c.undo();
                              if (value == 'redo') c.redo();
                              if (value == 'layers') {
                                openScreen(
                                  LayersScreen(
                                    controller: c,
                                    onProperties: properties,
                                  ),
                                );
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'undo',
                                enabled: c.canUndo,
                                child: const Text('撤销'),
                              ),
                              PopupMenuItem(
                                value: 'redo',
                                enabled: c.canRedo,
                                child: const Text('重做'),
                              ),
                              const PopupMenuItem(
                                value: 'layers',
                                child: Text('组件层级'),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: '完成编辑',
                            onPressed: c.finish,
                            icon: const Icon(Icons.check),
                          ),
                        ]
                      : null,
                )
              : null,
          body: SafeArea(
            child: AppCanvas(
              key: ValueKey(c.page.id),
              controller: c,
              onProperties: properties,
            ),
          ),
        ),
      ),
    );
  }
}
