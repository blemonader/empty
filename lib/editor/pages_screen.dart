import 'package:flutter/material.dart';
import '../core/app_model.dart';
import '../core/app_controller.dart';
import 'action_editor.dart';
import 'data_tools.dart';

class PagesScreen extends StatefulWidget {
  final AppController controller;
  const PagesScreen({super.key, required this.controller});
  @override
  State<PagesScreen> createState() => _PagesScreenState();
}

class _PagesScreenState extends State<PagesScreen> {
  AppController get c => widget.controller;
  Future<void> edit(AppPage? original) async {
    final page = original == null
        ? AppPage(name: '新页面')
        : AppPage.fromJson(original.toJson());
    var home = c.app.homePageId == page.id;
    final form = GlobalKey<FormState>();
    final result = await showDialog<AppPage>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(original == null ? '新增页面' : '页面设置'),
          content: SizedBox(
            width: 400,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    editField('页面名称', page.name, (v) => page.name = v),
                    choice(
                      '布局',
                      page.layout,
                      {'free': '自由拖拽', 'column': '纵向排列', 'row': '横向排列'},
                      (v) => refresh(() {
                        page.layout = v;
                        page.scrollable = v != 'free';
                      }),
                    ),
                    SwitchListTile(
                      title: const Text('运行时允许页面滚动'),
                      subtitle: const Text('编辑时使用画布箭头查看，手指拖动只操作组件'),
                      value: page.scrollable,
                      onChanged: (v) => refresh(() => page.scrollable = v),
                    ),
                    TextFormField(
                      initialValue: page.background,
                      decoration: const InputDecoration(
                        labelText: '背景颜色 #RRGGBB',
                      ),
                      validator: (v) =>
                          RegExp(
                            r'^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$',
                          ).hasMatch(v ?? '')
                          ? null
                          : '颜色格式有误',
                      onChanged: (v) => page.background = v,
                    ),
                    TextFormField(
                      initialValue: '${page.canvasHeight}',
                      decoration: const InputDecoration(
                        labelText: '开启滚动后的自由画布高度',
                      ),
                      validator: (v) {
                        final n = double.tryParse(v ?? '');
                        return n == null || !n.isFinite || n < 100 || n > 10000
                            ? '请输入 100 到 10000'
                            : null;
                      },
                      onChanged: (v) {
                        final n = double.tryParse(v);
                        if (n != null && n.isFinite) page.canvasHeight = n;
                      },
                    ),
                    SwitchListTile(
                      title: const Text('显示页面标题和返回按钮'),
                      value: page.appBar,
                      onChanged: (v) => refresh(() => page.appBar = v),
                    ),
                    SwitchListTile(
                      title: const Text('设为首页'),
                      value: home,
                      onChanged: (v) => refresh(() => home = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate() &&
                    page.name.trim().isNotEmpty) {
                  Navigator.pop(context, page);
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      c.change((app) {
        final i = app.pages.indexWhere((p) => p.id == result.id);
        if (i < 0) {
          app.pages.add(result);
        } else {
          app.pages[i] = result;
        }
        if (home) app.homePageId = result.id;
      });
      setState(() {});
    }
  }

  Future<void> remove(AppPage page) async {
    if (c.app.pages.length == 1) {
      message('至少保留一个页面');
      return;
    }
    var linked = false;
    void inspect(List<AppAction> actions) {
      for (final a in actions) {
        if (a.type == 'navigate' && a.args['page'] == page.id) linked = true;
        inspect(a.yes);
        inspect(a.no);
      }
    }

    for (final p in c.app.pages.where((p) => p.id != page.id)) {
      for (final n in p.nodes.expand((n) => n.descendants)) {
        for (final actions in n.events.values) {
          inspect(actions);
        }
      }
    }
    if (linked) {
      message('其他页面的动作仍指向此页面，请先修改跳转动作');
      return;
    }
    if (!await confirm(context, '删除页面', '删除“${page.name}”及其组件？可以通过撤销恢复。')) {
      return;
    }
    c.change((app) {
      c.removeAnimationReferences(
        page.nodes.expand((n) => n.descendants).map((n) => n.id).toSet(),
      );
      app.pages.removeWhere((p) => p.id == page.id);
      if (app.homePageId == page.id) app.homePageId = app.pages.first.id;
    });
    c.showPage(c.app.homePageId);
    setState(() {});
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('页面管理')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => edit(null),
      icon: const Icon(Icons.add),
      label: const Text('新增页面'),
    ),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        for (final page in c.app.pages)
          ListTile(
            leading: Icon(
              page.id == c.app.homePageId ? Icons.home : Icons.article_outlined,
            ),
            title: Text(page.name),
            subtitle: Text(
              page.layout == 'free'
                  ? '自由布局'
                  : page.layout == 'column'
                  ? '纵向布局'
                  : '横向布局',
            ),
            onTap: () {
              c.showPage(page.id);
              c.select(null);
              Navigator.pop(context);
            },
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: '页面设置',
                  onPressed: () => edit(page),
                  icon: const Icon(Icons.settings_outlined),
                ),
                IconButton(
                  tooltip: '删除页面',
                  onPressed: () => remove(page),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
