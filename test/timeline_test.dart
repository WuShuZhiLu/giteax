import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/issue_page.dart';
import 'package:giteax/widgets/timeline_view.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Map<String, dynamic> _issueJson() => {
      'number': 13,
      'title': '时间线测试 Issue',
      'body': '描述内容',
      'state': 'open',
      'user': {'login': 'alice'},
      'created_at': '2026-12-20T00:00:00Z',
      'labels': [],
    };

Map<String, dynamic> _commentEvent(int id, String body) => {
      'id': id,
      'type': 'comment',
      'body': body,
      'created_at': '2026-12-21T00:00:00Z',
      'user': {'login': 'alice', 'avatar_url': ''},
    };

Map<String, dynamic> _labelEvent(int id) => {
      'id': id,
      'type': 'label_updated',
      'created_at': '2026-12-22T00:00:00Z',
      'user': {'login': 'bob'},
      'label': {'name': 'bug'},
    };

Widget _wrap(Session s, Widget child) => ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        home: child,
      ),
    );

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('TimelineView 渲染评论与标签事件', (tester) async {
    final events = [
      TimelineEvent.fromJson(_commentEvent(1, '时间线里的评论')),
      TimelineEvent.fromJson(_labelEvent(2)),
    ];
    await tester.pumpWidget(
      _wrap(
        Session(),
        Scaffold(
          body: ListView(
            children: [TimelineView(events: events)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('时间线里的评论'), findsOneWidget);
    expect(find.textContaining('bob 添加了标签「bug」'), findsOneWidget);
  });

  testWidgets('IssuePage 优先展示 timeline 事件流', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/timeline')) {
        return FakeResponse([_commentEvent(101, '来自时间线的评论'), _labelEvent(102)]);
      }
      if (o.path.endsWith('/issues/13')) return FakeResponse(_issueJson());
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter));
    await tester.pumpWidget(_wrap(
      s,
      const IssuePage(owner: 'o', name: 'r', number: 13),
    ));
    await tester.pumpAndSettle();

    expect(find.text('时间线测试 Issue'), findsOneWidget);
    expect(find.text('来自时间线的评论'), findsOneWidget);
    expect(find.textContaining('bob 添加了标签「bug」'), findsOneWidget);
    expect(find.textContaining('1 条评论'), findsOneWidget);
    expect(adapter.requests.any((r) => r.path.endsWith('/comments')), isFalse);
  });

  testWidgets('旧版不支持 timeline 时回退评论列表', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/timeline')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      if (o.path.endsWith('/issues/13')) return FakeResponse(_issueJson());
      if (o.path.endsWith('/comments')) {
        if (o.queryParameters['page']?.toString() != '1') {
          return const FakeResponse(<dynamic>[]);
        }
        return FakeResponse([_commentEvent(201, '旧版评论')]);
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter));
    await tester.pumpWidget(_wrap(
      s,
      const IssuePage(owner: 'o', name: 'r', number: 13),
    ));
    await tester.pumpAndSettle();

    expect(find.text('旧版评论'), findsOneWidget);
    expect(find.textContaining('1 条评论'), findsOneWidget);
  });
}
