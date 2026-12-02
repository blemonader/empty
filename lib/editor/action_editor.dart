import 'package:flutter/material.dart';
import '../core/app_model.dart';

Widget editField(
  String label,
  String initial,
  ValueChanged<String> onChanged, {
  int lines = 1,
  String? hint,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: TextFormField(
    initialValue: initial,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
    ),
    maxLines: lines,
    onChanged: onChanged,
  ),
);
Widget choice(
  String label,
  String value,
  Map<String, String> options,
  ValueChanged<String> changed,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: DropdownButtonFormField<String>(
    initialValue: options.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: options.entries
        .map(
          (e) => DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: (v) {
      if (v != null) changed(v);
    },
  ),
);

class ActionListEditor extends StatefulWidget {
  final List<AppAction> actions;
  final AppDefinition app;
  final String title;
  const ActionListEditor({
    super.key,
    required this.actions,
    required this.app,
    this.title = '动作链',
  });
  @override
  State<ActionListEditor> createState() => _ActionListEditorState();
}

class _ActionListEditorState extends State<ActionListEditor> {
  late final actions = widget.actions
      .map((a) => AppAction.fromJson(a.toJson()))
      .toList();
  Future<void> edit(int index) async {
    final result = await Navigator.push<AppAction>(
      context,
      MaterialPageRoute(
        builder: (_) => ActionEditor(action: actions[index], app: widget.app),
      ),
    );
    if (result != null) setState(() => actions[index] = result);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, actions),
          child: const Text('保存动作'),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '按顺序执行。校验失败或保存失败会中止后续动作。模板可引用 {{input.title}}、{{record.id}}、{{item.title}}、{{var.name}} 和 {{now}}。',
        ),
        for (var i = 0; i < actions.length; i++)
          Card(
            child: ListTile(
              title: Text('${i + 1}. ${actionTypes[actions[i].type]}'),
              subtitle: Text(
                actions[i].args.toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => edit(i),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: '上移',
                    onPressed: i == 0
                        ? null
                        : () => setState(() {
                            final a = actions.removeAt(i);
                            actions.insert(i - 1, a);
                          }),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: '删除动作',
                    onPressed: () => setState(() => actions.removeAt(i)),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          ),
        FilledButton.icon(
          onPressed: () async {
            final result = await Navigator.push<AppAction>(
              context,
              MaterialPageRoute(
                builder: (_) => ActionEditor(
                  action: AppAction('navigate'),
                  app: widget.app,
                ),
              ),
            );
            if (result != null) setState(() => actions.add(result));
          },
          icon: const Icon(Icons.add),
          label: const Text('添加动作'),
        ),
      ],
    ),
  );
}

class ActionEditor extends StatefulWidget {
  final AppAction action;
  final AppDefinition app;
  const ActionEditor({super.key, required this.action, required this.app});
  @override
  State<ActionEditor> createState() => _ActionEditorState();
}

class _ActionEditorState extends State<ActionEditor> {
  late AppAction action = AppAction.fromJson(widget.action.toJson());
  final formKey = GlobalKey<FormState>();
  String getArg(String key, [String fallback = '']) =>
      '${action.args[key] ?? fallback}';
  Widget field(
    String key,
    String label, {
    String fallback = '',
    int lines = 1,
  }) => editField(
    label,
    getArg(key, fallback),
    (v) => action.args[key] = v,
    lines: lines,
  );
  Widget collection() => choice('数据集合', getArg('collection'), {
    for (final c in widget.app.collections) c.id: c.name,
  }, (v) => setState(() => action.args['collection'] = v));
  Future<void> branch(bool yes) async {
    final result = await Navigator.push<List<AppAction>>(
      context,
      MaterialPageRoute(
        builder: (_) => ActionListEditor(
          actions: yes ? action.yes : action.no,
          app: widget.app,
          title: yes ? '条件成立时' : '条件不成立时',
        ),
      ),
    );
    if (result != null) {
      setState(() {
        if (yes) {
          action.yes = result;
        } else {
          action.no = result;
        }
      });
    }
  }

  void save() {
    if (action.type == 'navigate' &&
        !widget.app.pages.any((p) => p.id == getArg('page'))) {
      message('请选择目标页面');
      return;
    }
    if (['save', 'delete', 'query'].contains(action.type) &&
        !widget.app.collections.any((c) => c.id == getArg('collection'))) {
      message('请先创建并选择数据集合');
      return;
    }
    if (['set', 'query'].contains(action.type) &&
        getArg('name').trim().isEmpty) {
      message('请填写变量名');
      return;
    }
    if (action.type == 'animate' && widget.app.node(getArg('target')) == null) {
      message('请选择目标组件');
      return;
    }
    Navigator.pop(context, action);
  }

  void message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));
  @override
  Widget build(BuildContext context) {
    final fields = object(action.args['fields'] ?? {});
    final schema = widget.app.collections
        .where((c) => c.id == getArg('collection'))
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('配置动作'),
        actions: [TextButton(onPressed: save, child: const Text('完成'))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          choice(
            '动作类型',
            action.type,
            actionTypes,
            (v) => setState(() => action = AppAction(v)),
          ),
          KeyedSubtree(
            key: ValueKey(action.type),
            child: Column(
              children: [
                if (action.type == 'navigate')
                  choice('目标页面', getArg('page'), {
                    for (final p in widget.app.pages) p.id: p.name,
                  }, (v) => action.args['page'] = v),
                if (['save', 'delete', 'query'].contains(action.type))
                  collection(),
                if (action.type == 'save') ...[
                  field('id', '记录 ID（留空自动新建/更新当前记录）'),
                  const Text('每个字段填写来源模板；留空使用同名输入框。'),
                  if (schema != null)
                    for (final name in schema.fields)
                      KeyedSubtree(
                        key: ValueKey('${schema.id}-$name'),
                        child: editField(
                          '字段 $name',
                          '${fields[name] ?? '{{input.$name}}'}',
                          (v) {
                            final mapping = object(action.args['fields'] ?? {});
                            mapping[name] = v;
                            action.args['fields'] = mapping;
                          },
                        ),
                      ),
                ],
                if (action.type == 'delete') field('id', '记录 ID（留空使用当前记录）'),
                if (['set', 'query'].contains(action.type))
                  field('name', '变量名'),
                if (['set', 'validate', 'condition'].contains(action.type))
                  field('value', '值或模板'),
                if (action.type == 'query') ...[
                  field('field', '筛选字段（留空查询全部）'),
                  field('equals', '等于（支持模板）'),
                ],
                if (['message', 'validate'].contains(action.type))
                  field('message', action.type == 'validate' ? '失败提示' : '提示内容'),
                if (action.type == 'condition') ...[
                  choice(
                    '判断方式',
                    getArg('operator', 'equals'),
                    {'equals': '等于', 'notEmpty': '非空'},
                    (v) => setState(() => action.args['operator'] = v),
                  ),
                  if (getArg('operator') != 'notEmpty') field('equals', '比较值'),
                  ListTile(
                    title: Text('成立：${action.yes.length} 个动作'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => branch(true),
                  ),
                  ListTile(
                    title: Text('不成立：${action.no.length} 个动作'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => branch(false),
                  ),
                ],
                if (action.type == 'animate')
                  choice('目标组件', getArg('target'), {
                    for (final n in widget.app.allNodes)
                      n.id: '${componentTypes[n.type]} · ${n.text}',
                  }, (v) => action.args['target'] = v),
                if (action.type == 'back') const Text('返回上一个页面，首页上不执行返回。'),
                if (action.type == 'newRecord')
                  const Text('清除当前记录上下文与表单，通常放在“跳转到新建页”之前。'),
                if (action.type == 'clearForm')
                  const Text('清空当前页面输入值，保留当前记录 ID。'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
