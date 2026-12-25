import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/file_search_page.dart';
import 'package:giteax/pages/repo_page.dart';
import 'package:giteax/pages/repos_tab.dart';
import 'package:giteax/pages/tree_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Session _session(FakeGiteaAdapter adapter) {
  final s = Session()
    ..server = 'https://gitea.example.com'
    ..token = 'tok'
    ..loggedIn = true;
  s.debugSetDio(
    fakeDio(adapter)..options.headers['Authorization'] = 'token tok',
  );
  return s;
}

Widget _providerApp(Session s, GoRouter router) => ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        routerConfig: router,
      ),
    );

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  test('搜索历史去重置顶、上限 12 条、持久化与清除', () async {
    SharedPreferences.setMockInitialValues({
      'server': 'https://gitea.example.com',
    });
    FlutterSecureStorage.setMockInitialValues({});
    final s = Session();
    await s.init();
    expect(s.searchHistory, isEmpty);

    for (var i = 1; i <= 13; i++) {
      await s.recordSearch('q$i');
    }
    expect(s.searchHistory.length, 12);
    expect(s.searchHistory.first, 'q13');
    expect(s.searchHistory.last, 'q2');
    expect(s.searchHistory.contains('q1'), isFalse);

    await s.recordSearch(' q5 ');
    expect(s.searchHistory.length, 12);
    expect(s.searchHistory.first, 'q5');
    expect(s.searchHistory.where((e) => e == 'q5').length, 1);
    await s.recordSearch('   ');
    expect(s.searchHistory.first, 'q5');

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('searchHistory')!) as List;
    expect(saved.first, 'q5');
    expect(saved.length, 12);

    // 重新初始化可从本机读回
    final s2 = Session();
    await s2.init();
    expect(s2.searchHistory, s.searchHistory);

    await s2.clearSearchHistory();
    expect(s2.searchHistory, isEmpty);
    expect(prefs.getString('searchHistory'), isNull);
  });

  test('treeRecursive 仅返回 blob 条目并自动翻页去重', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/git/trees/main')) {
        final page = '${o.queryParameters['page']}';
        if (page == '1') {
          return const FakeResponse({
            'sha': 'root',
            'truncated': false,
            'tree': [
              {'path': 'README.md', 'type': 'blob', 'size': 10, 'sha': 'a1'},
              {'path': 'lib', 'type': 'tree', 'sha': 't1'},
              {'path': 'lib/a.dart', 'type': 'blob', 'size': 20, 'sha': 'a2'},
            ],
          });
        }
        if (page == '2') {
          return const FakeResponse({
            'sha': 'root',
            'tree': [
              {'path': 'lib/a.dart', 'type': 'blob', 'size': 20, 'sha': 'a2'},
              {'path': 'test/a_test.dart', 'type': 'blob', 'size': 30, 'sha': 'a3'},
            ],
          });
        }
        return const FakeResponse({'sha': 'root', 'tree': []});
      }
      return const FakeResponse({'message': 'not found'}, status: 404);
    });
    final s = _session(adapter);
    final files = await s.api.treeRecursive('o', 'r', ref: 'main');
    expect(
      files.map((e) => e.path),
      ['README.md', 'lib/a.dart', 'test/a_test.dart'],
    );
    final first = adapter.requests.first;
    expect(first.path.endsWith('/repos/o/r/git/trees/main'), isTrue);
    expect('${first.queryParameters['recursive']}', '1');
    expect('${first.queryParameters['per_page']}', '1000');
    expect(
      adapter.requests.map((r) => '${r.queryParameters['page']}').toList(),
      ['1', '2', '3'],
    );
  });

  testWidgets('文件搜索按路径/文件名多关键字 AND 过滤并可跳转文件页', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/git/trees/main')) {
        return const FakeResponse({
          'sha': 'root',
          'tree': [
            {'path': 'README.md', 'type': 'blob', 'size': 10, 'sha': 's1'},
            {'path': 'docs/README.md', 'type': 'blob', 'size': 20, 'sha': 's2'},
            {'path': 'docs/guide.md', 'type': 'blob', 'size': 30, 'sha': 's3'},
            {'path': 'lib/main.dart', 'type': 'blob', 'size': 40, 'sha': 's4'},
            {'path': 'docs', 'type': 'tree', 'sha': 's5'},
          ],
        });
      }
      return const FakeResponse({'message': 'not found'}, status: 404);
    });
    final s = _session(adapter);
    final router = GoRouter(
      initialLocation: '/repo/o/r/files?ref=main',
      routes: [
        GoRoute(
          path: '/repo/:owner/:name/files',
          builder: (_, st) => FileSearchPage(
            owner: st.pathParameters['owner']!,
            name: st.pathParameters['name']!,
            ref: st.uri.queryParameters['ref'],
          ),
        ),
        GoRoute(
          path: '/repo/:owner/:name/blob',
          builder: (_, st) => Scaffold(
            body: Text(
              'OPENED:${st.uri.path}|${st.uri.queryParameters['path']}|${st.uri.queryParameters['ref']}',
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(_providerApp(s, router));
    await tester.pumpAndSettle();

    expect(find.textContaining('4 个文件'), findsOneWidget);
    final req = adapter.requests.last;
    expect(req.path.endsWith('/repos/o/r/git/trees/main'), isTrue);
    expect('${req.queryParameters['recursive']}', '1');

    // 多关键字需同时匹配，大小写不敏感
    await tester.enterText(find.byType(TextField), 'README docs');
    await tester.pump();
    expect(find.text('找到 1 个文件'), findsOneWidget);
    expect(find.text('docs/README.md'), findsOneWidget);
    expect(find.text('README.md'), findsNothing);

    await tester.enterText(find.byType(TextField), 'readme');
    await tester.pump();
    expect(find.text('找到 2 个文件'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'readme nomatch');
    await tester.pump();
    expect(find.textContaining('没有找到匹配'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'lib dart');
    await tester.pump();
    expect(find.text('lib/main.dart'), findsOneWidget);
    await tester.tap(find.text('lib/main.dart'));
    await tester.pumpAndSettle();
    expect(find.text('OPENED:/repo/o/r/blob|lib/main.dart|main'), findsOneWidget);
  });

  testWidgets('文件搜索接口不支持时给出明确提示', (tester) async {
    final adapter = FakeGiteaAdapter(
      (o) => const FakeResponse({'message': 'not found'}, status: 404),
    );
    final s = _session(adapter);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          home: const FileSearchPage(owner: 'o', name: 'r', ref: 'main'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('当前服务器不支持文件搜索'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
  });

  testWidgets('全局搜索：防抖不写历史、回车记录并展示历史与清除', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/repos/search')) {
        final q = '${o.queryParameters['q']}';
        return FakeResponse({
          'data': [
            {
              'id': 1,
              'name': '$q-repo',
              'full_name': 'o/$q-repo',
              'owner': {'login': 'o'},
              'updated_at': '2026-12-24T00:00:00Z',
            },
          ],
        });
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = _session(adapter)..repos = const [];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: ReposTab())),
        GoRoute(
          path: '/repo/:owner/:name',
          builder: (_, st) => Scaffold(
            body: Text('OPENED:${st.pathParameters['owner']}/${st.pathParameters['name']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(_providerApp(s, router));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'flutter');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('flutter-repo'), findsOneWidget);
    expect(s.searchHistory, isEmpty, reason: '输入防抖触发的搜索不应记录历史');

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(s.searchHistory, ['flutter']);

    // 清空查询后展示历史 chip 与清除按钮
    await tester.tap(find.byIcon(Icons.cancel));
    await tester.pumpAndSettle();
    expect(find.text('搜索历史'), findsOneWidget);
    expect(find.text('flutter'), findsOneWidget);
    expect(find.text('清除'), findsOneWidget);

    await tester.tap(find.text('清除'));
    await tester.pumpAndSettle();
    expect(s.searchHistory, isEmpty);
    expect(find.text('搜索历史'), findsNothing);
  });

  testWidgets('全局搜索：点击历史 chip 与点击搜索结果都会记录历史', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/repos/search')) {
        final q = '${o.queryParameters['q']}';
        return FakeResponse({
          'data': [
            {
              'id': 1,
              'name': '$q-repo',
              'full_name': 'o/$q-repo',
              'owner': {'login': 'o'},
            },
          ],
        });
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = _session(adapter)
      ..repos = const []
      ..searchHistory = ['old'];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: ReposTab())),
        GoRoute(
          path: '/repo/:owner/:name',
          builder: (_, st) => Scaffold(
            body: Text('OPENED:${st.pathParameters['owner']}/${st.pathParameters['name']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(_providerApp(s, router));
    await tester.pumpAndSettle();
    expect(find.text('old'), findsOneWidget);

    await tester.tap(find.text('old'));
    await tester.pumpAndSettle();
    expect(find.text('old-repo'), findsOneWidget);
    final oldReq = adapter.requests.lastWhere(
      (r) => r.path.endsWith('/repos/search'),
    );
    expect(oldReq.queryParameters['q'], 'old');
    expect(s.searchHistory, ['old']);

    await tester.tap(find.byIcon(Icons.cancel));
    await tester.pumpAndSettle();
    expect(find.text('搜索历史'), findsOneWidget);

    // 输入防抖搜索不记录，点击结果才记录
    await tester.enterText(find.byType(TextField), 'new');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('new-repo'), findsOneWidget);
    expect(s.searchHistory, ['old']);

    await tester.tap(find.text('new-repo'));
    await tester.pumpAndSettle();
    expect(find.text('OPENED:o/new-repo'), findsOneWidget);
    expect(s.searchHistory, ['new', 'old']);
  });

  testWidgets('代码 tab 分支行与目录页 AppBar 均有文件搜索入口', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.contains('/contents')) return const FakeResponse(<dynamic>[]);
      if (o.path.endsWith('/commits')) return const FakeResponse(<dynamic>[]);
      return const FakeResponse({'message': 'not found'}, status: 404);
    });
    final s = _session(adapter);
    const repo = Repo(
      id: 1,
      name: 'r',
      fullName: 'o/r',
      owner: 'o',
      ownerAvatar: '',
      description: '',
      isPrivate: false,
      isFork: false,
      empty: false,
      language: '',
      stars: 0,
      forks: 0,
      openIssues: 0,
      openPulls: 0,
      defaultBranch: 'main',
      updatedAt: null,
      createdAt: null,
      htmlUrl: '',
      topics: [],
    );

    // 1) 代码 tab 分支行入口
    final codeRouter = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: CodeTab(
              owner: 'o',
              name: 'r',
              repo: repo,
              branch: 'main',
              onPickBranch: () {},
            ),
          ),
        ),
        GoRoute(
          path: '/repo/:owner/:name/files',
          builder: (_, st) => Scaffold(
            body: Text('FILES:${st.uri.queryParameters['ref']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(_providerApp(s, codeRouter));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('搜索文件'));
    await tester.pumpAndSettle();
    expect(find.text('FILES:main'), findsOneWidget);

    // 2) 目录页 AppBar 入口
    final treeAdapter = FakeGiteaAdapter((o) {
      if (o.path.contains('/contents')) {
        return const FakeResponse([
          {'name': 'a.dart', 'path': 'sub/a.dart', 'type': 'blob', 'size': 5, 'sha': 'x'},
        ]);
      }
      return const FakeResponse({'message': 'not found'}, status: 404);
    });
    final s2 = _session(treeAdapter);
    final treeRouter = GoRouter(
      initialLocation: '/repo/o/r/tree?path=sub&ref=dev',
      routes: [
        GoRoute(
          path: '/repo/:owner/:name/tree',
          builder: (_, st) => TreePage(
            owner: st.pathParameters['owner']!,
            name: st.pathParameters['name']!,
            path: st.uri.queryParameters['path'] ?? '',
            ref: st.uri.queryParameters['ref'],
          ),
        ),
        GoRoute(
          path: '/repo/:owner/:name/files',
          builder: (_, st) => Scaffold(
            body: Text('FILES:${st.uri.queryParameters['ref']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(_providerApp(s2, treeRouter));
    await tester.pumpAndSettle();
    expect(find.text('a.dart'), findsOneWidget);
    await tester.tap(find.byTooltip('搜索文件'));
    await tester.pumpAndSettle();
    expect(find.text('FILES:dev'), findsOneWidget);
  });
}
