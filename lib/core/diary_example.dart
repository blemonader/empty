import 'app_model.dart';

/// This example uses the same public components and actions as a blank project.
AppDefinition diaryExample() {
  final diary = DataCollection(name: '日记', fields: ['title', 'body']);
  final home = AppPage(
    name: '我的日记',
    layout: 'column',
    appBar: true,
    background: '#F5F3EE',
  );
  final edit = AppPage(name: '写日记', layout: 'column', appBar: true);
  final detail = AppPage(name: '日记详情', layout: 'column', appBar: true);
  AppAction go(AppPage p) => AppAction('navigate', args: {'page': p.id});
  AppNode button(String text, List<AppAction> actions) => AppNode(
    type: 'button',
    text: text,
    height: 56,
    props: {'color': '#355C49', 'textColor': '#FFFFFF'},
    events: {'tap': actions},
  );
  home.nodes = [
    AppNode(text: '把今天留在这里', height: 64, props: {'fontSize': 26.0}),
    button('写一篇日记', [AppAction('newRecord'), go(edit)]),
    AppNode(
      type: 'list',
      text: '还没有日记，写下第一篇吧',
      height: 500,
      props: {
        'collection': diary.id,
        'title': '{{item.title}}',
        'subtitle': '{{item.updatedAt}}',
      },
      events: {
        'itemTap': [go(detail)],
      },
    ),
  ];
  edit.nodes = [
    AppNode(type: 'input', text: '标题', height: 72, props: {'field': 'title'}),
    AppNode(
      type: 'multiline',
      text: '今天发生了什么？',
      height: 280,
      props: {'field': 'body'},
    ),
    button('保存日记', [
      AppAction(
        'validate',
        args: {'value': '{{input.title}}', 'message': '请填写标题'},
      ),
      AppAction(
        'save',
        args: {
          'collection': diary.id,
          'fields': {'title': '{{input.title}}', 'body': '{{input.body}}'},
        },
      ),
      AppAction('back'),
    ]),
    button('返回', [AppAction('back')]),
  ];
  detail.nodes = [
    AppNode(text: '{{record.title}}', height: 70, props: {'fontSize': 26.0}),
    AppNode(text: '{{record.body}}', height: 320, props: {'fontSize': 18.0}),
    button('修改', [go(edit)]),
    button('删除这篇日记', [
      AppAction('delete', args: {'collection': diary.id}),
      AppAction('back'),
    ]),
    button('返回', [AppAction('back')]),
  ];
  return AppDefinition(
    name: '我的日记本',
    homePageId: home.id,
    pages: [home, edit, detail],
    collections: [diary],
  );
}
