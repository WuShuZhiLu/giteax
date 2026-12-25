import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/home_tab.dart';
import 'package:go_router/go_router.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

AppNotification _notif() => AppNotification(
      id: 7,
      unread: true,
      updatedAt: DateTime(2026, 12, 24),
      repoFullName: 'o/r',
      repoOwner: 'o',
      repoName: 'r',
      subjectTitle: '请处理的通知标题',
      subjectType: 'Issue',
      subjectState: 'open',
      kind: 'issue',
      number: 9,
      commitSha: null,
    );

Issue _issue() => Issue(
      number: 12,
      title: '分配给我的待办 Issue',
      body: '',
      state: 'open',
      userLogin: 'someone',
      userAvatar: '',
      labels: const [],
      comments: 0,
      createdAt: null,
      updatedAt: DateTime(2026, 12, 24),
      closedAt: null,
      isPull: false,
      repoFullName: 'o/r',
    );

Widget _wrap(Session s) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => HomeTab(onOpenTab: (_) {})),
      GoRoute(
        path: '/repo/:owner/:name/issue/:num',
        builder: (_, state) =>
            Scaffold(body: Text('OPENED:${state.uri.toString()}')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [sessionProvider.overrideWithValue(s)],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: buildGiteaxTheme(Brightness.dark),
      routerConfig: router,
    ),
  );
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('首页展示未读通知与分配给我待办，点击通知标为已读', (tester) async {
    final adapter = FakeGiteaAdapter((o) => const FakeResponse(<dynamic>[]));
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter))
      ..loggedIn = true
      ..repos = const []
      ..notifications = [_notif()]
      ..todos = [_issue()];
    await tester.pumpWidget(_wrap(s));
    await tester.pumpAndSettle();

    expect(find.text('待处理通知'), findsOneWidget);
    expect(find.text('请处理的通知标题'), findsOneWidget);
    expect(find.text('待办 · 分配给我'), findsOneWidget);
    expect(find.text('分配给我的待办 Issue'), findsOneWidget);
    expect(find.text('1 项'), findsOneWidget);

    await tester.tap(find.text('请处理的通知标题'));
    await tester.pumpAndSettle();
    expect(s.notifications!.first.unread, isFalse, reason: '点击后应标为已读');
    expect(find.text('OPENED:/repo/o/r/issue/9'), findsOneWidget);
  });

  testWidgets('点击待办 Issue 跳到对应仓库详情页', (tester) async {
    final adapter = FakeGiteaAdapter((o) => const FakeResponse(<dynamic>[]));
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter))
      ..loggedIn = true
      ..repos = const []
      ..notifications = const []
      ..todos = [_issue()];
    await tester.pumpWidget(_wrap(s));
    await tester.pumpAndSettle();

    expect(find.text('没有未读通知'), findsOneWidget);
    await tester.tap(find.text('分配给我的待办 Issue'));
    await tester.pumpAndSettle();
    expect(find.text('OPENED:/repo/o/r/issue/12'), findsOneWidget);
  });
}
