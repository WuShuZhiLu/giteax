import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/notifs_tab.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

AppNotification _n({
  required int id,
  required String repo,
  required String title,
  bool unread = true,
}) {
  return AppNotification.fromJson({
    'id': id,
    'unread': unread,
    'updated_at': '2026-12-24T0$id:00:00Z',
    'subject': {'title': title, 'type': 'Issue', 'state': 'open', 'url': ''},
    'repository': {
      'full_name': repo,
      'name': repo.split('/').last,
      'owner': {'login': repo.split('/').first},
    },
  });
}

Session _session(List<AppNotification> list) {
  final s = Session()
    ..debugSetDio(fakeDio(FakeGiteaAdapter((o) => const FakeResponse({}))))
    ..notifications = list
    ..notifsLoading = false;
  return s;
}

Future<void> _pump(WidgetTester tester, Session s) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        home: const Scaffold(body: NotifsTab()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('通知按仓库分组并显示各组未读数', (tester) async {
    final s = _session([
      _n(id: 1, repo: 'o/r1', title: '仓库一的未读'),
      _n(id: 2, repo: 'o/r2', title: '仓库二的未读'),
      _n(id: 3, repo: 'o/r1', title: '仓库一的已读', unread: false),
    ]);
    await _pump(tester, s);

    expect(find.text('仓库一的未读'), findsOneWidget);
    expect(find.text('仓库二的未读'), findsOneWidget);
    expect(find.text('仓库一的已读'), findsOneWidget);
    expect(find.text('1 条未读'), findsNWidgets(2));
    expect(find.text('全部 3'), findsOneWidget);
    expect(find.text('未读 2'), findsOneWidget);
  });

  testWidgets('未读 / 全部筛选切换', (tester) async {
    final s = _session([
      _n(id: 1, repo: 'o/r1', title: '未读条目'),
      _n(id: 2, repo: 'o/r1', title: '已读条目', unread: false),
    ]);
    await _pump(tester, s);

    await tester.tap(find.text('未读 1'));
    await tester.pumpAndSettle();
    expect(find.text('未读条目'), findsOneWidget);
    expect(find.text('已读条目'), findsNothing);

    await tester.tap(find.text('全部 2'));
    await tester.pumpAndSettle();
    expect(find.text('已读条目'), findsOneWidget);
  });

  testWidgets('未读全部清完后未读筛选显示空态', (tester) async {
    final s = _session([
      _n(id: 1, repo: 'o/r1', title: '只剩已读', unread: false),
    ]);
    await _pump(tester, s);

    await tester.tap(find.text('未读 0'));
    await tester.pumpAndSettle();
    expect(find.text('没有未读通知'), findsOneWidget);
  });

  testWidgets('左滑未读通知标为已读', (tester) async {
    final s = _session([
      _n(id: 1, repo: 'o/r1', title: '待处理'),
      _n(id: 2, repo: 'o/r1', title: '另一条'),
    ]);
    await _pump(tester, s);
    expect(s.unreadCount, 2);

    await tester.drag(find.byKey(const ValueKey('notif-1')), const Offset(-400, 0));
    await tester.pumpAndSettle();

    expect(s.notifications!.firstWhere((n) => n.id == 1).unread, isFalse);
    expect(s.unreadCount, 1);
    expect(find.text('待处理'), findsOneWidget, reason: '已读后条目保留在列表中');
    expect(find.text('未读 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('notif-1')), findsNothing,
        reason: '已读后不再可左滑');
    // 让标已读请求的 Dio 微任务/定时器跑完
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
  });

  testWidgets('通知页可一键全部已读', (tester) async {
    final s = _session([
      _n(id: 1, repo: 'o/r1', title: '未读一'),
      _n(id: 2, repo: 'o/r1', title: '未读二'),
    ]);
    await _pump(tester, s);
    expect(find.text('全部已读'), findsOneWidget);
    expect(s.unreadCount, 2);

    await tester.tap(find.text('全部已读'));
    await tester.pumpAndSettle();

    expect(s.unreadCount, 0);
    expect(s.notifications!.every((n) => !n.unread), isTrue);
    expect(find.text('全部已读'), findsOneWidget, reason: '已全部已读后按钮保留但禁用');
    expect(find.text('未读 0'), findsOneWidget);
    final btn = tester.widget<TextButton>(find.widgetWithText(TextButton, '全部已读'));
    expect(btn.onPressed, isNull);
  });
}
