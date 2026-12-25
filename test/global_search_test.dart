import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/repos_tab.dart';
import 'package:go_router/go_router.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Widget _wrap(Session s) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: ReposTab())),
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
  testWidgets('搜索范围切到 Issue 后调用全局搜索并可点开详情', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/repos/issues/search')) {
        return FakeResponse([
          {
            'number': 21,
            'title': '全局搜索命中的 Issue',
            'state': 'open',
            'repository': {'full_name': 'o/r'},
            'updated_at': '2026-12-24T00:00:00Z',
          },
        ]);
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter))
      ..loggedIn = true
      ..repos = const [];
    await tester.pumpWidget(_wrap(s));
    await tester.pumpAndSettle();

    // 筛选面板默认折叠，点击筛选按钮后再选择搜索范围
    expect(find.text('Issue'), findsNothing);
    await tester.tap(find.byTooltip('筛选'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Issue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'keyword');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('全局搜索命中的 Issue'), findsOneWidget);
    final searchReq = adapter.requests.lastWhere(
      (r) => r.path.endsWith('/repos/issues/search'),
    );
    expect(searchReq.queryParameters['q'], 'keyword');
    expect(searchReq.queryParameters['type'], 'issues');
    expect(searchReq.queryParameters['state'], 'all');

    await tester.tap(find.text('全局搜索命中的 Issue'));
    await tester.pumpAndSettle();
    expect(find.text('OPENED:/repo/o/r/issue/21'), findsOneWidget);
  });

  testWidgets('PR 搜索带 type=pulls', (tester) async {
    final adapter = FakeGiteaAdapter((o) => const FakeResponse(<dynamic>[]));
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter))
      ..loggedIn = true
      ..repos = const [];
    await tester.pumpWidget(_wrap(s));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('筛选'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PR'));
    await tester.pumpAndSettle();
    expect(find.text('搜索 PR…'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'fix');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final req = adapter.requests.last;
    expect(req.path.endsWith('/repos/issues/search'), isTrue);
    expect(req.queryParameters['type'], 'pulls');
  });
}
