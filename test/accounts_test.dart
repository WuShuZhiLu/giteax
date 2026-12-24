import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:giteax/core/accounts.dart';
import 'package:giteax/core/api.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/login_page.dart';
import 'package:giteax/pages/me_tab.dart';
import 'package:go_router/go_router.dart';

import 'fake_gitea.dart';

const _a = SavedAccount(
  server: 'https://a.example.com',
  token: 'tok-a',
  login: 'alice',
  name: 'Alice',
);

const _b = SavedAccount(
  server: 'https://b.example.com',
  token: 'tok-b',
  login: 'bob',
  name: 'Bob',
);

FakeGiteaAdapter _adapter() => FakeGiteaAdapter((o) {
      final auth = '${o.headers['Authorization'] ?? ''}';
      if (o.path.endsWith('/user')) {
        if (auth.contains('tok-bad')) {
          return const FakeResponse({'message': 'bad token'}, status: 401);
        }
        final login = auth.contains('tok-b') ? 'bob' : 'alice';
        return FakeResponse({'login': login, 'full_name': login, 'avatar_url': ''});
      }
      if (o.path.endsWith('/version')) {
        return const FakeResponse({'version': '1.22.0'});
      }
      return const FakeResponse(<dynamic>[]);
    });

Session _session(FakeGiteaAdapter adapter) {
  final s = Session()
    ..server = _a.server
    ..token = _a.token
    ..user = GiteaUser.fromJson({'login': 'alice', 'full_name': 'Alice'})
    ..loggedIn = true
    ..accounts = [_a, _b]
    ..activeAccountId = _a.id;
  s.debugMakeDio = (srv, tok, trust) => fakeDio(adapter, baseUrl: '$srv/api/v1')
    ..options.headers['Authorization'] = 'token $tok';
  return s;
}

void main() {
  test('SavedAccount JSON 往返与 id 计算', () {
    final j = _a.toJson();
    final back = SavedAccount.fromJson(j);
    expect(back.server, _a.server);
    expect(back.token, _a.token);
    expect(back.login, _a.login);
    expect(back.name, _a.name);
    expect(back.id, '${_a.server}#${_a.login}');
    expect(_a.id == _b.id, isFalse);
  });

  test('switchAccount 验证后切换账号并清空旧状态', () async {
    final adapter = _adapter();
    final s = _session(adapter);
    s.repos = const [];
    s.notifications = const [];
    s.todos = const [];
    s.recentRepos = const [];

    await s.switchAccount(_b.id);
    await Future<void>.delayed(Duration.zero);

    expect(s.server, _b.server);
    expect(s.token, _b.token);
    expect(s.user?.login, 'bob');
    expect(s.activeAccountId, _b.id);
    expect(s.loggedIn, isTrue);
    expect(s.repos, isNull);
    expect(s.notifications, isNull);
    expect(s.todos, isNull);
    expect(s.recentRepos, isEmpty);
    expect(s.serverVersion, '1.22.0');
    expect(
      adapter.requests.any((r) =>
          r.path.endsWith('/user') && '${r.headers['Authorization']}'.contains('tok-b')),
      isTrue,
    );
  });

  test('switchAccount 失败时保持原账号不变', () async {
    final adapter = _adapter();
    final s = _session(adapter);
    s.accounts = [
      _a,
      const SavedAccount(
        server: 'https://b.example.com',
        token: 'tok-bad',
        login: 'bob',
      ),
    ];
    await expectLater(
      s.switchAccount(s.accounts[1].id),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(s.server, _a.server);
    expect(s.token, _a.token);
    expect(s.user?.login, 'alice');
    expect(s.activeAccountId, _a.id);
  });

  test('removeAccount 移除其他账号保留当前，移除当前账号则登出', () async {
    final adapter = _adapter();
    final s = _session(adapter);
    await s.removeAccount(_b.id);
    expect(s.accounts.map((a) => a.id), [_a.id]);
    expect(s.loggedIn, isTrue);

    await s.removeAccount(_a.id);
    expect(s.accounts, isEmpty);
    expect(s.loggedIn, isFalse);
    expect(s.user, isNull);
    expect(s.token, isEmpty);
  });

  test('setTrustSelf / setAllowHttp 回写当前已保存账号', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final adapter = _adapter();
    final s = _session(adapter);
    await s.setTrustSelf(false);
    await s.setAllowHttp(false);
    final a = s.accounts.firstWhere((x) => x.id == _a.id);
    expect(a.trustSelf, isFalse);
    expect(a.allowHttp, isFalse);
    expect(a.token, _a.token);
    // 其他账号不受影响
    final b = s.accounts.firstWhere((x) => x.id == _b.id);
    expect(b.trustSelf, isTrue);
    expect(b.allowHttp, isTrue);
  });

  testWidgets('「我的」页展示账号列表并可切换与进入添加账号', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final adapter = _adapter();
    final s = Session()
      ..accounts = [_a, _b]
      ..server = _a.server
      ..token = _a.token
      ..user = GiteaUser.fromJson({'login': 'alice'})
      ..loggedIn = true
      ..activeAccountId = _a.id;
    s.debugMakeDio = (srv, tok, trust) => fakeDio(adapter, baseUrl: '$srv/api/v1')
      ..options.headers['Authorization'] = 'token $tok';

    final router = GoRouter(
      initialLocation: '/',
      redirect: (context, state) {
        final atLogin = state.matchedLocation == '/login';
        if (!s.loggedIn) return atLogin ? null : '/login';
        return null;
      },
      routes: [
        GoRoute(path: '/', builder: (_, __) => const MeTab()),
        GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('账号'), findsOneWidget);
    expect(find.text('Alice'), findsWidgets);
    expect(find.text('Bob'), findsOneWidget);

    // 点击 Bob 切换账号
    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();
    expect(s.user?.login, 'bob');
    expect(s.activeAccountId, _b.id);

    // 添加账号进入登录页（不清回首页）
    await tester.tap(find.text('添加账号'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('已保存的账号'), findsOneWidget);
    expect(find.text('或添加新账号'), findsOneWidget);
  });

  testWidgets('登录页展示已保存账号并可点击切换', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final adapter = _adapter();
    final s = Session()
      ..accounts = [_a, _b]
      ..server = _a.server
      ..token = _a.token
      ..user = GiteaUser.fromJson({'login': 'alice'})
      ..loggedIn = true
      ..activeAccountId = _a.id;
    s.debugMakeDio = (srv, tok, trust) => fakeDio(adapter, baseUrl: '$srv/api/v1')
      ..options.headers['Authorization'] = 'token $tok';

    final router = GoRouter(
      initialLocation: '/login?add=1',
      redirect: (context, state) {
        final atLogin = state.matchedLocation == '/login';
        final adding = state.uri.queryParameters['add'] == '1';
        if (!s.loggedIn) return atLogin ? null : '/login';
        if (atLogin && !adding) return '/';
        return null;
      },
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
        GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('HOME'))),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已保存的账号'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('当前'), findsOneWidget);

    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();
    expect(s.user?.login, 'bob');
    expect(find.text('HOME'), findsOneWidget);
  });
}
