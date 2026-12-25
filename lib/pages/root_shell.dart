import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/repo_icon.dart';
import 'home_tab.dart';
import 'me_tab.dart';
import 'notifs_tab.dart';
import 'repos_tab.dart';

class RootShell extends ConsumerStatefulWidget {
  const RootShell({super.key});

  @override
  ConsumerState<RootShell> createState() => _RootShellState();
}

class _RootShellState extends ConsumerState<RootShell>
    with WidgetsBindingObserver {
  int _index = 0;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(const Duration(seconds: 60), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    final s = ref.read(sessionProvider);
    if (!s.loggedIn) return;
    s.refreshNotifications();
    s.refreshTodos();
  }

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final s = ref.read(sessionProvider);
    final c = context.gc;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final unread = s.unreadCount;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _index,
              children: [
                HomeTab(onOpenTab: _go),
                const ReposTab(),
                const NotifsTab(),
                const MeTab(),
              ],
            ),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: c.bg,
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 58,
                child: Row(
                  children: [
                    _tab(0,
                        (color, on) => Icon(on ? Icons.home : Icons.home_outlined,
                            size: 23, color: color),
                        t('nav.home'), 0),
                    _tab(1, (color, on) => RepoIcon(size: 23, color: color),
                        t('nav.repos'), 0),
                    _tab(2,
                        (color, on) => Icon(
                            on ? Icons.notifications : Icons.notifications_none,
                            size: 23,
                            color: color),
                        t('nav.notifs'), unread),
                    _tab(3,
                        (color, on) => Icon(
                            on ? Icons.person : Icons.person_outline,
                            size: 23,
                            color: color),
                        t('nav.me'), 0),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tab(
    int i,
    Widget Function(Color color, bool active) icon,
    String label,
    int badge,
  ) {
    final c = context.gc;
    final on = _index == i;
    final color = on ? c.accent : c.muted;
    return Expanded(
      child: InkWell(
        onTap: () => _go(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                icon(color, on),
                if (badge > 0)
                  Positioned(
                    right: -5,
                    top: -3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: c.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.bg, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
