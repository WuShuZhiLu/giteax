import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/accounts.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/me_tab.dart';
import 'package:giteax/widgets/app_icon.dart';
import 'package:package_info_plus/package_info_plus.dart';

Session _session() => Session()
  ..server = 'https://gitea.example.com'
  ..serverVersion = '1.22.0'
  ..token = 'tok-a'
  ..loggedIn = true
  ..accounts = const [
    SavedAccount(
      server: 'https://gitea.example.com',
      token: 'tok-a',
      login: 'alice',
      name: 'Alice',
    ),
  ]
  ..activeAccountId = 'https://gitea.example.com#alice'
  ..user = const GiteaUser(
    login: 'alice',
    fullName: 'Alice',
    email: 'alice@example.com',
    avatarUrl: '',
    isAdmin: true,
  );

Future<void> _pumpMe(WidgetTester tester, Session s) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        home: const Scaffold(body: MeTab()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _pubspecVersion() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final match = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true).firstMatch(pubspec);
  if (match == null) {
    throw StateError('pubspec.yaml is missing a version');
  }
  return match.group(1)!;
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
    final version = _pubspecVersion();
    final plus = version.indexOf('+');
    PackageInfo.setMockInitialValues(
      appName: 'Giteax',
      packageName: 'com.giteax.giteax',
      version: plus < 0 ? version : version.substring(0, plus),
      buildNumber: plus < 0 ? '' : version.substring(plus + 1),
      buildSignature: '',
    );
  });

  testWidgets('「我的」页按原型分区展示用户 / 服务器 / 应用设置 / 关于', (tester) async {
    final s = _session();
    await _pumpMe(tester, s);
    final scrollable = find.byType(Scrollable).first;

    expect(find.text('用户信息'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('管理员'), findsOneWidget);
    expect(find.text('@alice · alice@example.com'), findsOneWidget);
    expect(find.text('切换账号'), findsOneWidget);
    expect(find.text('已保存 1 个账号 · 切换或添加账号'), findsOneWidget);
    expect(find.text('退出登录'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('连接状态'), 200, scrollable: scrollable);
    expect(find.text('服务器信息'), findsOneWidget);
    expect(find.text('https://gitea.example.com'), findsOneWidget);
    expect(find.text('1.22.0'), findsOneWidget);
    expect(find.text('已连接 · Token 有效'), findsOneWidget);
    expect(find.text('读写 · repository / issue / notification'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('应用设置'), 200, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(find.text('应用设置'), findsOneWidget);
    expect(find.text('外观与语言'), findsOneWidget);
    expect(find.text('主题'), findsOneWidget);
    expect(find.text('语言'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('搜索历史'), 200, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(find.text('通知'), findsWidgets);
    expect(find.text('数据'), findsOneWidget);
    expect(find.text('搜索历史'), findsOneWidget);
    expect(find.text('本机保存，最多 12 条'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('本地草稿'), 200, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(find.text('本地草稿'), findsOneWidget);
    expect(find.text('按账号与目标隔离保存'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Giteax'), 200, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(find.text('关于'), findsOneWidget);
    expect(find.text('Giteax'), findsOneWidget);
    expect(find.text('应用信息、检查更新与仓库链接'), findsOneWidget);

    // 连接类开关已从「我的」页移除，不再出现旧分组
    expect(find.text('信任自签证书'), findsNothing);
    expect(find.text('允许 HTTP 明文'), findsNothing);
    expect(find.text('外观'), findsNothing);
    expect(find.text('连接'), findsNothing);
  });

  testWidgets('「我的」页可清除搜索历史', (tester) async {
    final s = _session()..searchHistory = ['noteflow', 'api'];
    await _pumpMe(tester, s);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('搜索历史'), 200, scrollable: scrollable);
    await tester.pumpAndSettle();

    // 第一个「清除」属于最近访问（为空时禁用），第二个属于搜索历史
    final clears = find.widgetWithText(TextButton, '清除');
    expect(clears, findsNWidgets(2));
    await tester.tap(clears.at(1));
    await tester.pumpAndSettle();
    expect(s.searchHistory, isEmpty);
  });

  testWidgets('关于弹窗展示图标、版本号、更新与仓库链接', (tester) async {
    final s = _session();
    await _pumpMe(tester, s);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Giteax'), 200, scrollable: scrollable);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Giteax'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(AppIcon), findsOneWidget);
    expect(find.text('面向自托管 Gitea 的移动客户端'), findsOneWidget);
    expect(find.text('当前版本'), findsOneWidget);
    expect(find.text(_pubspecVersion()), findsOneWidget);
    expect(find.text('开发版'), findsOneWidget);
    expect(find.text('不绑定发布版本'), findsNothing);
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('Git 仓库'), findsOneWidget);
    expect(find.text('问题反馈'), findsOneWidget);
    expect(find.text('Star 支持'), findsOneWidget);
    expect(find.text('github.com/WuShuZhiLu/giteax'), findsOneWidget);
    expect(find.text('github.com/WuShuZhiLu/giteax/issues'), findsOneWidget);

    // 检查更新：关闭弹窗并提示已是最新版本
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('当前已是最新版本'), findsOneWidget);
  });
}
