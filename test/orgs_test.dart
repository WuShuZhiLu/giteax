import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/org_page.dart';
import 'package:giteax/pages/repos_tab.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Map<String, dynamic> _repo(String owner, String name) => {
      'id': 1,
      'name': name,
      'full_name': '$owner/$name',
      'owner': {'login': owner, 'avatar_url': ''},
      'description': '',
      'private': false,
      'fork': false,
      'empty': false,
      'language': 'Dart',
      'stars_count': 0,
      'forks_count': 0,
      'open_issues_count': 0,
      'open_pr_counter': 0,
      'default_branch': 'main',
      'updated_at': '2026-01-01T00:00:00Z',
      'created_at': '2025-01-01T00:00:00Z',
      'html_url': '',
      'topics': [],
    };

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  test('userOrgs / orgRepos 解析组织与组织仓库', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/user/orgs')) {
        return const FakeResponse([
          {
            'username': 'acme',
            'full_name': 'Acme Org',
            'avatar_url': '',
            'description': 'Acme team',
          },
          {'login': 'empty-name', 'full_name': ''},
          {'full_name': 'broken'},
        ], headers: {'X-Total-Count': '3'});
      }
      if (o.path.endsWith('/orgs/acme/repos')) {
        return FakeResponse([_repo('acme', 'widgets')],
            headers: const {'X-Total-Count': '1'});
      }
      if (o.path.endsWith('/orgs/acme')) {
        return const FakeResponse({
          'username': 'acme',
          'full_name': 'Acme Org',
          'description': 'Acme team',
          'location': 'Earth',
          'website': 'https://acme.example.com',
        });
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..token = 'tok'
      ..loggedIn = true;
    s.debugSetDio(fakeDio(adapter, baseUrl: 'https://gitea.example.com/api/v1'));

    final orgs = await s.api.userOrgs();
    expect(orgs.map((o) => o.login), ['acme', 'empty-name']);
    expect(orgs.first.fullName, 'Acme Org');

    final info = await s.api.org('acme');
    expect(info.description, 'Acme team');
    expect(info.location, 'Earth');

    final repos = await s.api.orgRepos('acme');
    expect(repos.single.fullName, 'acme/widgets');
  });

  testWidgets('仓库页展示组织入口，可进入组织页查看组织仓库', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/user/repos')) {
        return FakeResponse([_repo('alice', 'dotfiles')]);
      }
      if (o.path.endsWith('/user/orgs')) {
        return const FakeResponse([
          {
            'username': 'acme',
            'full_name': 'Acme Org',
            'avatar_url': '',
            'description': 'Acme team',
          },
        ], headers: {'X-Total-Count': '1'});
      }
      if (o.path.endsWith('/orgs/acme')) {
        return const FakeResponse({
          'username': 'acme',
          'full_name': 'Acme Org',
          'description': 'Acme team',
        });
      }
      if (o.path.endsWith('/orgs/acme/repos')) {
        return FakeResponse([_repo('acme', 'widgets')],
            headers: const {'X-Total-Count': '1'});
      }
      if (o.path.endsWith('/orgs/acme/members')) {
        return const FakeResponse([
          {'login': 'alice', 'full_name': 'Alice', 'avatar_url': ''},
          {'login': 'bob', 'full_name': 'Bob', 'avatar_url': ''},
        ], headers: {'X-Total-Count': '2'});
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..token = 'tok'
      ..user = const GiteaUser(
        login: 'alice',
        fullName: 'Alice',
        email: '',
        avatarUrl: '',
        isAdmin: false,
      )
      ..loggedIn = true
      ..repos = [Repo.fromJson(_repo('alice', 'dotfiles'))];
    s.debugSetDio(fakeDio(adapter, baseUrl: 'https://gitea.example.com/api/v1')
      ..options.headers['Authorization'] = 'token tok');

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: ReposTab())),
        GoRoute(
          path: '/org/:org',
          builder: (_, st) => OrgPage(org: st.pathParameters['org']!),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp.router(
          theme: buildGiteaxTheme(Brightness.light),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('组织'), findsOneWidget);
    expect(find.text('Acme Org'), findsOneWidget);
    await tester.tap(find.text('Acme Org'));
    await tester.pumpAndSettle();

    expect(find.text('widgets'), findsOneWidget);
    expect(find.text('Acme team'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
  });
}
