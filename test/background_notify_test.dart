import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/background.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/notification_poller.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/me_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppNotification _n(int id, {bool unread = true, String kind = 'issue'}) =>
    AppNotification(
      id: id,
      unread: unread,
      updatedAt: DateTime(2026, 12, 24),
      repoFullName: 'o/r',
      repoOwner: 'o',
      repoName: 'r',
      subjectTitle: '通知 $id',
      subjectType: kind == 'pull' ? 'Pull' : 'Issue',
      subjectState: 'open',
      kind: kind,
      number: id,
      commitSha: kind == 'commit' ? 'abc123' : null,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('computePollOutcome：首次只建基线，后续只提醒新未读，排除本地已读', () {
    final first = computePollOutcome(
      fetched: [_n(1), _n(2), _n(3, unread: false)],
      seenIds: {},
      localReadIds: {2},
      initialized: false,
    );
    expect(first.fresh, isEmpty);
    expect(first.nextSeen, {1});

    final second = computePollOutcome(
      fetched: [_n(1), _n(2), _n(4)],
      seenIds: {1},
      localReadIds: {2},
      initialized: true,
    );
    expect(second.fresh.map((e) => e.id), [4]);
    expect(second.nextSeen, {1, 4});

    final read = computePollOutcome(
      fetched: [_n(4, unread: false), _n(5)],
      seenIds: {1, 4},
      localReadIds: {},
      initialized: true,
    );
    expect(read.fresh.map((e) => e.id), [5]);
    expect(read.nextSeen, {5});
  });

  test('computePollOutcome：已见集合上限 500', () {
    final seen = {for (var i = 1; i <= 500; i++) i};
    final fetched = [for (var i = 2; i <= 501; i++) _n(i)];
    final out = computePollOutcome(
      fetched: fetched,
      seenIds: seen,
      localReadIds: {},
      initialized: true,
    );
    expect(out.fresh.map((e) => e.id), [501]);
    expect(out.nextSeen.length, lessThanOrEqualTo(500));
  });

  test('inQuietHours：跨午夜与同日时段', () {
    expect(inQuietHours(23 * 60, 22 * 60, 7 * 60), isTrue);
    expect(inQuietHours(6 * 60 + 59, 22 * 60, 7 * 60), isTrue);
    expect(inQuietHours(7 * 60, 22 * 60, 7 * 60), isFalse);
    expect(inQuietHours(12 * 60, 22 * 60, 7 * 60), isFalse);
    expect(inQuietHours(13 * 60 + 30, 13 * 60, 14 * 60), isTrue);
    expect(inQuietHours(14 * 60, 13 * 60, 14 * 60), isFalse);
    expect(inQuietHours(13 * 60 + 30, -1, -1), isFalse);
    expect(inQuietHours(13 * 60 + 30, 13 * 60, 13 * 60), isFalse);
  });

  test('notificationPayload 与通知页跳转规则一致', () {
    expect(notificationPayload(_n(9, kind: 'issue')), '/repo/o/r/issue/9');
    expect(notificationPayload(_n(9, kind: 'pull')), '/repo/o/r/pr/9');
    expect(notificationPayload(_n(9, kind: 'commit')), '/repo/o/r/commit?sha=abc123');
  });

  test('processBackgroundPoll：基线、去重、免打扰与关闭', () async {
    SharedPreferences.setMockInitialValues({
      'notifEnabled': true,
      'notifQuietEnabled': false,
    });
    final prefs = await SharedPreferences.getInstance();
    final shown = <String>[];

    // 首次：只建基线
    await processBackgroundPoll(
      prefs: prefs,
      fetched: [_n(1), _n(2)],
      now: DateTime(2026, 12, 24, 10),
      show: (n, payload) async => shown.add('${n.id}:$payload'),
    );
    expect(shown, isEmpty);
    expect(parseIntSet(prefs.getString('notifSeenIds')), {1, 2});
    expect(prefs.getBool('notifSeenInitialized'), isTrue);

    // 第二次：新增 id=3 提醒一次
    await processBackgroundPoll(
      prefs: prefs,
      fetched: [_n(1), _n(2), _n(3)],
      now: DateTime(2026, 12, 24, 10),
      show: (n, payload) async => shown.add('${n.id}:$payload'),
    );
    expect(shown, ['3:/repo/o/r/issue/3']);

    // 没有新通知不重复提醒
    shown.clear();
    await processBackgroundPoll(
      prefs: prefs,
      fetched: [_n(1), _n(2), _n(3)],
      now: DateTime(2026, 12, 24, 10),
      show: (n, payload) async => shown.add('${n.id}:$payload'),
    );
    expect(shown, isEmpty);

    // 免打扰时段：不提醒但记录已见
    await prefs.setBool('notifQuietEnabled', true);
    await prefs.setInt('notifQuietStart', 22 * 60);
    await prefs.setInt('notifQuietEnd', 7 * 60);
    await processBackgroundPoll(
      prefs: prefs,
      fetched: [_n(1), _n(2), _n(3), _n(4)],
      now: DateTime(2026, 12, 24, 23),
      show: (n, payload) async => shown.add('${n.id}:$payload'),
    );
    expect(shown, isEmpty);
    expect(parseIntSet(prefs.getString('notifSeenIds')).contains(4), isTrue);

    // 关闭开关后不处理
    shown.clear();
    await prefs.setBool('notifQuietEnabled', false);
    await prefs.setBool('notifEnabled', false);
    await processBackgroundPoll(
      prefs: prefs,
      fetched: [_n(1), _n(2), _n(3), _n(4), _n(5)],
      now: DateTime(2026, 12, 24, 10),
      show: (n, payload) async => shown.add('${n.id}:$payload'),
    );
    expect(shown, isEmpty);
    expect(parseIntSet(prefs.getString('notifSeenIds')).contains(5), isFalse);
  });

  test('Session 通知偏好：读取、持久化、回调与间隔校验', () async {
    SharedPreferences.setMockInitialValues({
      'notifEnabled': true,
      'notifInterval': 60,
      'notifQuietEnabled': true,
      'notifQuietStart': 23 * 60,
      'notifQuietEnd': 6 * 60 + 30,
    });
    final s = Session();
    await s.init();
    expect(s.notifEnabled, isTrue);
    expect(s.notifInterval, 60);
    expect(s.notifQuietEnabled, isTrue);
    expect(s.notifQuietStart, 23 * 60);
    expect(s.notifQuietEnd, 6 * 60 + 30);

    var calls = 0;
    s.onNotificationPrefsChanged = () => calls++;
    await s.setNotifEnabled(false);
    expect(calls, 1);
    await s.setNotifInterval(99);
    expect(s.notifInterval, 30);
    expect(calls, 2);
    await s.setNotifInterval(15);
    expect(s.notifInterval, 15);
    await s.setNotifQuiet(22 * 60, 7 * 60);
    expect(s.notifQuietStart, 22 * 60);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('notifEnabled'), isFalse);
    expect(prefs.getInt('notifInterval'), 15);
    expect(prefs.getInt('notifQuietStart'), 22 * 60);
    expect(prefs.getInt('notifQuietEnd'), 7 * 60);
  });

  testWidgets('「我的」页通知设置：开关、间隔与免打扰展示', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..loggedIn = true
      ..user = const GiteaUser(
        login: 'alice',
        fullName: 'alice',
        email: '',
        avatarUrl: '',
        isAdmin: false,
      );
    var calls = 0;
    s.onNotificationPrefsChanged = () => calls++;
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        theme: buildGiteaxTheme(Brightness.light),
        home: const Scaffold(body: MeTab()),
      ),
    ));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('后台通知'),
      300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('通知'), findsWidgets);
    expect(find.text('后台通知'), findsOneWidget);
    expect(find.text('检查间隔'), findsNothing);

    // 第三个 Switch 是后台通知开关（前两个是信任自签证书 / 允许 HTTP 明文）
    await tester.tap(find.byType(Switch).at(2));
    await tester.pumpAndSettle();
    expect(s.notifEnabled, isTrue);
    expect(calls, greaterThanOrEqualTo(1));
    await tester.scrollUntilVisible(
      find.text('60 分钟'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('检查间隔'), findsOneWidget);
    expect(find.text('30 分钟'), findsOneWidget);

    await tester.tap(find.text('60 分钟'));
    await tester.pumpAndSettle();
    expect(s.notifInterval, 60);

    await s.setNotifQuietEnabled(true);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('结束 07:00'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('开始 22:00'), findsOneWidget);
    expect(find.text('结束 07:00'), findsOneWidget);
  });
}
