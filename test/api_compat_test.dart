import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/session.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Session _session(FakeGiteaAdapter adapter) =>
    Session()..debugSetDio(fakeDio(adapter));

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  group('pickReadmeEntry', () {
    TreeEntry e(String name, {String type = 'file'}) =>
        TreeEntry(name: name, path: name, type: type, size: 1, sha: 'x');

    test('只有 README.rst 时也能选中', () {
      final pick = pickReadmeEntry([
        e('src', type: 'dir'),
        e('README.rst'),
        e('LICENSE'),
      ]);
      expect(pick?.name, 'README.rst');
    });

    test('多种候选时优先 Markdown，且大小写不敏感', () {
      expect(
        pickReadmeEntry([e('README.rst'), e('README.md'), e('README.txt')])?.name,
        'README.md',
      );
      expect(
        pickReadmeEntry([e('README.txt'), e('Readme.MD')])?.name,
        'Readme.MD',
      );
    });

    test('忽略目录与相似名', () {
      expect(pickReadmeEntry([e('README', type: 'dir')]), isNull);
      expect(pickReadmeEntry([e('README_old.md'), e('README-dev.txt')]), isNull);
      expect(pickReadmeEntry([e('readme')])?.name, 'readme');
    });
  });

  group('分页与 X-Total-Count', () {
    test('issuesPage：过滤 PR 后 items 变少，但 rawCount/total 保留真实分页信息', () async {
      final adapter = FakeGiteaAdapter((o) {
        final page = int.parse('${o.queryParameters['page'] ?? 1}');
        final data = page == 1
            ? [
                {'number': 1, 'title': 'bug', 'state': 'open'},
                {
                  'number': 2,
                  'title': 'pr',
                  'state': 'open',
                  'pull_request': {'merged': false},
                },
              ]
            : [
                {'number': 3, 'title': 'feature', 'state': 'open'},
              ];
        return FakeResponse(data, headers: {'x-total-count': '3'});
      });
      final api = _session(adapter).api;

      final p1 = await api.issuesPage('o', 'r', state: 'open', page: 1);
      expect(p1.items.map((e) => e.number), [1]);
      expect(p1.rawCount, 2);
      expect(p1.total, 3);

      final p2 = await api.issuesPage('o', 'r', state: 'open', page: 2);
      expect(p2.items.map((e) => e.number), [3]);
      expect(p2.rawCount, 1);
      expect(p2.total, 3);
    });

    test('commitsPage 透传 X-Total-Count', () async {
      final adapter = FakeGiteaAdapter((o) => FakeResponse(
            [
              {
                'sha': 'aaaaaaa1',
                'commit': {
                  'message': 'init',
                  'author': {'name': 'a', 'date': '2026-12-24T00:00:00Z'},
                },
              },
            ],
            headers: {'x-total-count': '41'},
          ));
      final api = _session(adapter).api;
      final p = await api.commitsPage('o', 'r', ref: 'main', page: 1, limit: 1);
      expect(p.items.single.sha, 'aaaaaaa1');
      expect(p.rawCount, 1);
      expect(p.total, 41);
      expect(adapter.requests.single.queryParameters['sha'], 'main');
    });

    test('无 X-Total-Count 且服务端压缩 limit 时，翻到空页为止不漏数据', () async {
      final adapter = FakeGiteaAdapter((o) {
        final page = int.parse('${o.queryParameters['page'] ?? 1}');
        final all = ['main', 'dev', 'feat'];
        // 服务端无视 limit=50，每页只给 2 条
        final start = (page - 1) * 2;
        final data = start >= all.length
            ? <Map<String, dynamic>>[]
            : all.sublist(start, (start + 2).clamp(0, all.length))
                .map((n) => {'name': n, 'commit': {'id': 'x'}})
                .toList();
        return FakeResponse(data);
      });
      final api = _session(adapter).api;
      final branches = await api.branches('o', 'r');
      expect(branches.map((b) => b.name), ['main', 'dev', 'feat']);
      expect(adapter.requests.map((r) => r.queryParameters['page']), [1, 2, 3]);
    });

    test('有 X-Total-Count 时拉够总数即停，不多发请求', () async {
      final adapter = FakeGiteaAdapter((o) {
        final page = int.parse('${o.queryParameters['page'] ?? 1}');
        final data = page == 1
            ? [
                {'name': 'main', 'commit': {'id': 'x'}},
                {'name': 'dev', 'commit': {'id': 'x'}},
              ]
            : [
                {'name': 'feat', 'commit': {'id': 'x'}},
              ];
        return FakeResponse(data, headers: {'x-total-count': '3'});
      });
      final api = _session(adapter).api;
      final branches = await api.branches('o', 'r');
      expect(branches.length, 3);
      expect(adapter.requests.length, 2);
    });

    test('userRepos 合并组织仓库并去重', () async {
      final adapter = FakeGiteaAdapter((o) {
        switch (o.path) {
          case '/user/repos':
            return FakeResponse([
              {'id': 1, 'name': 'a', 'full_name': 'me/a'},
            ], headers: {'x-total-count': '1'});
          case '/user/orgs':
            return FakeResponse([
              {'username': 'org1'},
            ], headers: {'x-total-count': '1'});
          case '/orgs/org1/repos':
            return FakeResponse([
              {'id': 2, 'name': 'b', 'full_name': 'org1/b'},
              {'id': 1, 'name': 'a', 'full_name': 'me/a'},
            ], headers: {'x-total-count': '2'});
        }
        return const FakeResponse({'message': 'not found'}, status: 404);
      });
      final api = _session(adapter).api;
      final repos = await api.userRepos();
      expect(repos.map((r) => r.fullName).toSet(), {'me/a', 'org1/b'});
    });
  });

  group('README 发现', () {
    test('按根目录条目找 README 并取全文（支持 Readme.MD / .rst）', () async {
      final adapter = FakeGiteaAdapter((o) {
        switch (o.path) {
          case '/repos/o/r/contents/':
            return FakeResponse([
              {'name': 'src', 'path': 'src', 'type': 'dir', 'size': 0, 'sha': 's'},
              {'name': 'Readme.MD', 'path': 'Readme.MD', 'type': 'file', 'size': 5, 'sha': 'r'},
            ]);
          case '/repos/o/r/contents/Readme.MD':
            return FakeResponse({
              'name': 'Readme.MD',
              'path': 'Readme.MD',
              'type': 'file',
              'size': 5,
              'encoding': 'base64',
              'content': base64Encode(utf8.encode('hi')),
            });
        }
        return const FakeResponse({'message': 'not found'}, status: 404);
      });
      final api = _session(adapter).api;
      final r = await api.readme('o', 'r', ref: 'main');
      expect(r, isNotNull);
      expect(r!.path, 'Readme.MD');
      expect(r.file.text, 'hi');
    });

    test('根目录没有 README 时返回 null，且不浪费 404 探测请求', () async {
      final adapter = FakeGiteaAdapter((o) {
        if (o.path == '/repos/o/r/contents/') {
          return FakeResponse([
            {'name': 'main.c', 'path': 'main.c', 'type': 'file', 'size': 1, 'sha': 'a'},
          ]);
        }
        return const FakeResponse({'message': 'not found'}, status: 404);
      });
      final api = _session(adapter).api;
      final r = await api.readme('o', 'r', ref: 'main');
      expect(r, isNull);
      expect(adapter.requests.length, 1);
    });
  });
}
