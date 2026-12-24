import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/capabilities.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/actions_page.dart';
import 'package:giteax/pages/commit_page.dart';
import 'package:giteax/pages/pr_page.dart';
import 'package:giteax/widgets/ci_status.dart';

import 'fake_gitea.dart';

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

Map<String, dynamic> _commitJson() => {
      'sha': 'abc1234',
      'commit': {
        'message': 'fix something',
        'author': {'name': 'alice', 'date': '2026-12-24T00:00:00Z'},
      },
      'stats': {'additions': 1, 'deletions': 0, 'total': 1},
      'files': [
        {'filename': 'a.txt'},
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('提交状态与 Actions 模型解析', () {
    final cs = CombinedStatus.fromJson({
      'state': '',
      'sha': 'abc',
      'statuses': [
        {'id': 1, 'context': 'ci/build', 'status': 'success', 'description': 'ok'},
        {'id': 2, 'context': 'ci/test', 'status': 'failure', 'target_url': 'https://x/1'},
      ],
    });
    expect(cs.hasAny, isTrue);
    expect(cs.effectiveState, 'failure');
    expect(cs.statuses.first.context, 'ci/build');
    expect(cs.statuses.last.targetUrl, 'https://x/1');

    final empty = CombinedStatus.fromJson({'state': '', 'statuses': []});
    expect(empty.hasAny, isFalse);

    final run = ActionRun.fromJson({
      'id': 5,
      'display_title': 'Build APK',
      'event': 'push',
      'status': 'completed',
      'conclusion': 'failure',
      'head_branch': 'main',
      'created_at': '2026-12-24T00:00:00Z',
    });
    expect(run.title, 'Build APK');
    expect(run.isDone, isTrue);
    expect(run.displayState, 'failure');

    final active = ActionRun.fromJson({'id': 6, 'status': 'in_progress'});
    expect(active.isActive, isTrue);
    expect(active.displayState, 'in_progress');
  });

  test('提交状态与 Actions API 请求/响应', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/commits/abc/status')) {
        return const FakeResponse({
          'state': 'success',
          'sha': 'abc',
          'statuses': [
            {'id': 1, 'context': 'ci/build', 'status': 'success'},
          ],
        });
      }
      if (o.path.endsWith('/actions/runs')) {
        return const FakeResponse({
          'workflow_runs': [
            {'id': 5, 'title': 'Build', 'status': 'completed', 'conclusion': 'success'},
          ],
        });
      }
      if (o.path.endsWith('/actions/runs/5/jobs')) {
        return const FakeResponse({
          'jobs': [
            {'id': 51, 'run_id': 5, 'name': 'build', 'status': 'completed', 'conclusion': 'success'},
          ],
        });
      }
      if (o.path.endsWith('/actions/runs/5/jobs/51/logs')) {
        return const FakeResponse('line1\nline2\n');
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);

    final st = await s.api.commitStatus('o', 'r', 'abc');
    expect(st!.effectiveState, 'success');
    expect(st.statuses.single.context, 'ci/build');

    final runs = await s.api.actionRuns('o', 'r');
    expect(runs.single.title, 'Build');
    final jobs = await s.api.actionJobs('o', 'r', 5);
    expect(jobs.single.name, 'build');
    final logs = await s.api.actionJobLogs('o', 'r', 5, 51);
    expect(logs, contains('line2'));

    await s.api.rerunActionRun('o', 'r', 5);
    expect(adapter.requests.last.method, 'POST');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/actions/runs/5/rerun'));

    await s.api.cancelActionRun('o', 'r', 6);
    expect(adapter.requests.last.method, 'POST');
    expect(adapter.requests.last.path, endsWith('/repos/o/r/actions/runs/6/cancel'));
  });

  testWidgets('提交页展示检查状态，接口不支持时静默隐藏', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/commits/abc1234/status')) {
        return const FakeResponse({
          'state': 'failure',
          'statuses': [
            {
              'id': 1,
              'context': 'ci/build',
              'status': 'failure',
              'description': '单位测试失败',
              'target_url': 'https://gitea.example.com/o/r/actions',
            },
          ],
        });
      }
      if (o.path.endsWith('.diff')) return const FakeResponse('');
      if (o.path.endsWith('/git/commits/abc1234')) {
        return FakeResponse(_commitJson());
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const CommitPage(owner: 'o', name: 'r', sha: 'abc1234'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('检查状态'), findsOneWidget);
    expect(find.text('ci/build'), findsOneWidget);
    expect(find.text('单位测试失败'), findsOneWidget);
    expect(find.text('失败'), findsWidgets);

    // 服务端不支持状态接口：隐藏检查区块并标记能力
    final adapter2 = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/status')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      if (o.path.endsWith('.diff')) return const FakeResponse('');
      return FakeResponse(_commitJson());
    });
    final s2 = _session(adapter2);
    await tester.pumpWidget(_app(
      s2,
      const CommitPage(
        key: ValueKey('commit-unsupported'),
        owner: 'o',
        name: 'r',
        sha: 'abc1234',
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('检查状态'), findsNothing);
    expect(s2.capabilities.supports(Cap.commitStatus), isFalse);
  });

  testWidgets('PR 头部与合并对话框展示检查状态', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/commits/head123/status')) {
        return const FakeResponse({
          'state': 'success',
          'statuses': [
            {'id': 1, 'context': 'ci/build', 'status': 'success'},
          ],
        });
      }
      if (o.path.endsWith('/pulls/3')) {
        return const FakeResponse({
          'number': 3,
          'title': 'PR title',
          'state': 'open',
          'body': '',
          'merged': false,
          'mergeable': true,
          'user': {'login': 'alice'},
          'head': {'label': 'o:feature', 'ref': 'feature', 'sha': 'head123'},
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
      const PrPage(owner: 'o', name: 'r', number: 3),
    ));
    await tester.pumpAndSettle();
    expect(find.text('成功'), findsOneWidget);

    await tester.tap(find.byTooltip('合并合并请求'));
    await tester.pumpAndSettle();
    expect(find.text('检查状态: '), findsOneWidget);
  });

  testWidgets('提交行懒加载状态徽标', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/status')) {
        return const FakeResponse({
          'state': 'pending',
          'statuses': [
            {'id': 1, 'context': 'ci', 'status': 'pending'},
          ],
        });
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    final commit = Commit.fromJson(_commitJson());
    await tester.pumpWidget(_app(
      s,
      Scaffold(
        body: CommitRowWithStatus(commit: commit, owner: 'o', name: 'r'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('等待中'), findsOneWidget);
  });

  testWidgets('Actions：运行列表、任务、日志、重跑与取消', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.method == 'POST' && o.path.endsWith('/runs/5/rerun')) {
        return const FakeResponse({}, status: 204);
      }
      if (o.method == 'POST' && o.path.endsWith('/runs/6/cancel')) {
        return const FakeResponse({}, status: 204);
      }
      if (o.path.endsWith('/actions/runs')) {
        return const FakeResponse({
          'workflow_runs': [
            {
              'id': 5,
              'display_title': 'Build APK',
              'event': 'push',
              'status': 'completed',
              'conclusion': 'failure',
              'head_branch': 'main',
              'started_at': '2026-12-24T00:00:00Z',
            },
            {
              'id': 6,
              'display_title': 'Deploy',
              'event': 'workflow_dispatch',
              'status': 'in_progress',
              'conclusion': '',
              'head_branch': 'main',
            },
          ],
        });
      }
      if (o.path.endsWith('/actions/runs/5/jobs')) {
        return const FakeResponse({
          'jobs': [
            {
              'id': 51,
              'run_id': 5,
              'name': 'build',
              'status': 'completed',
              'conclusion': 'failure',
              'runner_name': 'local-runner',
            },
          ],
        });
      }
      if (o.path.endsWith('/actions/runs/5/jobs/51/logs')) {
        return const FakeResponse('step 1\nstep 2 failed\n');
      }
      if (o.path.endsWith('/actions/runs/6/jobs')) {
        return const FakeResponse({'jobs': []});
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const ActionsPage(owner: 'o', name: 'r'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Build APK'), findsOneWidget);
    expect(find.text('Deploy'), findsOneWidget);

    // 进入失败运行：重跑
    await tester.tap(find.text('Build APK'));
    await tester.pumpAndSettle();
    expect(find.text('build'), findsOneWidget);
    expect(find.text('local-runner'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('run-rerun')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '重跑'));
    await tester.pumpAndSettle();
    expect(
      adapter.requests.any(
        (r) => r.method == 'POST' && r.path.endsWith('/runs/5/rerun'),
      ),
      isTrue,
    );

    // 查看日志
    await tester.tap(find.text('查看日志'));
    await tester.pumpAndSettle();
    expect(find.textContaining('step 2 failed'), findsOneWidget);

    // 返回列表，进入进行中的运行并取消
    Navigator.of(tester.element(find.byType(ActionLogPage))).pop();
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(ActionRunPage))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deploy'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('run-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '取消运行'));
    await tester.pumpAndSettle();
    expect(
      adapter.requests.any(
        (r) => r.method == 'POST' && r.path.endsWith('/runs/6/cancel'),
      ),
      isTrue,
    );
  });

  testWidgets('Actions 接口不支持时降级提示并标记能力', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/actions/runs')) {
        return const FakeResponse({'message': 'not found'}, status: 404);
      }
      return const FakeResponse({});
    });
    final s = _session(adapter);
    await tester.pumpWidget(_app(
      s,
      const ActionsPage(owner: 'o', name: 'r'),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('不支持通过 API 查看 Actions'), findsOneWidget);
    expect(find.text('在浏览器打开'), findsOneWidget);
    expect(s.capabilities.supports(Cap.actions), isFalse);
  });
}
