import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/capabilities.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/edit_issue_page.dart';
import 'package:giteax/pages/issue_page.dart';
import 'package:giteax/pages/new_issue_page.dart';
import 'package:giteax/widgets/markdown_editor.dart';

import 'fake_gitea.dart';

Map<String, dynamic> _issue({
  String title = '登录页闪退',
  String state = 'open',
  List<dynamic> labels = const [],
}) =>
    {
      'number': 7,
      'title': title,
      'body': '原描述',
      'state': state,
      'user': {'login': 'alice'},
      'created_at': '2026-12-20T00:00:00Z',
      'labels': labels,
      'assignees': [],
    };

FakeResponse _paged(dynamic o, List<dynamic> items) {
  final page = int.tryParse('${o.queryParameters['page'] ?? '1'}') ?? 1;
  return FakeResponse(page > 1 ? const [] : items);
}

Session _session(FakeGiteaAdapter adapter, {String login = 'alice'}) {
  final s = Session()
    ..server = 'https://gitea.example.com'
    ..token = 'tok'
    ..loggedIn = true
    ..user = GiteaUser(
      login: login,
      fullName: login,
      email: '',
      avatarUrl: '',
      isAdmin: false,
    );
  s.debugSetDio(fakeDio(adapter, baseUrl: 'https://gitea.example.com/api/v1'));
  return s;
}

Widget _app(Session s, Widget child) => ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        theme: buildGiteaxTheme(Brightness.light),
        home: child,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('能力探测：负缓存与重置', () {
    final cap = Capabilities();
    expect(cap.supports(Cap.blame), isTrue);
    cap.markUnsupported(Cap.blame);
    expect(cap.supports(Cap.blame), isFalse);
    cap.reset();
    expect(cap.supports(Cap.blame), isTrue);
  });

  test('Session 草稿：保存 / 恢复 / 清空 / 隔离', () async {
    final s = Session()..server = 'https://gitea.example.com';
    final k1 = s.draftKey('comment:issue', target: 'o/r#1');
    final k2 = s.draftKey('comment:issue', target: 'o/r#2');
    await s.saveDraft(k1, '第一版');
    await s.saveDraft(k2, '另一个目标');
    expect(s.draft(k1), '第一版');
    expect(s.draft(k2), '另一个目标');
    await s.saveDraft(k1, '   ');
    expect(s.draft(k1), '');
    expect(s.draft(k2), '另一个目标');
  });

  test('编辑 API：PATCH issue / 评论改删 / 标签里程碑指派', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/repos/o/r/labels')) {
        return _paged(o, [
          {'id': 1, 'name': 'bug', 'color': 'ff0000'},
          {'id': 2, 'name': 'docs', 'color': '00ff00'},
        ]);
      }
      if (o.path.endsWith('/repos/o/r/milestones')) {
        return _paged(o, [
          {'id': 3, 'title': 'v1', 'state': 'open'},
        ]);
      }
      if (o.path.endsWith('/repos/o/r/assignees')) {
        return _paged(o, [
          {'login': 'bob'},
        ]);
      }
      if (o.path.endsWith('/issues/comments/55')) {
        return const FakeResponse({
          'id': 55,
          'body': '新内容',
          'user': {'login': 'alice'},
          'created_at': '2026-12-21T00:00:00Z',
        });
      }
      if (o.method == 'PATCH' && o.path.endsWith('/issues/7')) {
        return FakeResponse(_issue(
          title: '新标题',
          labels: [
            {'id': 1, 'name': 'bug', 'color': 'ff0000'},
          ],
        ));
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);

    final labels = await s.api.repoLabels('o', 'r');
    expect(labels.map((e) => e.id), [1, 2]);
    final ms = await s.api.repoMilestones('o', 'r');
    expect(ms.single.title, 'v1');
    final users = await s.api.repoAssignees('o', 'r');
    expect(users.single.login, 'bob');

    final edited = await s.api.editIssue(
      'o',
      'r',
      7,
      title: '新标题',
      body: '新描述',
      labelIds: [1],
      assignees: ['bob'],
      milestoneId: 3,
      dueDate: '2027-01-02T00:00:00.000Z',
    );
    expect(edited.title, '新标题');
    final patch = adapter.requests.lastWhere((r) => r.method == 'PATCH');
    expect(patch.path, endsWith('/repos/o/r/issues/7'));
    expect(patch.data, {
      'title': '新标题',
      'body': '新描述',
      'labels': [1],
      'assignees': ['bob'],
      'milestone': 3,
      'due_date': '2027-01-02T00:00:00.000Z',
    });

    await s.api.editIssue('o', 'r', 7, milestoneId: 0, clearDueDate: true);
    final clear = adapter.requests.lastWhere((r) => r.method == 'PATCH');
    expect(clear.data, {'milestone': 0, 'due_date': null});

    final cm = await s.api.editComment('o', 'r', 55, '新内容');
    expect(cm.body, '新内容');
    expect(adapter.requests.last.method, 'PATCH');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/issues/comments/55'));
    expect(adapter.requests.last.data, {'body': '新内容'});

    await s.api.deleteComment('o', 'r', 55);
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/issues/comments/55'));
  });

  test('可指派用户接口不支持时回退 collaborators', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/assignees')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      if (o.path.endsWith('/collaborators')) {
        return _paged(o, [
          {'login': 'carol'},
        ]);
      }
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    final users = await s.api.repoAssignees('o', 'r');
    expect(users.single.login, 'carol');
    expect(
      adapter.requests.any((r) => r.path.endsWith('/collaborators')),
      isTrue,
    );
  });

  testWidgets('编辑页：改标题、标签、指派、里程碑并保存', (tester) async {
    Map<String, dynamic> issue = _issue();
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'PATCH' && o.path.endsWith('/repos/o/r/issues/7')) {
        final d = o.data as Map;
        issue = {
          ...issue,
          'title': d['title'],
          'body': d['body'],
          'labels': [
            {'id': 1, 'name': 'bug', 'color': 'ff0000'},
          ],
          'assignees': [
            {'login': 'bob'},
          ],
          'milestone': {'id': 3, 'title': 'v1'},
        };
        return FakeResponse(issue);
      }
      if (o.path.endsWith('/repos/o/r/issues/7')) return FakeResponse(issue);
      if (o.path.endsWith('/repos/o/r/labels')) {
        return _paged(o, [
          {'id': 1, 'name': 'bug', 'color': 'ff0000'},
          {'id': 2, 'name': 'docs', 'color': '00ff00'},
        ]);
      }
      if (o.path.endsWith('/repos/o/r/milestones')) {
        return _paged(o, [
          {'id': 3, 'title': 'v1', 'state': 'open'},
        ]);
      }
      if (o.path.endsWith('/repos/o/r/assignees')) {
        return _paged(o, [
          {'login': 'bob'},
          {'login': 'alice'},
        ]);
      }
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const EditIssuePage(owner: 'o', name: 'r', number: 7),
    ));
    await tester.pumpAndSettle();

    expect(find.text('登录页闪退'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('edit-title')), '新标题');
    await tester.tap(find.text('bug'));
    await tester.tap(find.text('bob'));
    final listScrollable = find
        .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('v1'),
      120,
      scrollable: listScrollable,
    );
    await tester.tap(find.text('v1'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final patch = adapter.requests.lastWhere((r) => r.method == 'PATCH');
    expect(patch.data['title'], '新标题');
    expect(patch.data['labels'], [1]);
    expect(patch.data['assignees'], ['bob']);
    expect(patch.data['milestone'], 3);
  });

  testWidgets('工单页：菜单进入编辑并刷新', (tester) async {
    Map<String, dynamic> issue = _issue();
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'PATCH' && o.path.endsWith('/repos/o/r/issues/7')) {
        final d = o.data as Map;
        issue = {...issue, 'title': d['title']};
        return FakeResponse(issue);
      }
      if (o.path.endsWith('/repos/o/r/issues/7')) return FakeResponse(issue);
      if (o.path.endsWith('/timeline')) return const FakeResponse([]);
      if (o.path.endsWith('/repos/o/r/labels') ||
          o.path.endsWith('/repos/o/r/milestones') ||
          o.path.endsWith('/repos/o/r/assignees')) {
        return const FakeResponse([]);
      }
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const IssuePage(owner: 'o', name: 'r', number: 7),
    ));
    await tester.pumpAndSettle();
    expect(find.text('登录页闪退'), findsOneWidget);

    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('edit-title')), '已改标题');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('已改标题'), findsOneWidget);
    final patch = adapter.requests.lastWhere((r) => r.method == 'PATCH');
    expect(patch.data['title'], '已改标题');
  });

  testWidgets('时间线评论：自己的评论可编辑并删除', (tester) async {
    var body = '旧评论';
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'PATCH' && o.path.endsWith('/issues/comments/55')) {
        body = (o.data as Map)['body'] as String;
        return FakeResponse({
          'id': 55,
          'body': body,
          'user': {'login': 'alice'},
          'created_at': '2026-12-21T00:00:00Z',
        });
      }
      if (o.method == 'DELETE' && o.path.endsWith('/issues/comments/55')) {
        return const FakeResponse({});
      }
      if (o.path.endsWith('/repos/o/r/issues/7')) {
        return FakeResponse(_issue());
      }
      if (o.path.endsWith('/timeline')) {
        return FakeResponse([
          {
            'id': 55,
            'type': 'comment',
            'user': {'login': 'alice'},
            'body': body,
            'created_at': '2026-12-21T00:00:00Z',
          },
        ]);
      }
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const IssuePage(owner: 'o', name: 'r', number: 7),
    ));
    await tester.pumpAndSettle();
    expect(find.text('旧评论'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('comment-menu-55')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('edit-comment-field')),
      '新评论',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(adapter.requests.lastWhere((r) => r.method == 'PATCH').data, {
      'body': '新评论',
    });
    expect(find.text('新评论'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('comment-menu-55')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();
    expect(
      adapter.requests.any((r) =>
          r.method == 'DELETE' &&
          r.path.endsWith('/repos/o/r/issues/comments/55')),
      isTrue,
    );
  });

  testWidgets('带评论关闭：先发评论再改状态', (tester) async {
    var state = 'open';
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'PATCH' && o.path.endsWith('/repos/o/r/issues/7')) {
        state = (o.data as Map)['state'] as String;
        return FakeResponse(_issue(state: state));
      }
      if (o.method == 'POST' && o.path.endsWith('/comments')) {
        return const FakeResponse({'id': 99, 'body': 'done'}, status: 201);
      }
      if (o.path.endsWith('/repos/o/r/issues/7')) {
        return FakeResponse(_issue(state: state));
      }
      if (o.path.endsWith('/timeline')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const IssuePage(owner: 'o', name: 'r', number: 7),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('issue-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('带评论关闭'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('close-comment-field')),
      '已修复',
    );
    await tester.tap(find.text('确认关闭'));
    await tester.pumpAndSettle();

    final posts = adapter.requests.where((r) => r.method == 'POST').toList();
    expect(posts.single.data, {'body': '已修复'});
    final patch = adapter.requests.lastWhere((r) => r.method == 'PATCH');
    expect(patch.data, {'state': 'closed'});
    final postIdx = adapter.requests.indexOf(posts.single);
    expect(postIdx, lessThan(adapter.requests.indexOf(patch)));
  });

  testWidgets('新建工单：恢复草稿、提交后清除草稿', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'POST' && o.path.endsWith('/repos/o/r/issues')) {
        return FakeResponse(_issue(title: '草稿标题'));
      }
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await s.saveDraft(
      s.draftKey('issue:new:title', target: 'o/r'),
      '草稿标题',
    );
    await s.saveDraft(
      s.draftKey('issue:new:body', target: 'o/r'),
      '草稿正文',
    );
    await tester.pumpWidget(_app(s, const NewIssuePage(owner: 'o', name: 'r')));
    await tester.pumpAndSettle();
    expect(find.text('草稿标题'), findsOneWidget);
    expect(find.text('草稿正文'), findsOneWidget);

    await tester.tap(find.text('创建工单'));
    await tester.pumpAndSettle();
    final post = adapter.requests.lastWhere((r) => r.method == 'POST');
    expect(post.data, {'title': '草稿标题', 'body': '草稿正文'});
    expect(s.draft(s.draftKey('issue:new:title', target: 'o/r')), '');
    expect(s.draft(s.draftKey('issue:new:body', target: 'o/r')), '');
  });

  testWidgets('MarkdownEditor：工具栏插入与预览切换', (tester) async {
    final ctl = TextEditingController();
    final s = _session(FakeGiteaAdapter((_) => const FakeResponse({})));
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        theme: buildGiteaxTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: MarkdownEditor(controller: ctl),
          ),
        ),
      ),
    ));
    await tester.tap(find.byTooltip('加粗'));
    await tester.pump();
    expect(ctl.text, '**bold**');
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(find.text('bold'), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });
}
