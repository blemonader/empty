import 'dart:convert';

String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_serial++}';
int _serial = 0;
Map<String, dynamic> object(dynamic value) =>
    Map<String, dynamic>.from(value as Map);
double number(dynamic value, double fallback) {
  if (value == null) return fallback;
  final result = (value as num).toDouble();
  if (!result.isFinite) throw const FormatException('尺寸必须是有限数值');
  return result;
}

const componentTypes = {
  'text': '文本',
  'button': '按钮',
  'input': '输入框',
  'multiline': '多行输入',
  'list': '数据列表',
  'container': '容器',
};
const actionTypes = {
  'navigate': '跳转页面',
  'back': '返回',
  'set': '设置变量',
  'clearForm': '清空当前表单',
  'newRecord': '开始新记录',
  'validate': '必填校验',
  'save': '保存记录',
  'delete': '删除记录',
  'query': '查询记录到变量',
  'message': '显示提示',
  'condition': '条件分支',
  'animate': '播放动画',
};

class AppAction {
  String type;
  Map<String, dynamic> args;
  List<AppAction> yes;
  List<AppAction> no;
  AppAction(
    this.type, {
    Map<String, dynamic>? args,
    List<AppAction>? yes,
    List<AppAction>? no,
  }) : args = args ?? {},
       yes = yes ?? [],
       no = no ?? [];
  Map<String, dynamic> toJson() => {
    'type': type,
    'args': args,
    'yes': yes.map((e) => e.toJson()).toList(),
    'no': no.map((e) => e.toJson()).toList(),
  };
  factory AppAction.fromJson(dynamic json) {
    final j = object(json);
    if (!actionTypes.containsKey(j['type'])) {
      throw const FormatException('未知动作');
    }
    return AppAction(
      j['type'] as String,
      args: object(j['args'] ?? {}),
      yes: (j['yes'] as List? ?? []).map(AppAction.fromJson).toList(),
      no: (j['no'] as List? ?? []).map(AppAction.fromJson).toList(),
    );
  }
}

class AppNode {
  String id;
  String type;
  String text;
  double x, y, width, height;
  bool locked;
  Map<String, dynamic> props;
  Map<String, List<AppAction>> events;
  List<AppNode> children;
  AppNode({
    String? id,
    this.type = 'text',
    this.text = '文本',
    this.x = 16,
    this.y = 24,
    this.width = 300,
    this.height = 64,
    this.locked = false,
    Map<String, dynamic>? props,
    Map<String, List<AppAction>>? events,
    List<AppNode>? children,
  }) : id = id ?? newId(),
       props = props ?? {},
       events = events ?? {},
       children = children ?? [];
  String prop(String name, [String fallback = '']) =>
      '${props[name] ?? fallback}';
  double numeric(String name, double fallback) => number(props[name], fallback);
  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'text': text,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
    'locked': locked,
    'props': props,
    'events': events.map(
      (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()),
    ),
    'children': children.map((e) => e.toJson()).toList(),
  };
  factory AppNode.fromJson(dynamic json) {
    final j = object(json);
    if (!componentTypes.containsKey(j['type'])) {
      throw const FormatException('未知组件类型');
    }
    return AppNode(
      id: j['id'] as String,
      type: j['type'] as String,
      text: j['text'] as String? ?? '',
      x: number(j['x'], 0),
      y: number(j['y'], 0),
      width: number(j['width'], 300).clamp(40, 4000).toDouble(),
      height: number(j['height'], 64).clamp(40, 10000).toDouble(),
      locked: j['locked'] as bool? ?? false,
      props: object(j['props'] ?? {}),
      events: object(j['events'] ?? {}).map(
        (k, v) => MapEntry(k, (v as List).map(AppAction.fromJson).toList()),
      ),
      children: (j['children'] as List? ?? []).map(AppNode.fromJson).toList(),
    );
  }
  Iterable<AppNode> get descendants sync* {
    yield this;
    for (final c in children) {
      yield* c.descendants;
    }
  }

  AppNode copy({bool freshIds = false}) {
    final result = AppNode.fromJson(toJson());
    if (freshIds) {
      final remap = <String, String>{};
      for (final n in result.descendants) {
        final old = n.id;
        n.id = newId();
        remap[old] = n.id;
      }
      void actions(List<AppAction> list) {
        for (final action in list) {
          if (action.type == 'animate' &&
              remap.containsKey(action.args['target'])) {
            action.args['target'] = remap[action.args['target']];
          }
          actions(action.yes);
          actions(action.no);
        }
      }

      for (final n in result.descendants) {
        for (final list in n.events.values) {
          actions(list);
        }
      }
    }
    return result;
  }
}

class AppPage {
  String id, name, layout, background;
  bool appBar;
  bool scrollable;
  double canvasHeight;
  List<AppNode> nodes;
  AppPage({
    String? id,
    this.name = '首页',
    this.layout = 'free',
    this.background = '#FFFFFF',
    this.appBar = false,
    bool? scrollable,
    this.canvasHeight = 900,
    List<AppNode>? nodes,
  }) : scrollable = scrollable ?? layout != 'free',
       id = id ?? newId(),
       nodes = nodes ?? [];
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'layout': layout,
    'background': background,
    'appBar': appBar,
    'scrollable': scrollable,
    'canvasHeight': canvasHeight,
    'nodes': nodes.map((n) => n.toJson()).toList(),
  };
  factory AppPage.fromJson(dynamic json) {
    final j = object(json);
    final layout = j['layout'] as String? ?? 'free';
    if (!['free', 'column', 'row'].contains(layout)) {
      throw const FormatException('未知布局');
    }
    return AppPage(
      id: j['id'] as String,
      name: j['name'] as String,
      layout: layout,
      background: j['background'] as String? ?? '#FFFFFF',
      appBar: j['appBar'] as bool? ?? false,
      scrollable: j['scrollable'] as bool? ?? layout != 'free',
      canvasHeight: number(j['canvasHeight'], 900).clamp(100, 10000).toDouble(),
      nodes: (j['nodes'] as List).map(AppNode.fromJson).toList(),
    );
  }
}

class DataCollection {
  String id, name;
  List<String> fields;
  DataCollection({String? id, required this.name, List<String>? fields})
    : id = id ?? newId(),
      fields = fields ?? ['title', 'body'];
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'fields': fields};
  factory DataCollection.fromJson(dynamic json) {
    final j = object(json);
    return DataCollection(
      id: j['id'] as String,
      name: j['name'] as String,
      fields: List<String>.from(j['fields'] as List),
    );
  }
}

class AppDefinition {
  static const version = 1;
  String name, homePageId;
  String primaryColor;
  List<AppPage> pages;
  List<DataCollection> collections;
  AppDefinition({
    this.name = '我的应用',
    this.primaryColor = '#355C49',
    required this.homePageId,
    required this.pages,
    List<DataCollection>? collections,
  }) : collections = collections ?? [];
  factory AppDefinition.blank() {
    final p = AppPage();
    return AppDefinition(homePageId: p.id, pages: [p]);
  }
  Iterable<AppNode> get allNodes =>
      pages.expand((p) => p.nodes.expand((n) => n.descendants));
  AppNode? node(String id) {
    for (final n in allNodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  AppPage page(String id) => pages.firstWhere((p) => p.id == id);
  Map<String, dynamic> toJson() => {
    'version': version,
    'name': name,
    'primaryColor': primaryColor,
    'homePageId': homePageId,
    'pages': pages.map((p) => p.toJson()).toList(),
    'collections': collections.map((c) => c.toJson()).toList(),
  };
  factory AppDefinition.fromJson(dynamic json) {
    final j = object(json);
    if (j['version'] != version) throw const FormatException('不支持此配置版本');
    final result = AppDefinition(
      name: j['name'] as String,
      primaryColor: j['primaryColor'] as String? ?? '#355C49',
      homePageId: j['homePageId'] as String,
      pages: (j['pages'] as List).map(AppPage.fromJson).toList(),
      collections: (j['collections'] as List)
          .map(DataCollection.fromJson)
          .toList(),
    );
    void color(String value) {
      if (!RegExp(r'^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(value)) {
        throw const FormatException('颜色格式有误');
      }
    }

    color(result.primaryColor);
    for (final page in result.pages) {
      color(page.background);
    }
    for (final node in result.allNodes) {
      for (final key in ['color', 'textColor']) {
        if (node.props.containsKey(key)) color(node.prop(key));
      }
      for (final key in ['fontSize', 'radius']) {
        if (node.props.containsKey(key)) {
          final value = number(node.props[key], 16);
          if (value < 0 || value > 1000) {
            throw const FormatException('外观数值超出范围');
          }
        }
      }
      if (node.type != 'container' && node.children.isNotEmpty) {
        throw const FormatException('只有容器可以包含子组件');
      }
      if (node.type == 'container' &&
          !['column', 'row', 'free'].contains(node.prop('layout', 'column'))) {
        throw const FormatException('容器布局无效');
      }
      if (![
        '',
        'fade',
        'scale',
        'rotate',
        'moveX',
        'moveY',
      ].contains(node.prop('animationType'))) {
        throw const FormatException('动画类型无效');
      }
      final animation = object(node.props['animation'] ?? {});
      for (final key in ['from', 'to', 'duration']) {
        if (animation.containsKey(key)) number(animation[key], 0);
      }
      if (animation['repeat'] != null && animation['repeat'] is! bool) {
        throw const FormatException('动画重复设置无效');
      }
    }
    if (result.pages.isEmpty ||
        !result.pages.any((p) => p.id == result.homePageId)) {
      throw const FormatException('缺少首页');
    }
    final ids = <String>{};
    for (final id in [
      ...result.pages.map((p) => p.id),
      ...result.collections.map((c) => c.id),
      ...result.allNodes.map((n) => n.id),
    ]) {
      if (id.isEmpty || !ids.add(id)) throw const FormatException('标识重复或为空');
    }
    for (final c in result.collections) {
      if (c.fields.toSet().length != c.fields.length ||
          c.fields.any(
            (f) =>
                !RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*$').hasMatch(f) ||
                ['id', 'createdAt', 'updatedAt'].contains(f),
          )) {
        throw const FormatException(
          '字段需为字母开头的英文标识，且不能使用 id/createdAt/updatedAt',
        );
      }
    }
    return result;
  }
  AppDefinition copy() =>
      AppDefinition.fromJson(jsonDecode(jsonEncode(toJson())));

  void validateReferences() {
    void inspect(List<AppAction> actions) {
      for (final action in actions) {
        if (action.type == 'navigate' &&
            !pages.any((p) => p.id == action.args['page'])) {
          throw const FormatException('动作引用的页面不存在');
        }
        if (['save', 'delete', 'query'].contains(action.type) &&
            !collections.any((c) => c.id == action.args['collection'])) {
          throw const FormatException('动作引用的集合不存在');
        }
        if (action.type == 'animate' &&
            node('${action.args['target']}') == null) {
          throw const FormatException('动画引用的组件不存在');
        }
        if (action.type == 'save') object(action.args['fields'] ?? {});
        inspect(action.yes);
        inspect(action.no);
      }
    }

    for (final n in allNodes) {
      if (n.prop('collection').isNotEmpty &&
          !collections.any((c) => c.id == n.prop('collection'))) {
        throw const FormatException('列表引用的集合不存在');
      }
      for (final actions in n.events.values) {
        inspect(actions);
      }
    }
  }
}
