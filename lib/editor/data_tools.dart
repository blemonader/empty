import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_controller.dart';
import '../core/app_model.dart';
import 'action_editor.dart';

Future<bool> confirm(BuildContext context, String title, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确定'),
          ),
        ],
      ),
    ) ??
    false;

class BackupScreen extends StatefulWidget {
  final AppController controller;
  const BackupScreen({super.key, required this.controller});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  late final text = TextEditingController(
    text: widget.controller.exportBackup(),
  );
  bool data = true, busy = false;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('备份与恢复')),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '复制备份文本并存入自己的文件，即可保存或分享应用。恢复会替换当前应用；包含数据的备份也会替换记录。建议先复制当前完整备份。',
          ),
          SwitchListTile(
            title: const Text('导出时包含用户数据'),
            value: data,
            onChanged: (v) => setState(() {
              data = v;
              text.text = widget.controller.exportBackup(includeData: v);
            }),
          ),
          Expanded(
            child: TextField(
              controller: text,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: const InputDecoration(
                labelText: '备份文本 / 粘贴待恢复备份',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        await Clipboard.setData(ClipboardData(text: text.text));
                        if (mounted) message('备份已复制，请保存到文件');
                      },
                icon: const Icon(Icons.copy),
                label: const Text('复制备份'),
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => setState(
                        () => text.text = widget.controller.exportBackup(
                          includeData: data,
                        ),
                      ),
                child: const Text('重新导出当前应用'),
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!await confirm(
                          context,
                          '恢复备份',
                          '这将替换应用配置及备份中包含的数据。继续？',
                        )) {
                          return;
                        }
                        setState(() => busy = true);
                        try {
                          await widget.controller.restore(text.text);
                          if (mounted) {
                            message('恢复完成');
                            Navigator.pop(this.context);
                          }
                        } catch (e) {
                          if (mounted) message('恢复失败：$e');
                        } finally {
                          if (mounted) setState(() => busy = false);
                        }
                      },
                child: const Text('恢复粘贴的备份'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class CollectionsScreen extends StatefulWidget {
  final AppController controller;
  const CollectionsScreen({super.key, required this.controller});
  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  AppController get c => widget.controller;
  Future<void> edit(DataCollection? original) async {
    var name = original?.name ?? '新集合';
    var fields = original?.fields.join(',') ?? 'title,body';
    String? error;
    final result = await showDialog<DataCollection>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(original == null ? '创建数据集合' : '编辑数据集合'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                editField('集合名称', name, (v) => name = v),
                editField('字段名（英文逗号分隔）', fields, (v) => fields = v),
                const Text('字段用字母开头的英文、数字或下划线。id、createdAt、updatedAt 自动提供。'),
                if (error != null)
                  Text(error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final names = fields
                    .split(',')
                    .map((f) => f.trim())
                    .where((f) => f.isNotEmpty)
                    .toList();
                if (name.trim().isEmpty ||
                    names.isEmpty ||
                    names.toSet().length != names.length ||
                    names.any(
                      (f) =>
                          !RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*$').hasMatch(f) ||
                          ['id', 'createdAt', 'updatedAt'].contains(f),
                    )) {
                  refresh(() => error = '请填写名称及不重复的有效字段');
                  return;
                }
                Navigator.pop(
                  context,
                  DataCollection(
                    id: original?.id,
                    name: name.trim(),
                    fields: names,
                  ),
                );
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      c.change((app) {
        final i = app.collections.indexWhere((s) => s.id == result.id);
        if (i < 0) {
          app.collections.add(result);
        } else {
          app.collections[i] = result;
        }
      });
      setState(() {});
    }
  }

  Future<void> remove(DataCollection collection) async {
    bool linked = false;
    void inspect(List<AppAction> actions) {
      for (final a in actions) {
        if (a.args['collection'] == collection.id) linked = true;
        inspect(a.yes);
        inspect(a.no);
      }
    }

    for (final n in c.app.allNodes) {
      if (n.props['collection'] == collection.id) linked = true;
      for (final actions in n.events.values) {
        inspect(actions);
      }
    }
    if (linked) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('请先移除组件或动作对该集合的引用')));
      }
      return;
    }
    if (!await confirm(context, '删除集合定义', '记录会保留在备份中，删除定义可通过撤销恢复。')) return;
    c.change(
      (app) => app.collections.removeWhere((s) => s.id == collection.id),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('数据集合')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => edit(null),
      icon: const Icon(Icons.add),
      label: const Text('创建集合'),
    ),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('组件通过输入字段、列表绑定和保存动作使用集合。设计撤销不会删除已经写入的记录。'),
        ),
        for (final collection in c.app.collections)
          Card(
            child: ListTile(
              title: Text(collection.name),
              subtitle: Text(
                '${collection.fields.join(', ')} · ${c.records[collection.id]?.length ?? 0} 条记录',
              ),
              onTap: () => edit(collection),
              trailing: IconButton(
                tooltip: '删除集合定义',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => remove(collection),
              ),
            ),
          ),
      ],
    ),
  );
}

class AppSettingsScreen extends StatefulWidget {
  final AppController controller;
  const AppSettingsScreen({super.key, required this.controller});
  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  late String name = widget.controller.app.name,
      color = widget.controller.app.primaryColor;
  final form = GlobalKey<FormState>();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('应用名称与主题'),
      actions: [
        TextButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              widget.controller.change((app) {
                app.name = name;
                app.primaryColor = color;
              });
              Navigator.pop(context);
            }
          },
          child: const Text('保存'),
        ),
      ],
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            initialValue: name,
            decoration: const InputDecoration(labelText: '应用名称'),
            validator: (v) => v == null || v.trim().isEmpty ? '请填写名称' : null,
            onChanged: (v) => name = v,
          ),
          TextFormField(
            initialValue: color,
            decoration: const InputDecoration(labelText: '主题颜色 #RRGGBB'),
            validator: (v) => RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v ?? '')
                ? null
                : '请输入六位颜色',
            onChanged: (v) => color = v,
          ),
        ],
      ),
    ),
  );
}

class GestureDebugScreen extends StatelessWidget {
  final AppController controller;
  const GestureDebugScreen({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('手势识别记录')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Column(
        children: [
          SwitchListTile(
            title: const Text('记录手势（最多 50 条）'),
            value: controller.debugGestures,
            onChanged: controller.setGestureDebug,
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('开启后返回画布操作，再打开此页查看识别计数、位移和时长。仅调试版提供此入口。'),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final line in controller.gestureLog)
                  ListTile(dense: true, title: SelectableText(line)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
