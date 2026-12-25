import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/diff.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/pr_page.dart';
import 'package:giteax/widgets/diff_view.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

const _diffText = 'diff --git a/a.txt b/a.txt\n'
    '--- a/a.txt\n'
    '+++ b/a.txt\n'
    '@@ -1 +1 @@\n'
    '-old\n'
    '+new\n'
    'diff --git a/b.txt b/b.txt\n'
    '--- a/b.txt\n'
    '+++ b/b.txt\n'
    '@@ -1 +1 @@\n'
    '-old-b\n'
    '+new-b\n';

Map<String, dynamic> _pullJson() => {
      'number': 3,
      'title': 'PR title',
      'state': 'open',
      'body': '',
      'merged': false,
      'user': {'login': 'alice'},
      'head': {'label': 'o:feature', 'ref': 'feature'},
      'base': {'ref': 'main'},
      'created_at': '2026-12-24T00:00:00Z',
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
  test('Session 本地 viewed 标记可切换且按 PR 隔离', () async {
    final s = Session()..server = 'https://gitea.example.com';
    final key = s.prFileKey('o', 'r', 3);
    expect(s.viewedPrFiles(key), isEmpty);

    await s.togglePrFileViewed(key, 'a.txt');
    expect(s.viewedPrFiles(key), {'a.txt'});
    expect(s.viewedPrFiles(s.prFileKey('o', 'r', 4)), isEmpty);

    await s.togglePrFileViewed(key, 'a.txt');
    expect(s.viewedPrFiles(key), isEmpty);
  });

  testWidgets('DiffView 已读文件默认折叠，点复选框触发回调', (tester) async {
    final toggled = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        home: Scaffold(
          body: ListView(
            children: [
              DiffView(
                doc: parseUnifiedDiff(_diffText),
                viewedPaths: {'a.txt'},
                onToggleViewed: (path, _) => toggled.add(path),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('new-b'), findsOneWidget, reason: '未读文件默认展开');
    expect(find.text('new'), findsNothing, reason: '已读文件默认折叠');

    await tester.tap(find.byIcon(Icons.check_box).first);
    await tester.pumpAndSettle();
    expect(toggled, ['a.txt']);
  });

  testWidgets('PR 文件页展示已读进度并响应标记', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('.diff')) return const FakeResponse(_diffText);
      if (o.path.endsWith('/pulls/3')) return FakeResponse(_pullJson());
      if (o.path.endsWith('/timeline')) return const FakeResponse(<dynamic>[]);
      return const FakeResponse(<dynamic>[]);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter));
    await tester.pumpWidget(_wrap(
      s,
      const PrPage(owner: 'o', name: 'r', number: 3, initialTab: 'files'),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('已读 0 / 2'), findsOneWidget);
    expect(find.text('new'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.check_box_outline_blank).first);
    await tester.pumpAndSettle();

    expect(find.textContaining('已读 1 / 2'), findsOneWidget);
    expect(find.text('new'), findsNothing, reason: '标记已读后自动折叠');
  });
}
