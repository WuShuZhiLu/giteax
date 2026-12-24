import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/capabilities.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/blame_page.dart';
import 'package:giteax/pages/file_page.dart';
import 'package:giteax/pages/pr_page.dart';
import 'package:giteax/widgets/diff_view.dart';

import 'fake_gitea.dart';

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

Map<String, dynamic> _commitJson({
  String sha = 'abc1234567890',
  String message = '修改文件',
}) =>
    {
      'sha': sha,
      'commit': {
        'message': message,
        'author': {'name': 'alice', 'date': '2026-12-24T00:00:00Z'},
      },
      'stats': {'additions': 1, 'deletions': 0, 'total': 1},
      'files': [
        {'filename': 'file.txt'},
      ],
    };

String _fileContentJson(String text) => jsonEncode({
      'name': 'file.txt',
      'size': utf8.encode(text).length,
      'content': base64Encode(utf8.encode(text)),
      'encoding': 'base64',
    });

const _twoFileDiff = 'diff --git a/a.txt b/a.txt\n'
    '--- a/a.txt\n'
    '+++ b/a.txt\n'
    '@@ -1 +1 @@\n'
    '-a b\n'
    '+a  b\n'
    'diff --git a/b.txt b/b.txt\n'
    '--- a/b.txt\n'
    '+++ b/b.txt\n'
    '@@ -1 +1 @@\n'
    '-old\n'
    '+new\n';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('parseBlame 兼容多种响应形态', () {
    final a = parseBlame({
      'lines': [
        {
          'sha': 'aaa1111',
          'author': {'name': 'Alice', 'login': 'alice', 'date': '2026-12-24T00:00:00Z'},
          'text': 'hello',
        },
        {
          'commit': {'sha': 'bbb2222', 'author': {'name': 'Bob'}},
          'line': 'world',
        },
      ],
    });
    expect(a.length, 2);
    expect(a[0].sha, 'aaa1111');
    expect(a[0].authorDisplay, 'alice');
    expect(a[0].text, 'hello');
    expect(a[1].sha, 'bbb2222');
    expect(a[1].authorName, 'Bob');
    expect(a[1].text, 'world');

    final b = parseBlame([
      {'commit_id': 'ccc3333', 'code': 'x', 'author_name': 'Carol'},
    ]);
    expect(b.single.sha, 'ccc3333');
    expect(b.single.text, 'x');
    expect(b.single.authorName, 'Carol');
    expect(parseBlame('bad'), isEmpty);
  });

  testWidgets('Blame 页展示分段与行文本，点击提交头进入提交', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.contains('/blame/')) {
        return const FakeResponse({
          'lines': [
            {
              'sha': 'aaa1111',
              'author': {'login': 'alice', 'name': 'Alice', 'date': '2026-12-24T00:00:00Z'},
              'text': 'first line',
            },
            {
              'sha': 'aaa1111',
              'author': {'login': 'alice', 'name': 'Alice', 'date': '2026-12-24T00:00:00Z'},
              'text': 'second line',
            },
            {
              'sha': 'bbb2222',
              'author': {'login': 'bob', 'name': 'Bob', 'date': '2026-12-23T00:00:00Z'},
              'text': 'third line',
            },
          ],
        });
      }
      if (o.path.endsWith('/status')) {
        return const FakeResponse({'state': 'success', 'statuses': []});
      }
      if (o.path.endsWith('.diff')) return const FakeResponse('');
      if (o.path.contains('/git/commits/')) {
        return FakeResponse(_commitJson(sha: 'bbb2222', message: 'Bob 的提交'));
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const BlamePage(owner: 'o', name: 'r', path: 'file.txt', ref: 'main'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('first line'), findsOneWidget);
    expect(find.text('second line'), findsOneWidget);
    expect(find.text('third line'), findsOneWidget);
    expect(find.textContaining('alice'), findsOneWidget);
    expect(find.text('aaa1111'), findsOneWidget);
    expect(find.text('bbb2222'), findsOneWidget);
    expect(
      adapter.requests.any((r) => r.path.endsWith('/repos/o/r/blame/main/file.txt')),
      isTrue,
    );

    await tester.tap(find.text('bbb2222'));
    await tester.pumpAndSettle();
    expect(find.text('Bob 的提交'), findsOneWidget);
  });

  testWidgets('Blame 接口不支持时降级提示并标记能力', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.contains('/blame/')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const BlamePage(owner: 'o', name: 'r', path: 'file.txt'),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('不支持通过 API 查看 Blame'), findsOneWidget);
    expect(find.text('在浏览器打开 Blame'), findsOneWidget);
    expect(s.capabilities.supports(Cap.blame), isFalse);
  });

  testWidgets('文件页：行号永久链接、文件历史入口与 Blame 入口', (tester) async {
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.contains('/contents/file.txt')) {
        return FakeResponse(_fileContentJson('line one\nline two\n'));
      }
      if (o.path.endsWith('/commits')) {
        if (o.queryParameters['path'] != null) {
          return FakeResponse([
            _commitJson(sha: 'hist1234567', message: '只改这个文件的提交'),
          ]);
        }
        return FakeResponse([_commitJson()]);
      }
      if (o.path.endsWith('/status')) {
        return const FakeResponse({
          'state': 'success',
          'statuses': [
            {'id': 1, 'context': 'ci', 'status': 'success'},
          ],
        });
      }
      if (o.path.contains('/blame/')) {
        return const FakeResponse({
          'lines': [
            {
              'sha': 'abc1234',
              'author': {'login': 'alice', 'name': 'Alice'},
              'text': 'line one',
            },
          ],
        });
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const FilePage(owner: 'o', name: 'r', path: 'file.txt', ref: 'main'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('line one'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('code-line-2')));
    await tester.pumpAndSettle();
    expect(
      clipboard.single,
      'https://gitea.example.com/o/r/src/commit/abc1234567890/file.txt#L2',
    );
    expect(find.text('已复制第 2 行链接'), findsOneWidget);

    // 文件历史
    await tester.tap(find.byKey(const ValueKey('file-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('文件历史'));
    await tester.pumpAndSettle();
    final histReq = adapter.requests.lastWhere(
      (r) => r.path.endsWith('/commits') && r.queryParameters['path'] == 'file.txt',
    );
    expect(histReq.queryParameters['path'], 'file.txt');
    expect(histReq.queryParameters['sha'], 'main');
    expect(find.text('只改这个文件的提交'), findsOneWidget);
    expect(find.text('成功'), findsOneWidget);

    Navigator.of(tester.element(find.text('只改这个文件的提交'))).pop();
    await tester.pumpAndSettle();

    // Blame
    await tester.tap(find.byKey(const ValueKey('file-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('追溯（Blame）'));
    await tester.pumpAndSettle();
    expect(find.text('追溯（Blame）'), findsWidgets);
    expect(find.text('line one'), findsWidgets);
    expect(find.text('abc1234'), findsOneWidget);
  });

  testWidgets('PR 文件页：并排视图、忽略空白与跳转到文件', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('.diff')) return const FakeResponse(_twoFileDiff);
      if (o.path.endsWith('/pulls/3')) {
        return const FakeResponse({
          'number': 3,
          'title': 'PR',
          'state': 'open',
          'body': '',
          'merged': false,
          'mergeable': true,
          'user': {'login': 'alice'},
          'head': {'label': 'o:feature', 'ref': 'feature'},
          'base': {'ref': 'main'},
          'created_at': '2026-12-24T00:00:00Z',
        });
      }
      if (o.path.endsWith('/pulls/3/reviews')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const PrPage(owner: 'o', name: 'r', number: 3, initialTab: 'files'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('a.txt'), findsOneWidget);
    expect(find.text('b.txt'), findsOneWidget);
    expect(find.text('a  b'), findsOneWidget);

    // 忽略空白：a.txt 的纯空白 hunk 被过滤
    await tester.tap(find.byKey(const ValueKey('diff-ignore-ws-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('a  b'), findsNothing);
    expect(find.text('b.txt'), findsOneWidget);

    // 恢复显示并切换并排视图
    await tester.tap(find.byKey(const ValueKey('diff-ignore-ws-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('diff-split-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('a  b'), findsOneWidget);
    expect(find.byType(DiffView), findsOneWidget);

    // 跳转到文件：只保留所选文件
    await tester.tap(find.byKey(const ValueKey('diff-jump-file')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('b.txt').last);
    await tester.pumpAndSettle();
    expect(find.text('b.txt'), findsWidgets);
    expect(find.text('a.txt'), findsNothing);

    // 顶部筛选输入恢复全部
    await tester.enterText(find.byKey(const ValueKey('diff-path-filter')), '');
    await tester.pumpAndSettle();
    expect(find.text('a.txt'), findsOneWidget);
  });
}
