import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/api.dart';
import 'package:giteax/core/session.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

FakeResponse _loginRoutes(dynamic o, {bool httpsFails = false}) {
  if (httpsFails && o.uri.scheme == 'https') {
    return const FakeResponse({'message': 'down'}, status: 500);
  }
  switch (o.path) {
    case '/user':
      return const FakeResponse({'login': 'me', 'full_name': 'Me'});
    case '/version':
      return const FakeResponse({'version': '1.28.5'});
    case '/notifications':
      return const FakeResponse([]);
  }
  return const FakeResponse([], headers: {'x-total-count': '0'});
}

Session _loginSession(FakeGiteaAdapter adapter) {
  return Session()
    ..debugMakeDio = (srv, tok, trust) =>
        fakeDio(adapter, baseUrl: '$srv/api/v1');
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  test('version() 解析服务端版本号', () async {
    final adapter = FakeGiteaAdapter((o) =>
        const FakeResponse({'version': '1.28.5+dev'}));
    final s = Session()..debugSetDio(fakeDio(adapter));
    expect(await s.api.version(), '1.28.5+dev');
  });

  test('登录未带协议：走 HTTPS，并保存服务端版本', () async {
    final adapter = FakeGiteaAdapter((o) => _loginRoutes(o));
    final s = _loginSession(adapter);
    await s.login(
      serverUrl: 'gitea.example.com/',
      tokenValue: 't',
      trust: false,
      allow: true,
    );
    await Future<void>.delayed(Duration.zero);

    expect(s.server, 'https://gitea.example.com');
    expect(s.loggedIn, isTrue);
    expect(s.serverVersion, '1.28.5');
    expect(adapter.requests.first.uri.scheme, 'https');
    expect(adapter.requests.first.uri.path, '/api/v1/user');
  });

  test('HTTPS 连不上且允许明文时回落 HTTP', () async {
    final adapter = FakeGiteaAdapter((o) => _loginRoutes(o, httpsFails: true));
    final s = _loginSession(adapter);
    await s.login(
      serverUrl: 'gitea.example.com',
      tokenValue: 't',
      trust: true,
      allow: true,
    );
    await Future<void>.delayed(Duration.zero);

    expect(s.server, 'http://gitea.example.com');
    expect(s.loggedIn, isTrue);
    final schemes = adapter.requests.map((r) => r.uri.scheme).toSet();
    expect(schemes, {'https', 'http'});
  });

  test('显式 HTTPS 失败不会偷偷降级到 HTTP', () async {
    final adapter = FakeGiteaAdapter((o) => _loginRoutes(o, httpsFails: true));
    final s = _loginSession(adapter);
    await expectLater(
      s.login(
        serverUrl: 'https://gitea.example.com',
        tokenValue: 't',
        trust: true,
        allow: true,
      ),
      throwsA(isA<ApiException>()),
    );
    expect(
      adapter.requests.every((r) => r.uri.scheme == 'https'),
      isTrue,
      reason: '用户明确写了 https 就不应回退 http',
    );
  });

  group('diff 接口的错误语义', () {
    test('commitDiff 404 标记为接口不支持', () async {
      final adapter = FakeGiteaAdapter(
        (o) => const FakeResponse({'message': 'not found'}, status: 404),
      );
      final s = Session()..debugSetDio(fakeDio(adapter));
      await expectLater(
        s.api.commitDiff('o', 'r', 'abc'),
        throwsA(isA<ApiException>()
            .having((e) => e.unsupported, 'unsupported', isTrue)
            .having((e) => e.status, 'status', 404)),
      );
    });

    test('pullDiff 405 / 500 区分 unsupported', () async {
      final a405 = FakeGiteaAdapter(
        (o) => const FakeResponse({'message': 'method not allowed'}, status: 405),
      );
      final s1 = Session()..debugSetDio(fakeDio(a405));
      await expectLater(
        s1.api.pullDiff('o', 'r', 1),
        throwsA(isA<ApiException>()
            .having((e) => e.unsupported, 'unsupported', isTrue)),
      );

      final a500 = FakeGiteaAdapter(
        (o) => const FakeResponse({'message': 'boom'}, status: 500),
      );
      final s2 = Session()..debugSetDio(fakeDio(a500));
      await expectLater(
        s2.api.pullDiff('o', 'r', 1),
        throwsA(isA<ApiException>()
            .having((e) => e.unsupported, 'unsupported', isFalse)),
      );
    });

    test('diff 成功返回纯文本', () async {
      final adapter = FakeGiteaAdapter(
        (o) => const FakeResponse('diff --git a/a b/a\n'),
      );
      final s = Session()..debugSetDio(fakeDio(adapter));
      expect(await s.api.commitDiff('o', 'r', 'abc'), startsWith('diff --git'));
      expect(adapter.requests.single.uri.path, '/api/v1/repos/o/r/git/commits/abc.diff');
    });
  });
}
