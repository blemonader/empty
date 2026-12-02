import 'package:flutter/material.dart';
import '../core/app_model.dart';
import '../core/app_controller.dart';
import 'data_tools.dart';

class LayersScreen extends StatefulWidget {
  final AppController controller;
  final Future<void> Function(AppNode) onProperties;
  const LayersScreen({
    super.key,
    required this.controller,
    required this.onProperties,
  });
  @override
  State<LayersScreen> createState() => _LayersScreenState();
}

class _LayersScreenState extends State<LayersScreen> {
  AppController get c => widget.controller;
  void reorder(AppNode node, int offset) {
    c.change((app) {
      final list = c.siblings(node.id);
      final i = list.indexWhere((n) => n.id == node.id);
      final target = (i + offset).clamp(0, list.length - 1);
      final n = list.removeAt(i);
      list.insert(target, n);
    });
    setState(() {});
  }

  Future<void> move(AppNode node) async {
    final excluded = node.descendants.map((n) => n.id).toSet();
    final containers = c.page.nodes
        .expand((n) => n.descendants)
        .where((n) => n.type == 'container' && !excluded.contains(n.id));
    final destination = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('移动组件到'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'root'),
            child: const Text('当前页面根层级'),
          ),
          for (final n in containers)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, n.id),
              child: Text('容器 · ${n.text}'),
            ),
        ],
      ),
    );
    if (destination == null) return;
    c.change((app) {
      c.siblings(node.id).removeWhere((n) => n.id == node.id);
      if (destination == 'root') {
        c.page.nodes.add(node);
      } else {
        app.node(destination)!.children.add(node);
      }
    });
    setState(() {});
  }

  Widget tile(AppNode node, int depth) => Padding(
    padding: EdgeInsets.only(left: depth * 16.0),
    child: Column(
      children: [
        ListTile(
          selected: c.selectedId == node.id,
          leading: Icon(
            node.locked
                ? Icons.lock_outline
                : node.type == 'container'
                ? Icons.dashboard_outlined
                : Icons.widgets_outlined,
          ),
          title: Text(
            node.text.isEmpty ? componentTypes[node.type]! : node.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(componentTypes[node.type]!),
          onTap: () {
            c.select(node.id);
            Navigator.pop(context);
          },
          trailing: PopupMenuButton<String>(
            tooltip: '组件操作',
            onSelected: (action) async {
              switch (action) {
                case 'properties':
                  await widget.onProperties(node);
                  break;
                case 'copy':
                  c.change((app) {
                    final duplicate = node.copy(freshIds: true);
                    duplicate.x += 16;
                    duplicate.y += 16;
                    c.siblings(node.id).add(duplicate);
                  });
                  break;
                case 'lock':
                  c.change((app) => app.node(node.id)!.locked = !node.locked);
                  break;
                case 'up':
                  reorder(node, -1);
                  break;
                case 'down':
                  reorder(node, 1);
                  break;
                case 'front':
                  c.change((app) {
                    final siblings = c.siblings(node.id);
                    siblings.removeWhere((n) => n.id == node.id);
                    siblings.add(node);
                  });
                  break;
                case 'move':
                  await move(node);
                  break;
                case 'left':
                case 'center':
                case 'right':
                  c.change((app) {
                    final parent = app.allNodes
                        .where(
                          (n) => n.children.any((child) => child.id == node.id),
                        )
                        .firstOrNull;
                    final width = parent?.width ?? c.viewportWidth;
                    node.x = action == 'left'
                        ? 0
                        : action == 'center'
                        ? ((width - node.width) / 2).clamp(0, 4000).toDouble()
                        : (width - node.width).clamp(0, 4000).toDouble();
                  });
                  break;
                case 'delete':
                  if (!mounted) return;
                  if (await confirm(context, '删除组件', '删除此组件及其子组件？可以撤销。')) {
                    c.deleteNode(node.id);
                  }
                  break;
              }
              if (mounted) setState(() {});
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'properties', child: Text('属性与动作')),
              const PopupMenuItem(value: 'copy', child: Text('复制组件')),
              PopupMenuItem(
                value: 'lock',
                child: Text(node.locked ? '解锁' : '锁定'),
              ),
              const PopupMenuItem(value: 'up', child: Text('上移一层 / 向前排列')),
              const PopupMenuItem(value: 'down', child: Text('下移一层 / 向后排列')),
              const PopupMenuItem(value: 'front', child: Text('置于最上层')),
              const PopupMenuItem(value: 'move', child: Text('移入容器 / 移出容器')),
              const PopupMenuItem(value: 'left', child: Text('组件靠左对齐')),
              const PopupMenuItem(value: 'center', child: Text('组件水平居中')),
              const PopupMenuItem(value: 'right', child: Text('组件靠右对齐')),
              const PopupMenuItem(value: 'delete', child: Text('删除')),
            ],
          ),
        ),
        for (final child in node.children) tile(child, depth + 1),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('组件层级 · ${c.page.name}')),
    body: ListView(
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('自由布局中列表末尾位于最上层。排列布局中按此顺序显示。点击组件可选中，菜单可移动到容器。'),
        ),
        for (final node in c.page.nodes) tile(node, 0),
      ],
    ),
  );
}
