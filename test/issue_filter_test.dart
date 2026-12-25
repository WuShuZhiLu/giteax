import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/filters.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/repo_page.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Issue _issue(
  int n, {
  String state = 'open',
  String author = 'alice',
  List<String> labels = const [],
  List<String> assignees = const [],
}) =>
    Issue(
      number: n,
      title: 'issue-$n',
      body: '',
      state: state,
      userLogin: author,
      userAvatar: '',
      labels: [for (final l in labels) IssueLabel(name: l, color: 0xFFFF0000)],
      comments: 0,
      createdAt: null,
      updatedAt: null,
      closedAt: null,
      isPull: false,
      assignees: assignees,
    );

Pull _pull(
  int n, {
  String state = 'open',
  String author = 'alice',
  List<String> labels = const [],
  List<String> assignees = const [],
}) =>
    Pull(
      number: n,
      title: 'pr-$n',
      body: '',
      state: state,
      merged: false,
      mergedAt: null,
      userLogin: author,
      userAvatar: '',
      headLabel: 'feature',
      baseRef: 'main',
      comments: 0,
      additions: 0,
      deletions: 0,
      changedFiles: 0,
      createdAt: null,
      updatedAt: null,
      isDraft: false,
      labels: [for (final l in labels) IssueLabel(name: l, color: 0xFFFF0000)],
      assignees: assignees,
    );

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  group('客户端筛选纯函数', () {
    final all = [
      _issue(1, labels: ['bug', 'ui'], author: 'alice', assignees: ['bob']),
      _issue(2, labels: ['bug'], author: 'bob'),
      _issue(3, state: 'closed', labels: ['docs'], author: 'carol'),
    ];

    test('状态筛选', () {
      expect(filterIssues(all, const IssueFilter()).map((e) => e.number), [1, 2]);
      expect(
        filterIssues(all, const IssueFilter(state: 'closed')).map((e) => e.number),
        [3],
      );
      expect(filterIssues(all, const IssueFilter(state: 'all')).length, 3);
    });

    test('标签多选为 AND，作者与指派人单选', () {
      expect(
        filterIssues(all, const IssueFilter(state: 'all', labels: {'bug'})).length,
        2,
      );
      expect(
        filterIssues(all, const IssueFilter(state: 'all', labels: {'bug', 'ui'}))
            .single
            .number,
        1,
      );
      expect(
        filterIssues(all, const IssueFilter(state: 'all', author: 'bob')).single.number,
        2,
      );
      expect(
        filterIssues(all, const IssueFilter(state: 'all', assignee: 'bob'))
            .single
            .number,
        1,
      );
    });

    test('facets 聚合标签 / 作者 / 指派人并排序', () {
      final f = FilterFacets.fromIssues(all);
      expect(f.labels, ['bug', 'docs', 'ui']);
      expect(f.authors, ['alice', 'bob', 'carol']);
      expect(f.assignees, ['bob']);
    });

    test('filterPulls 使用 PR 的 labels 与 assignees', () {
      final pulls = [
        _pull(1, labels: ['release'], assignees: ['alice']),
        _pull(2, labels: ['release'], author: 'bob'),
      ];
      expect(
        filterPulls(pulls, const IssueFilter(state: 'all', labels: {'release'})).length,
        2,
      );
      expect(
        filterPulls(pulls, const IssueFilter(state: 'all', assignee: 'alice')).single.number,
        1,
      );
      final facets = FilterFacets.fromPulls(pulls);
      expect(facets.labels, ['release']);
      expect(facets.authors, ['alice', 'bob']);
      expect(facets.assignees, ['alice']);
    });

    test('extraCount 与 clearExtra', () {
      const f = IssueFilter(state: 'closed', labels: {'a', 'b'}, author: 'x', assignee: 'y');
      expect(f.extraCount, 4);
      final cleared = f.clearExtra();
      expect(cleared.state, 'closed');
      expect(cleared.hasExtra, isFalse);
      expect(cleared.extraCount, 0);
    });
  });

  test('issuesAll 跨页拉全并过滤 PR', () async {
    final adapter = FakeGiteaAdapter((o) {
      final page = o.queryParameters['page']?.toString() ?? '1';
      if (page == '1') {
        return FakeResponse([
          {
            'number': 1,
            'title': 'a',
            'state': 'open',
            'user': {'login': 'alice'},
          },
          {
            'number': 2,
            'title': 'pr',
            'state': 'open',
            'pull_request': {'url': 'x'},
            'user': {'login': 'bob'},
          },
        ], headers: {'x-total-count': '3'});
      }
      return FakeResponse([
        {'number': 3, 'title': 'c', 'state': 'closed', 'user': {'login': 'carol'}},
      ], headers: {'x-total-count': '3'});
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter));
    final list = await s.api.issuesAll('o', 'r');
    expect(list.map((e) => e.number), [1, 3]);
    expect(adapter.requests.length, 2);
  });

  testWidgets('IssuesTab 支持标签筛选与状态切换', (tester) async {
    final adapter = FakeGiteaAdapter((o) => FakeResponse([
          {
            'number': 1,
            'title': '带 bug 标签的 Issue',
            'state': 'open',
            'user': {'login': 'alice'},
            'labels': [
              {'name': 'bug', 'color': 'ff0000'},
            ],
            'assignees': [
              {'login': 'bob'},
            ],
          },
          {
            'number': 2,
            'title': '已关闭的 Issue',
            'state': 'closed',
            'user': {'login': 'carol'},
            'labels': [
              {'name': 'bug', 'color': 'ff0000'},
            ],
          },
        ]));
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..debugSetDio(fakeDio(adapter));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          home: const Scaffold(
            body: IssuesTab(owner: 'o', name: 'r'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('带 bug 标签的 Issue'), findsOneWidget);
    expect(find.text('已关闭的 Issue'), findsNothing);
    expect(find.text('1 项'), findsOneWidget);

    // 打开筛选面板，选择 bug 标签
    await tester.tap(find.text('筛选'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'bug'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.text('筛选结果 1 / 2 项'), findsOneWidget);
    expect(find.text('带 bug 标签的 Issue'), findsOneWidget);

    // 切到「已关闭」
    await tester.tap(find.text('已关闭'));
    await tester.pumpAndSettle();
    expect(find.text('已关闭的 Issue'), findsOneWidget);
    expect(find.text('带 bug 标签的 Issue'), findsNothing);
  });
}
