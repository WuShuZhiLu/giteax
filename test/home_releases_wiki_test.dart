import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/capabilities.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/home_tab.dart';
import 'package:giteax/pages/releases_page.dart';
import 'package:giteax/pages/wiki_pages.dart';
import 'package:go_router/go_router.dart';

import 'fake_gitea.dart';

FakeResponse _paged(dynamic o, List<dynamic> items) {
  final page = int.tryParse('${o.queryParameters['page'] ?? '1'}') ?? 1;
  return FakeResponse(page > 1 ? const [] : items);
}

Session _session(FakeGiteaAdapter adapter) {
  final s = Session()
    ..server = 'https://gitea.example.com'
    ..token = 'tok'
    ..loggedIn = true
    ..user = const GiteaUser(
      login: 'alice',
      fullName: 'alice',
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

Repo _repo() => Repo.fromJson({
      'id': 1,
      'name': 'r',
      'full_name': 'o/r',
      'owner': {'login': 'o'},
      'default_branch': 'main',
      'updated_at': '2026-12-24T00:00:00Z',
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('Release / Tag / Wiki 模型与 API', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/releases')) {
        return _paged(o, [
          {
            'id': 1,
            'tag_name': 'v1.0.0',
            'name': '1.0 发布',
            'body': '**首个版本**',
            'draft': false,
            'prerelease': true,
            'published_at': '2026-12-24T00:00:00Z',
            'author': {'login': 'alice'},
            'assets': [
              {
                'id': 11,
                'name': 'app.apk',
                'size': 2048,
                'download_count': 5,
                'browser_download_url': 'https://gitea.example.com/dl/app.apk',
              },
            ],
          },
        ]);
      }
      if (o.path.endsWith('/tags')) {
        return _paged(o, [
          {
            'name': 'v1.0.0',
            'commit': {'sha': 'abc1234567'},
          },
        ]);
      }
      if (o.path.endsWith('/wiki/pages')) {
        return const FakeResponse([
          {'title': 'Home', 'page_name': 'Home'},
          'Notes',
        ]);
      }
      if (o.path.endsWith('/wiki/page/Home')) {
        return FakeResponse({
          'content': base64Encode(utf8.encode('# 欢迎')),
          'encoding': 'base64',
        });
      }
      if (o.path.endsWith('/wiki/page/Notes')) {
        return const FakeResponse({'content': '纯文本笔记'});
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);

    final releases = await s.api.releases('o', 'r');
    expect(releases.single.displayTitle, '1.0 发布');
    expect(releases.single.tagName, 'v1.0.0');
    expect(releases.single.prerelease, isTrue);
    expect(releases.single.assets.single.name, 'app.apk');
    expect(releases.single.assets.single.url, 'https://gitea.example.com/dl/app.apk');
    expect(releases.single.assets.single.downloadCount, 5);

    final tags = await s.api.tagEntries('o', 'r');
    expect(tags.single.name, 'v1.0.0');
    expect(tags.single.sha, 'abc1234567');

    final pages = await s.api.wikiPages('o', 'r');
    expect(pages.map((e) => e.name), ['Home', 'Notes']);
    expect(await s.api.wikiPageContent('o', 'r', 'Home'), '# 欢迎');
    expect(await s.api.wikiPageContent('o', 'r', 'Notes'), '纯文本笔记');
  });

  testWidgets('发布页：展示说明、预发布标记、附件与标签；不支持时降级', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/releases')) {
        return _paged(o, [
          {
            'id': 1,
            'tag_name': 'v1.0.0',
            'name': '1.0 发布',
            'body': '**首个版本** 说明文字',
            'prerelease': true,
            'published_at': '2026-12-24T00:00:00Z',
            'author': {'login': 'alice'},
            'assets': [
              {
                'id': 11,
                'name': 'app.apk',
                'size': 2048,
                'download_count': 5,
                'browser_download_url': 'https://gitea.example.com/dl/app.apk',
              },
            ],
          },
        ]);
      }
      if (o.path.endsWith('/tags')) {
        return _paged(o, [
          {
            'name': 'v1.0.0',
            'commit': {'sha': 'abc1234567'},
          },
        ]);
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const ReleasesPage(owner: 'o', name: 'r'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1.0 发布'), findsOneWidget);
    expect(find.text('v1.0.0'), findsWidgets);
    expect(find.text('预发布'), findsOneWidget);
    expect(find.textContaining('首个版本'), findsWidgets);
    expect(find.text('app.apk'), findsOneWidget);
    expect(find.textContaining('5 次下载'), findsOneWidget);
    expect(find.text('标签'), findsOneWidget);

    final s2 = _session(FakeGiteaAdapter((o) {
      if (o.path.endsWith('/releases')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      return const FakeResponse({});
    }));
    await tester.pumpWidget(_app(
      s2,
      const ReleasesPage(key: ValueKey('rel-unsupported'), owner: 'o', name: 'r'),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('不支持通过 API 查看发布'), findsOneWidget);
    expect(find.text('在浏览器打开'), findsOneWidget);
    expect(s2.capabilities.supports(Cap.releases), isFalse);
  });

  testWidgets('Wiki：页面列表、Markdown 渲染与不支持降级', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/wiki/pages')) {
        return const FakeResponse([
          {'title': 'Home', 'page_name': 'Home'},
          {'title': 'Notes', 'page_name': 'Notes'},
        ]);
      }
      if (o.path.endsWith('/wiki/page/Home')) {
        return const FakeResponse({'content': '# 欢迎使用 Wiki'});
      }
      if (o.path.endsWith('/wiki/page/Notes')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const WikiPagesPage(owner: 'o', name: 'r'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('欢迎使用 Wiki'), findsOneWidget);

    Navigator.of(tester.element(find.text('欢迎使用 Wiki'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('不支持通过 API 读取该 Wiki 页面'), findsOneWidget);
    Navigator.of(
      tester.element(find.textContaining('不支持通过 API 读取该 Wiki 页面')),
    ).pop();
    await tester.pumpAndSettle();

    // Wiki 列表接口不支持
    final s2 = _session(FakeGiteaAdapter((o) {
      if (o.path.endsWith('/wiki/pages')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      return const FakeResponse({});
    }));
    await tester.pumpWidget(_app(
      s2,
      const WikiPagesPage(key: ValueKey('wiki-unsupported'), owner: 'o', name: 'r'),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('不支持通过 API 查看 Wiki'), findsOneWidget);
    expect(s2.capabilities.supports(Cap.wiki), isFalse);
  });

  test('Session：待我评审与 CI 失败汇总', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/pulls')) {
        return FakeResponse([
          {
            'number': 5,
            'title': '请我评审的 PR',
            'state': 'open',
            'user': {'login': 'bob'},
            'requested_reviewers': [
              {'login': 'alice'},
            ],
            'created_at': '2026-12-24T00:00:00Z',
            'updated_at': '2026-12-24T01:00:00Z',
          },
          {
            'number': 6,
            'title': '别人的 PR',
            'state': 'open',
            'user': {'login': 'bob'},
            'requested_reviewers': [
              {'login': 'carol'},
            ],
          },
        ]);
      }
      if (o.path.endsWith('/commits')) {
        return FakeResponse([
          {
            'sha': 'badsha123456',
            'commit': {
              'message': '把 CI 弄挂了',
              'author': {'name': 'alice', 'date': '2026-12-24T00:00:00Z'},
            },
          },
        ]);
      }
      if (o.path.endsWith('/status')) {
        return const FakeResponse({
          'state': 'failure',
          'statuses': [
            {'id': 1, 'context': 'ci', 'status': 'failure'},
          ],
        });
      }
      return const FakeResponse({});
    });
    final s = _session(adapter)..repos = [_repo()];
    await s.refreshReviewRequests();
    expect(s.reviewRequests!.length, 1);
    expect(s.reviewRequests!.single.title, '请我评审的 PR');
    expect(s.reviewRequests!.single.isPull, isTrue);
    expect(s.reviewRequests!.single.repoFullName, 'o/r');

    await s.refreshCiFailures();
    expect(s.ciFailures!.length, 1);
    expect(s.ciFailures!.single.sha, 'badsha123456');
    expect(s.ciFailures!.single.title, '把 CI 弄挂了');
    expect(s.ciFailures!.single.repoFullName, 'o/r');

    final statusReq = adapter.requests.lastWhere((r) => r.path.endsWith('/status'));
    expect(statusReq.path, endsWith('/repos/o/r/commits/badsha123456/status'));
  });

  testWidgets('首页自适应：有协作活动展示待评审与 CI 失败，单人时隐藏', (tester) async {
    final adapter = FakeGiteaAdapter((o) => const FakeResponse(<dynamic>[]));
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter))
      ..loggedIn = true
      ..repos = const []
      ..notifications = const []
      ..todos = const []
      ..reviewRequests = [
        Issue(
          number: 5,
          title: '请我评审的 PR',
          body: '',
          state: 'open',
          userLogin: 'bob',
          userAvatar: '',
          labels: const [],
          comments: 0,
          createdAt: null,
          updatedAt: DateTime(2026, 12, 24),
          closedAt: null,
          isPull: true,
          repoFullName: 'o/r',
        ),
      ]
      ..ciFailures = [
        CiFailure(
          owner: 'o',
          repo: 'r',
          repoFullName: 'o/r',
          sha: 'badsha123456',
          title: '把 CI 弄挂了',
          state: 'failure',
          date: DateTime(2026, 12, 24),
        ),
      ];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => HomeTab(onOpenTab: (_) {})),
        GoRoute(
          path: '/repo/:owner/:name/pr/:num',
          builder: (_, st) => Scaffold(body: Text('OPENED:${st.uri}')),
        ),
        GoRoute(
          path: '/repo/:owner/:name/commit',
          builder: (_, st) => Scaffold(body: Text('OPENED:${st.uri}')),
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp.router(
        theme: buildGiteaxTheme(Brightness.light),
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('待我评审'), findsOneWidget);
    expect(find.text('请我评审的 PR'), findsOneWidget);
    expect(find.text('CI 失败'), findsOneWidget);
    expect(find.text('把 CI 弄挂了'), findsOneWidget);

    await tester.tap(find.text('请我评审的 PR'));
    await tester.pumpAndSettle();
    expect(find.textContaining('OPENED:/repo/o/r/pr/5'), findsOneWidget);
    Navigator.of(tester.element(find.textContaining('OPENED:'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('把 CI 弄挂了'));
    await tester.pumpAndSettle();
    expect(find.textContaining('OPENED:/repo/o/r/commit?sha=badsha123456'), findsOneWidget);

    // 单人部署：协作列表为空，不出现这两个区块
    final solo = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(FakeGiteaAdapter((_) => const FakeResponse([]))))
      ..loggedIn = true
      ..repos = const []
      ..notifications = const []
      ..todos = const []
      ..reviewRequests = const []
      ..ciFailures = const [];
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionProvider.overrideWithValue(solo)],
      child: MaterialApp.router(
        theme: buildGiteaxTheme(Brightness.light),
        routerConfig: GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (_, _) => HomeTab(onOpenTab: (_) {})),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('待我评审'), findsNothing);
    expect(find.text('CI 失败'), findsNothing);
  });
}
