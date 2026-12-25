import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/background.dart';
import 'core/l10n.dart';
import 'core/providers.dart';
import 'core/session.dart';
import 'core/theme.dart';
import 'pages/commit_page.dart';
import 'pages/actions_page.dart';
import 'pages/file_page.dart';
import 'pages/file_search_page.dart';
import 'pages/issue_page.dart';
import 'pages/login_page.dart';
import 'pages/new_issue_page.dart';
import 'pages/org_page.dart';
import 'pages/pr_page.dart';
import 'pages/releases_page.dart';
import 'pages/repo_page.dart';
import 'pages/root_shell.dart';
import 'pages/tree_page.dart';
import 'pages/wiki_pages.dart';

GoRouter buildRouter(Session s) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: s,
    redirect: (context, state) {
      final atLogin = state.matchedLocation == '/login';
      final adding = state.uri.queryParameters['add'] == '1';
      if (!s.loggedIn) return atLogin ? null : '/login';
      if (atLogin && !adding) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (c, st) => const LoginPage()),
      GoRoute(path: '/', builder: (c, st) => const RootShell()),
      GoRoute(
        path: '/org/:org',
        builder: (c, st) => OrgPage(org: st.pathParameters['org'] ?? ''),
      ),
      GoRoute(
        path: '/repo/:owner/:name',
        builder: (c, st) => RepoPage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
          initialTab: st.uri.queryParameters['tab'] ?? 'code',
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/tree',
        builder: (c, st) => TreePage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
          path: st.uri.queryParameters['path'] ?? '',
          ref: st.uri.queryParameters['ref'],
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/blob',
        builder: (c, st) => FilePage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
          path: st.uri.queryParameters['path'] ?? '',
          ref: st.uri.queryParameters['ref'],
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/files',
        builder: (c, st) => FileSearchPage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
          ref: st.uri.queryParameters['ref'],
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/actions',
        builder: (c, st) => ActionsPage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/releases',
        builder: (c, st) => ReleasesPage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/wiki',
        builder: (c, st) => WikiPagesPage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/commit',
        builder: (c, st) => CommitPage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
          sha: st.uri.queryParameters['sha'] ?? '',
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/issues/new',
        builder: (c, st) => NewIssuePage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/issue/:num',
        builder: (c, st) => IssuePage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
          number: int.tryParse(st.pathParameters['num'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/repo/:owner/:name/pr/:num',
        builder: (c, st) => PrPage(
          owner: st.pathParameters['owner']!,
          name: st.pathParameters['name']!,
          number: int.tryParse(st.pathParameters['num'] ?? '') ?? 0,
          initialTab: st.uri.queryParameters['tab'] ?? 'conv',
        ),
      ),
    ],
  );
}

class GiteaxApp extends ConsumerStatefulWidget {
  const GiteaxApp({super.key});

  @override
  ConsumerState<GiteaxApp> createState() => _GiteaxAppState();
}

class _GiteaxAppState extends ConsumerState<GiteaxApp> {
  late final Session _s;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _s = ref.read(sessionProvider);
    _s.addListener(_onSession);
    _s.onNotificationPrefsChanged =
        () => unawaited(NotificationScheduler.sync(_s));
    // 首帧就创建路由：有登录记录直接进主页，未登录直接进登录页；
    // 不再等待 init / 网络校验，避免卡在启动页。
    _router = buildRouter(_s);
    SystemNotifications.init();
    SystemNotifications.pendingPayload.addListener(_onNotificationPayload);
    unawaited(_s.init().then((_) {
      if (!mounted) return;
      unawaited(NotificationScheduler.sync(_s));
      _consumePendingNotification();
    }));
  }

  void _onSession() {
    if (mounted) setState(() {});
    _consumePendingNotification();
  }

  void _onNotificationPayload() => _consumePendingNotification();

  /// 点击系统通知后打开对应页面；未登录时保留到登录完成后再跳转。
  void _consumePendingNotification() {
    final payload = SystemNotifications.pendingPayload.value;
    if (payload == null || payload.isEmpty || !_s.loggedIn) return;
    SystemNotifications.pendingPayload.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _router.push(payload);
    });
  }

  @override
  void dispose() {
    _s.removeListener(_onSession);
    SystemNotifications.pendingPayload.removeListener(_onNotificationPayload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = _s.themeMode == 'dark'
        ? ThemeMode.dark
        : (_s.themeMode == 'light' ? ThemeMode.light : ThemeMode.system);
    final lang = _s.effectiveLang;
    L10n.lang = lang;
    // 启动页只在读取本地偏好 / 已保存 Token 期间短暂显示；读取都有超时，
    // 不会等待网络自动登录，也不会无限卡住。
    if (!_s.ready) {
      return MaterialApp(
        key: ValueKey('splash-$lang'),
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.light),
        darkTheme: buildGiteaxTheme(Brightness.dark),
        themeMode: mode,
        home: const _Splash(),
      );
    }
    return MaterialApp.router(
      key: ValueKey('app-$lang'),
      title: 'GiteaX',
      debugShowCheckedModeBanner: false,
      theme: buildGiteaxTheme(Brightness.light),
      darkTheme: buildGiteaxTheme(Brightness.dark),
      themeMode: mode,
      routerConfig: _router,
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Gitea',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: c.text,
                    height: 1,
                  ),
                ),
                Text(
                  'X',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: c.accent,
                    height: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: c.accent),
            ),
          ],
        ),
      ),
    );
  }
}
