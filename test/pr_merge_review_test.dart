import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/pr_page.dart';
import 'package:giteax/pages/repo_page.dart';

import 'fake_gitea.dart';

const _diffText = 'diff --git a/a.txt b/a.txt\n'
    '--- a/a.txt\n'
    '+++ b/a.txt\n'
    '@@ -1 +1 @@\n'
    '-old\n'
    '+new\n';

FakeResponse _paged(dynamic o, List<dynamic> items) {
  final page = int.tryParse('${o.queryParameters['page'] ?? '1'}') ?? 1;
  return FakeResponse(page > 1 ? const [] : items);
}

Map<String, dynamic> _pullJson({
  bool merged = false,
  bool mergeable = true,
}) =>
    {
      'number': 3,
      'title': 'PR title',
      'state': merged ? 'closed' : 'open',
      'body': 'PR 描述',
      'merged': merged,
      'mergeable': mergeable,
      'user': {'login': 'alice'},
      'head': {'label': 'o:feature', 'ref': 'feature', 'sha': 'aaa'},
      'base': {'ref': 'main', 'sha': 'bbb'},
      'created_at': '2026-12-24T00:00:00Z',
      'labels': [],
      'assignees': [],
    };

Session _session(FakeGiteaAdapter adapter, {String login = 'alice'}) {
  final s = Session()
    ..server = 'https://gitea.example.com'
    ..token = 'tok'
    ..loggedIn = true
    ..user = GiteaUser(
      login: login,
      fullName: login,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('分支 / 评审 / 请求评审人 API 请求体', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'POST' && o.path.endsWith('/branches')) {
        return const FakeResponse({'name': 'feature/x'}, status: 201);
      }
      if (o.path.endsWith('/pulls/3/reviews') && o.method == 'GET') {
        return const FakeResponse([
          {
            'id': 10,
            'state': 'APPROVED',
            'body': 'LGTM',
            'user': {'login': 'bob'},
            'submitted_at': '2026-12-24T01:00:00Z',
          },
        ]);
      }
      if (o.path.endsWith('/reviews/10/comments')) {
        return const FakeResponse([
          {
            'id': 100,
            'pull_request_review_id': 10,
            'body': '这里可以简化',
            'path': 'a.txt',
            'new_position': 1,
            'old_position': 0,
            'user': {'login': 'bob'},
          },
        ]);
      }
      if (o.method == 'POST' && o.path.endsWith('/pulls/3/reviews')) {
        return const FakeResponse({'id': 11, 'state': 'COMMENT'}, status: 200);
      }
      if (o.path.endsWith('/requested_reviewers')) {
        return const FakeResponse({});
      }
      if (o.method == 'GET' && o.path.endsWith('/pulls/3')) {
        return FakeResponse(_pullJson());
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);

    final b = await s.api.createBranch('o', 'r', 'feature/x', from: 'main');
    expect(b.name, 'feature/x');
    expect(adapter.requests.last.data, {
      'new_branch_name': 'feature/x',
      'old_branch_name': 'main',
    });

    await s.api.deleteBranch('o', 'r', 'feature/x');
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.last.path, endsWith('/branches/feature%2Fx'));

    final reviews = await s.api.pullReviews('o', 'r', 3);
    expect(reviews.single.isApproved, isTrue);
    expect(reviews.single.body, 'LGTM');
    final comments = await s.api.pullReviewComments('o', 'r', 3, 10);
    expect(comments.single.path, 'a.txt');
    expect(comments.single.newPosition, 1);
    expect(comments.single.reviewId, 10);

    await s.api.createPullReview(
      'o',
      'r',
      3,
      event: 'REQUEST_CHANGES',
      body: '请修改',
      comments: const [
        ReviewDraftComment(path: 'a.txt', body: '行内意见', oldPosition: 0, newPosition: 1),
        ReviewDraftComment(path: 'a.txt', body: '旧行意见', oldPosition: 2, newPosition: 0),
      ],
    );
    expect(adapter.requests.last.method, 'POST');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/pulls/3/reviews'));
    expect(adapter.requests.last.data, {
      'event': 'REQUEST_CHANGES',
      'body': '请修改',
      'comments': [
        {'path': 'a.txt', 'body': '行内意见', 'old_position': 0, 'new_position': 1},
        {'path': 'a.txt', 'body': '旧行意见', 'old_position': 2, 'new_position': 0},
      ],
    });

    await s.api.requestReviewers('o', 'r', 3, ['bob']);
    expect(adapter.requests.last.method, 'POST');
    expect(adapter.requests.last.data, {
      'reviewers': ['bob'],
    });
    await s.api.removeRequestedReviewers('o', 'r', 3, ['bob']);
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.last.data, {
      'reviewers': ['bob'],
    });

    await s.api.mergePull(
      'o',
      'r',
      3,
      method: 'squash',
      title: 'squash title',
      message: 'squash body',
      deleteBranch: true,
    );
    expect(adapter.requests.last.method, 'PUT');
    expect(adapter.requests.last.data, {
      'Do': 'squash',
      'merge_title_field': 'squash title',
      'merge_message_field': 'squash body',
      'delete_branch_after_merge': true,
    });
  });

  testWidgets('合并对话框：选择 squash、标题说明与删除分支', (tester) async {
    var merged = false;
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'PUT' && o.path.endsWith('/pulls/3/merge')) {
        merged = true;
        return const FakeResponse({});
      }
      if (o.path.endsWith('/pulls/3')) {
        return FakeResponse(_pullJson(merged: merged));
      }
      if (o.path.endsWith('/timeline')) return const FakeResponse([]);
      if (o.path.endsWith('/pulls/3/reviews')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const PrPage(owner: 'o', name: 'r', number: 3),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('合并合并请求'));
    await tester.pumpAndSettle();
    expect(find.text('创建合并提交'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('merge-squash')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('merge-title')), '新标题');
    await tester.enterText(find.byKey(const ValueKey('merge-message')), '说明');
    await tester.tap(find.byKey(const ValueKey('merge-delete-branch')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('merge-confirm')));
    await tester.pumpAndSettle();

    final put = adapter.requests.lastWhere((r) => r.method == 'PUT');
    expect(put.path, endsWith('/repos/o/r/pulls/3/merge'));
    expect(put.data, {
      'Do': 'squash',
      'merge_title_field': '新标题',
      'merge_message_field': '说明',
      'delete_branch_after_merge': true,
    });
    expect(find.text('Merged'), findsOneWidget);
  });

  testWidgets('不可合并的 PR：显示冲突提示且禁用合并按钮', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/pulls/3')) {
        return FakeResponse(_pullJson(mergeable: false));
      }
      if (o.path.endsWith('/pulls/3/reviews')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const PrPage(owner: 'o', name: 'r', number: 3),
    ));
    await tester.pumpAndSettle();
    expect(find.text('不可合并'), findsOneWidget);
    await tester.tap(find.byTooltip('合并合并请求'));
    await tester.pumpAndSettle();
    expect(find.textContaining('无法合并'), findsOneWidget);
    final btn = tester.widget<FilledButton>(
      find.byKey(const ValueKey('merge-confirm')),
    );
    expect(btn.onPressed, isNull);
  });

  testWidgets('提交评审（批准）并展示评审记录', (tester) async {
    final reviews = <Map<String, dynamic>>[];
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'POST' && o.path.endsWith('/pulls/3/reviews')) {
        final d = o.data as Map;
        final r = {
          'id': 12,
          'user': {'login': 'alice'},
          'body': d['body'],
          'state': 'APPROVED',
          'submitted_at': '2026-12-24T02:00:00Z',
        };
        reviews.add(r);
        return FakeResponse(r);
      }
      if (o.method == 'GET' && o.path.endsWith('/pulls/3/reviews')) {
        return FakeResponse(reviews);
      }
      if (o.path.endsWith('/pulls/3')) return FakeResponse(_pullJson());
      if (o.path.endsWith('/timeline')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const PrPage(owner: 'o', name: 'r', number: 3),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('评审'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('review-body')), '看起来不错');
    await tester.tap(find.byKey(const ValueKey('review-approve')));
    await tester.pumpAndSettle();

    final post = adapter.requests.lastWhere(
      (r) => r.method == 'POST' && r.path.endsWith('/pulls/3/reviews'),
    );
    expect(post.data, {'event': 'APPROVED', 'body': '看起来不错'});
    expect(find.text('看起来不错'), findsWidgets);
    expect(find.text('已批准'), findsOneWidget);
  });

  testWidgets('PR 行内评论：展示已有评论，添加待提交评论并随评审发送', (tester) async {
    final reviews = <Map<String, dynamic>>[
      {
        'id': 10,
        'user': {'login': 'bob'},
        'body': '',
        'state': 'COMMENT',
        'submitted_at': '2026-12-24T01:00:00Z',
      },
    ];
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'POST' && o.path.endsWith('/pulls/3/reviews')) {
        final d = o.data as Map;
        reviews.add({
          'id': 11,
          'user': {'login': 'alice'},
          'body': d['body'] ?? '',
          'state': d['event'],
          'submitted_at': '2026-12-24T03:00:00Z',
        });
        return FakeResponse({'id': 11, 'state': d['event']});
      }
      if (o.method == 'GET' && o.path.endsWith('/pulls/3/reviews')) {
        return FakeResponse(reviews);
      }
      if (o.path.endsWith('/reviews/10/comments')) {
        return const FakeResponse([
          {
            'id': 100,
            'pull_request_review_id': 10,
            'body': '已有行内评论',
            'path': 'a.txt',
            'new_position': 1,
            'old_position': 0,
            'user': {'login': 'bob'},
          },
        ]);
      }
      if (o.path.endsWith('/reviews/11/comments')) {
        return const FakeResponse([]);
      }
      if (o.path.endsWith('.diff')) return const FakeResponse(_diffText);
      if (o.path.endsWith('/pulls/3')) return FakeResponse(_pullJson());
      if (o.path.endsWith('/timeline')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const PrPage(owner: 'o', name: 'r', number: 3, initialTab: 'files'),
    ));
    await tester.pumpAndSettle();

    expect(find.text('已有行内评论'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('diff-comment-a.txt-new-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('inline-comment-field')),
      '这里需要加注释',
    );
    await tester.tap(find.byKey(const ValueKey('inline-comment-add')));
    await tester.pumpAndSettle();
    expect(find.text('这里需要加注释'), findsOneWidget);

    await tester.tap(find.byTooltip('评审'));
    await tester.pumpAndSettle();
    expect(find.textContaining('待提交的行内评论：1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('review-comment')));
    await tester.pumpAndSettle();

    final post = adapter.requests.lastWhere(
      (r) => r.method == 'POST' && r.path.endsWith('/pulls/3/reviews'),
    );
    expect(post.data, {
      'event': 'COMMENT',
      'body': '',
      'comments': [
        {'path': 'a.txt', 'body': '这里需要加注释', 'old_position': 0, 'new_position': 1},
      ],
    });
  });

  testWidgets('请求评审人：选择成员并提交', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/requested_reviewers')) {
        return const FakeResponse({});
      }
      if (o.path.endsWith('/assignees')) {
        return _paged(o, [
          {'login': 'bob'},
          {'login': 'carol'},
        ]);
      }
      if (o.path.endsWith('/pulls/3')) return FakeResponse(_pullJson());
      if (o.path.endsWith('/pulls/3/reviews')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const PrPage(owner: 'o', name: 'r', number: 3),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('pr-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('请求评审人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('bob'));
    await tester.pump();
    await tester.tap(find.text('请求评审'));
    await tester.pumpAndSettle();

    final post = adapter.requests.lastWhere(
      (r) => r.method == 'POST' && r.path.endsWith('/requested_reviewers'),
    );
    expect(post.data, {
      'reviewers': ['bob'],
    });
  });

  testWidgets('分支面板：新建分支并删除分支', (tester) async {
    final branches = ['main', 'feature'];
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'POST' && o.path.endsWith('/branches')) {
        final name = (o.data as Map)['new_branch_name'] as String;
        branches.add(name);
        return FakeResponse({'name': name}, status: 201);
      }
      if (o.method == 'DELETE' && o.path.contains('/branches/')) {
        final name = Uri.decodeComponent(o.path.split('/branches/').last);
        branches.remove(name);
        return const FakeResponse({}, status: 204);
      }
      if (o.path.endsWith('/branches')) {
        return _paged(o, [
          for (final b in branches)
            {
              'name': b,
              'commit': {'id': 'abc'},
            },
        ]);
      }
      if (o.path.endsWith('/tags')) return const FakeResponse([]);
      return const FakeResponse([]);
    });
    final s = _session(adapter);
    String? picked;
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        theme: buildGiteaxTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: TextButton(
                onPressed: () async {
                  picked = await pickBranch(
                    ctx,
                    s,
                    'o',
                    'r',
                    'main',
                    defaultBranch: 'main',
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('feature'), findsOneWidget);
    // 默认分支没有删除按钮
    expect(find.byKey(const ValueKey('branch-delete-main')), findsNothing);

    // 新建分支
    await tester.tap(find.byKey(const ValueKey('branch-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('new-branch-field')), 'topic');
    await tester.tap(find.widgetWithText(FilledButton, '新建分支'));
    await tester.pumpAndSettle();
    final post = adapter.requests.lastWhere((r) => r.method == 'POST');
    expect(post.data, {
      'new_branch_name': 'topic',
      'old_branch_name': 'main',
    });
    expect(picked, 'topic');

    // 再次打开并删除 feature
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('branch-delete-feature')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();
    final del = adapter.requests.lastWhere((r) => r.method == 'DELETE');
    expect(del.path, endsWith('/branches/feature'));
    expect(find.text('feature'), findsNothing);
  });
}
