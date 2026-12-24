import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/issue_page.dart';

import 'fake_gitea.dart';

Map<String, dynamic> _issue(String state) => {
      'number': 7,
      'title': '登录页闪退',
      'body': '',
      'state': state,
      'user': {'login': 'alice'},
      'created_at': '2026-12-20T00:00:00Z',
      'labels': [],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('写操作 API：评论 / 关闭重开 / 新建工单 / 合并 PR', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/comments')) {
        return const FakeResponse({
          'id': 1,
          'body': 'hello',
          'user': {'login': 'alice'},
          'created_at': '2026-12-21T00:00:00Z',
        });
      }
      if (o.path.endsWith('/issues')) {
        return FakeResponse(_issue('open'));
      }
      return const FakeResponse({});
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..token = 'tok'
      ..loggedIn = true;
    s.debugSetDio(fakeDio(adapter, baseUrl: 'https://gitea.example.com/api/v1'));

    final c = await s.api.createComment('o', 'r', 7, 'hello');
    expect(c.body, 'hello');
    expect(adapter.requests.last.method, 'POST');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/issues/7/comments'));
    expect(adapter.requests.last.data, {'body': 'hello'});

    await s.api.setIssueState('o', 'r', 7, 'closed');
    expect(adapter.requests.last.method, 'PATCH');
    expect(adapter.requests.last.data, {'state': 'closed'});

    await s.api.createIssue('o', 'r', title: 'New', body: 'Body');
    expect(adapter.requests.last.method, 'POST');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/issues'));
    expect(adapter.requests.last.data, {'title': 'New', 'body': 'Body'});

    await s.api.mergePull('o', 'r', 3);
    expect(adapter.requests.last.method, 'PUT');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/pulls/3/merge'));
    expect(adapter.requests.last.data, {'Do': 'merge'});
  });

  testWidgets('工单页可发表评论并关闭工单', (tester) async {
    var state = 'open';
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'PATCH') {
        state = '${(o.data as Map)['state']}';
        return const FakeResponse({});
      }
      if (o.method == 'POST' && o.path.endsWith('/comments')) {
        return const FakeResponse({'message': 'created'}, status: 201);
      }
      if (o.path.endsWith('/timeline')) return const FakeResponse(<dynamic>[]);
      if (o.path.endsWith('/issues/7')) return FakeResponse(_issue(state));
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..token = 'tok'
      ..loggedIn = true;
    s.debugSetDio(fakeDio(adapter, baseUrl: 'https://gitea.example.com/api/v1'));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp(
          theme: buildGiteaxTheme(Brightness.light),
          home: const IssuePage(owner: 'o', name: 'r', number: 7),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('登录页闪退'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '收到，正在排查');
    await tester.tap(find.byTooltip('发表评论'));
    await tester.pumpAndSettle();
    final post = adapter.requests.where((r) => r.method == 'POST').single;
    expect(post.path, endsWith('/repos/o/r/issues/7/comments'));
    expect(post.data, {'body': '收到，正在排查'});

    await tester.tap(find.byTooltip('关闭工单'));
    await tester.pumpAndSettle();
    final patch = adapter.requests.where((r) => r.method == 'PATCH').single;
    expect(patch.data, {'state': 'closed'});
    expect(find.byTooltip('重开工单'), findsOneWidget);
  });
}
