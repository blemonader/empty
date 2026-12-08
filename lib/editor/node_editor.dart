import 'package:flutter/material.dart';
import '../core/app_model.dart';
import 'action_editor.dart';

class NodeEditor extends StatefulWidget {
  final AppNode node;
  final AppDefinition app;
  const NodeEditor({super.key, required this.node, required this.app});
  @override
  State<NodeEditor> createState() => _NodeEditorState();
}

class _NodeEditorState extends State<NodeEditor> {
  late final n = widget.node.copy();
  final form = GlobalKey<FormState>();
  Widget prop(
    String key,
    String label, {
    String fallback = '',
    int lines = 1,
  }) => editField(
    label,
    n.prop(key, fallback),
    (v) => n.props[key] = v,
    lines: lines,
  );
  Widget numeric(
    String label,
    double initial,
    void Function(double) update, {
    double min = 0,
    double max = 10000,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: TextFormField(
      initialValue: '$initial',
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: (v) {
        final d = double.tryParse(v ?? '');
        return d == null || !d.isFinite || d < min || d > max
            ? '请输入 $min 到 $max 之间的数值'
            : null;
      },
      onChanged: (v) {
        final d = double.tryParse(v);
        if (d != null && d.isFinite && d >= min && d <= max) update(d);
      },
    ),
  );
  Widget color(String key, String label, String fallback) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: TextFormField(
      initialValue: n.prop(key, fallback),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        hintText: '#FFFFFF',
      ),
      validator: (v) =>
          RegExp(r'^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(v ?? '')
          ? null
          : '请输入 #RRGGBB 或 #AARRGGBB',
      onChanged: (v) => n.props[key] = v,
    ),
  );
  Future<void> events(String event) async {
    final result = await Navigator.push<List<AppAction>>(
      context,
      MaterialPageRoute(
        builder: (_) => ActionListEditor(
          actions: n.events[event] ?? [],
          app: widget.app,
          title: eventNames[event]!,
        ),
      ),
    );
    if (result != null) {
      setState(() {
        if (result.isEmpty) {
          n.events.remove(event);
        } else {
          n.events[event] = result;
        }
      });
    }
  }

  static const eventNames = {
    'tap': '单击',
    'doubleTap': '双击',
    'longPress': '长按',
    'change': '输入变化',
    'itemTap': '点击列表项',
    'itemDoubleTap': '双击列表项',
  };
  @override
  Widget build(BuildContext context) {
    final anim = object(n.props['animation'] ?? {});
    void animation(String key, dynamic value) {
      final a = object(n.props['animation'] ?? {});
      a[key] = value;
      n.props['animation'] = a;
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${componentTypes[n.type]}属性'),
          actions: [
            TextButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(context, n);
              },
              child: const Text('保存组件'),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: '外观与数据'),
              Tab(text: '动作'),
              Tab(text: '动画'),
            ],
          ),
        ),
        body: Form(
          key: form,
          child: TabBarView(
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  editField(
                    n.type == 'input' || n.type == 'multiline'
                        ? '输入提示'
                        : '显示文字（支持模板）',
                    n.text,
                    (v) => n.text = v,
                    lines: 2,
                  ),
                  color('color', '背景颜色', '#FFFFFF'),
                  color('textColor', '文字颜色', '#202820'),
                  numeric(
                    '文字大小',
                    n.numeric('fontSize', 16),
                    (v) => n.props['fontSize'] = v,
                    min: 8,
                    max: 72,
                  ),
                  numeric(
                    '圆角',
                    n.numeric('radius', 0),
                    (v) => n.props['radius'] = v,
                    max: 100,
                  ),
                  choice('文字对齐', n.prop('align', 'start'), {
                    'start': '左对齐',
                    'center': '居中',
                  }, (v) => n.props['align'] = v),
                  numeric('横坐标', n.x, (v) => n.x = v, max: 4000),
                  numeric('纵坐标', n.y, (v) => n.y = v),
                  numeric(
                    '宽度',
                    n.width,
                    (v) => n.width = v,
                    min: 40,
                    max: 4000,
                  ),
                  numeric('高度', n.height, (v) => n.height = v, min: 48),
                  SwitchListTile(
                    title: const Text('锁定位置与大小'),
                    value: n.locked,
                    onChanged: (v) => setState(() => n.locked = v),
                  ),
                  SwitchListTile(
                    title: const Text('在纵向排列中铺满宽度'),
                    value: n.props['stretch'] != false,
                    onChanged: (v) => setState(() => n.props['stretch'] = v),
                  ),
                  if (['input', 'multiline'].contains(n.type))
                    prop('field', '输入字段名', fallback: n.id),
                  if (n.type == 'container')
                    choice('容器布局', n.prop('layout', 'column'), {
                      'column': '纵向排列（可滚动）',
                      'row': '横向排列（可滚动）',
                      'free': '自由布局',
                    }, (v) => n.props['layout'] = v),
                  if (n.type == 'list') ...[
                    prop('source', '查询变量来源（可选，如 {{var.results}}）'),
                    choice('数据集合', n.prop('collection'), {
                      for (final c in widget.app.collections) c.id: c.name,
                    }, (v) => n.props['collection'] = v),
                    prop('title', '列表标题模板', fallback: '{{item.title}}'),
                    prop('subtitle', '列表摘要模板', fallback: '{{item.body}}'),
                    prop('filterField', '筛选字段（留空显示全部）'),
                    prop('filterValue', '筛选值（支持模板）'),
                  ],
                  const Text(
                    '模板示例：{{input.title}} 为同页输入，{{record.title}} 为传入记录，{{var.name}} 为变量。',
                  ),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    '运行时的单击/双击会等待 900ms 连击结束，以便五连击优先进入编辑。预览中等待 300ms。',
                  ),
                  for (final event in [
                    'tap',
                    'doubleTap',
                    'longPress',
                    if (['input', 'multiline'].contains(n.type)) 'change',
                    if (n.type == 'list') ...'itemTap,itemDoubleTap'.split(','),
                  ])
                    ListTile(
                      title: Text(eventNames[event]!),
                      subtitle: Text('${n.events[event]?.length ?? 0} 个动作'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => events(event),
                    ),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  choice(
                    '动画类型',
                    n.prop('animationType'),
                    {
                      '': '无动画',
                      'fade': '透明度',
                      'scale': '缩放',
                      'rotate': '旋转（度）',
                      'moveX': '水平移动',
                      'moveY': '垂直移动',
                    },
                    (v) => setState(() => n.props['animationType'] = v),
                  ),
                  choice(
                    '触发方式',
                    n.prop('animationTrigger', 'appear'),
                    {
                      'appear': '进入页面',
                      'tap': '单击',
                      'doubleTap': '双击',
                      'action': '由动作触发',
                    },
                    (v) => n.props['animationTrigger'] = v,
                  ),
                  numeric(
                    '起始值',
                    number(anim['from'], 0),
                    (v) => animation('from', v),
                    min: -1000,
                    max: 1000,
                  ),
                  numeric(
                    '结束值',
                    number(anim['to'], 1),
                    (v) => animation('to', v),
                    min: -1000,
                    max: 1000,
                  ),
                  numeric(
                    '时长（毫秒）',
                    number(anim['duration'], 500),
                    (v) => animation('duration', v),
                    min: 100,
                    max: 10000,
                  ),
                  choice('曲线', n.prop('curve', 'ease'), {
                    'ease': '平滑',
                    'linear': '匀速',
                    'bounce': '弹跳',
                  }, (v) => n.props['curve'] = v),
                  SwitchListTile(
                    title: const Text('往返重复'),
                    value: anim['repeat'] == true,
                    onChanged: (v) => setState(() => animation('repeat', v)),
                  ),
                  const Text(
                    '透明度通常为 0 → 1；缩放通常为 0.8 → 1；旋转单位为度；位移单位为逻辑像素。布局编辑中暂停动画。',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
