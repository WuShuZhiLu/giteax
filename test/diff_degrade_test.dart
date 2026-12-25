import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/commit_page.dart';
import 'package:giteax/pages/pr_page.dart';
import 'package:giteax/widgets/diff_view.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

const _diffText = 'diff --git a/a.txt b/a.txt\n'
    '--- a/a.txt\n'
    '+++ b/a.txt\n'
    '@@ -1 +1 @@\n'
    '-old\n'
    '+new\n';

Map<String, dynamic> _commitJson() => {
      'sha': 'abc1234',
      'commit': {
        'message': 'fix something',
        'author': {'name': 'wushuzhilu', 'date': '2026-12-24T00:00:00Z'},
      },
      'stats': {'additions': 1, 'deletions': 1, 'total': 2},
      'files': [
        {'filename': 'a.txt'},
      ],
    };

Widget _wrap(Session s, Widget child) => ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        home: child,
      ),
    );

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('提交页：服务器不支持 diff 时给出明确提示且不显示空差异', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('.diff')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      return FakeResponse(_commitJson());
    });
    final s = Session()..debugSetDio(fakeDio(adapter));

    await tester.pumpWidget(_wrap(
      s,
      const CommitPage(owner: 'o', name: 'r', sha: 'abc1234'),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('当前服务器版本不支持在线查看差异'), findsOneWidget);
    expect(find.text('没有可显示的文件差异'), findsNothing);
    expect(find.text('重试'), findsNothing);
    expect(find.byType(DiffView), findsNothing);
    // 提交信息仍然正常展示
    expect(find.text('fix something'), findsOneWidget);
  });

  testWidgets('提交页：diff 网络错误可重试，成功后渲染差异', (tester) async {
    var diffCalls = 0;
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('.diff')) {
        diffCalls++;
        if (diffCalls == 1) {
          return const FakeResponse({'message': 'boom'}, status: 500);
        }
        return const FakeResponse(_diffText);
      }
      return FakeResponse(_commitJson());
    });
    final s = Session()..debugSetDio(fakeDio(adapter));

    await tester.pumpWidget(_wrap(
      s,
      const CommitPage(owner: 'o', name: 'r', sha: 'abc1234'),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('差异加载失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.byType(DiffView), findsOneWidget);
    expect(find.text('a.txt'), findsOneWidget);
    expect(find.text('new'), findsOneWidget);
    expect(diffCalls, 2);
  });

  testWidgets('PR 文件页：服务器不支持 diff 时给出明确提示', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      switch (o.path) {
        case '/repos/o/r/pulls/1':
          return const FakeResponse({
            'number': 1,
            'title': 'PR one',
            'state': 'open',
            'body': '',
            'user': {'login': 'u'},
            'head': {'label': 'u:feat'},
            'base': {'ref': 'main'},
            'created_at': '2026-12-24T00:00:00Z',
          });
      }
      if (o.path.endsWith('/comments') || o.path.endsWith('/commits')) {
        return const FakeResponse([]);
      }
      if (o.path.endsWith('.diff')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      return const FakeResponse({'message': 'not found'}, status: 404);
    });
    final s = Session()..debugSetDio(fakeDio(adapter));

    await tester.pumpWidget(_wrap(
      s,
      const PrPage(owner: 'o', name: 'r', number: 1, initialTab: 'files'),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('不支持在线查看 PR 差异'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
  });
}
