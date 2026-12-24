import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/cache.dart';
import 'package:giteax/core/session.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  group('ResponseCache', () {
    test('命中返回数据并刷新 LRU 顺序', () {
      final cache = ResponseCache(maxEntries: 2);
      cache.set('a', 1);
      cache.set('b', 2);
      expect(cache.get('a'), 1);
      cache.set('c', 3); // 淘汰最久未用的 b
      expect(cache.get('b'), isNull);
      expect(cache.get('a'), 1);
      expect(cache.get('c'), 3);
      expect(cache.length, 2);
    });

    test('过期条目失效，clear 清空全部', () {
      final cache = ResponseCache(ttl: Duration.zero);
      cache.set('k', 'v');
      expect(cache.get('k'), isNull);
      cache.set('k2', 'v2');
      cache.clear();
      expect(cache.length, 0);
    });
  });

  group('GiteaApi 只读缓存', () {
    Session session(FakeGiteaAdapter adapter) => Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter));

    test('文件内容命中缓存，invalidate 后重新请求', () async {
      final adapter = FakeGiteaAdapter((o) => FakeResponse({
            'name': 'README.md',
            'path': 'README.md',
            'type': 'file',
            'encoding': 'base64',
            'content': 'SGVsbG8=',
          }));
      final s = session(adapter);
      final a = s.api;

      final f1 = await a.file('o', 'r', 'README.md');
      final f2 = await a.file('o', 'r', 'README.md');
      expect(f1.text, 'Hello');
      expect(f2.text, 'Hello');
      expect(adapter.requests.length, 1, reason: '第二次应命中内存缓存');

      a.invalidate();
      await a.file('o', 'r', 'README.md');
      expect(adapter.requests.length, 2, reason: '刷新应绕过缓存');
    });

    test('实时接口（通知 / Issue 列表）不缓存', () async {
      final adapter = FakeGiteaAdapter((o) {
        if (o.path.endsWith('/notifications')) return FakeResponse(<dynamic>[]);
        return FakeResponse(<dynamic>[
          {'number': 1, 'title': 'x', 'state': 'open'},
        ], headers: {'x-total-count': '1'});
      });
      final a = session(adapter).api;

      await a.notifications();
      await a.notifications();
      expect(adapter.requests.length, 2, reason: '通知每次都应请求网络');

      final before = adapter.requests.length;
      await a.issuesPage('o', 'r');
      await a.issuesPage('o', 'r');
      expect(adapter.requests.length - before, 2, reason: 'Issue 列表不缓存');
    });

    test('退出登录清空缓存', () async {
      final adapter = FakeGiteaAdapter((o) => FakeResponse({
            'name': 'a.txt',
            'path': 'a.txt',
            'type': 'file',
            'encoding': 'base64',
            'content': 'YQ==',
          }));
      final s = session(adapter);
      await s.api.file('o', 'r', 'a.txt');
      expect(s.cache.length, greaterThan(0));

      s.cache.clear();
      await s.api.file('o', 'r', 'a.txt');
      expect(adapter.requests.length, 2);
    });
  });
}
