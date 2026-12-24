import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  test('首次安装 / 没有保存 Token：不发请求、不报错，直接停在登录页', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    // 不注入假 Dio，走真实 _makeDio：空服务器也不能因 baseUrl 抛异常。
    final s = Session();
    await s.init().timeout(const Duration(seconds: 2));

    expect(s.ready, isTrue);
    expect(s.loggedIn, isFalse);
    expect(s.token, isEmpty);
    expect(s.accounts, isEmpty);
    expect(s.autoLoginError, isNull);
    expect(s.dio.options.baseUrl, 'https://gitea.invalid/api/v1');
  });

  test('有保存的 Token：调 /user 自动登录成功后才进入已登录状态', () async {
    SharedPreferences.setMockInitialValues({
      'server': 'https://gitea.example.com',
    });
    FlutterSecureStorage.setMockInitialValues({'token': 'tok-good'});

    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/user')) {
        return const FakeResponse({'login': 'alice', 'full_name': 'Alice'});
      }
      if (o.path.endsWith('/version')) {
        return const FakeResponse({'version': '1.22.0'});
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session();
    s.debugMakeDio = (srv, tok, trust) => fakeDio(adapter, baseUrl: '$srv/api/v1')
      ..options.headers['Authorization'] = 'token $tok';

    await s.init().timeout(const Duration(seconds: 2));
    // 冷启动在启动页内完成自动登录，ready 时已经直接是已登录状态（后续落首页）。
    expect(s.ready, isTrue);
    expect(s.loggedIn, isTrue);
    expect(s.user?.login, 'alice');
    expect(s.token, 'tok-good');
    expect(s.serverVersion, '1.22.0');
    expect(adapter.requests.any((r) => r.path.endsWith('/user')), isTrue);
  });

  test('保存的 Token 失效（401）：清掉 Token，留在登录页并给出错误', () async {
    SharedPreferences.setMockInitialValues({
      'server': 'https://gitea.example.com',
    });
    FlutterSecureStorage.setMockInitialValues({'token': 'tok-bad'});

    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/user')) {
        return const FakeResponse({'message': 'token expired'}, status: 401);
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session();
    s.debugMakeDio = (srv, tok, trust) => fakeDio(adapter, baseUrl: '$srv/api/v1');

    await s.init().timeout(const Duration(seconds: 2));

    expect(s.loggedIn, isFalse);
    expect(s.token, isEmpty);
    expect(s.user, isNull);
    expect(s.autoLoginError, contains('失效'));
    expect(await const FlutterSecureStorage().read(key: 'token'), isNull);
  });

  test('自动登录遇服务器错误：保留 Token，报错可重试', () async {
    SharedPreferences.setMockInitialValues({
      'server': 'https://gitea.example.com',
    });
    FlutterSecureStorage.setMockInitialValues({'token': 'tok-ok'});

    var fail = true;
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/user')) {
        if (fail) {
          return const FakeResponse({'message': 'server busy'}, status: 500);
        }
        return const FakeResponse({'login': 'bob', 'full_name': 'Bob'});
      }
      if (o.path.endsWith('/version')) {
        return const FakeResponse({'version': '1.22.0'});
      }
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session();
    s.debugMakeDio = (srv, tok, trust) => fakeDio(adapter, baseUrl: '$srv/api/v1');

    await s.init().timeout(const Duration(seconds: 2));

    expect(s.loggedIn, isFalse);
    expect(s.autoLoginError, isNotNull);
    expect(await const FlutterSecureStorage().read(key: 'token'), 'tok-ok');

    fail = false;
    await s.retryAutoLogin().timeout(const Duration(seconds: 2));

    expect(s.loggedIn, isTrue);
    expect(s.user?.login, 'bob');
    expect(s.autoLoginError, isNull);
  });
}
