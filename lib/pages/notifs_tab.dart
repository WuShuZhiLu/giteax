import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';

class NotifsTab extends ConsumerStatefulWidget {
  const NotifsTab({super.key});

  @override
  ConsumerState<NotifsTab> createState() => _NotifsTabState();
}

class _NotifsTabState extends ConsumerState<NotifsTab> {
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(sessionProvider);
      if (s.notifications == null && !s.notifsLoading) s.refreshNotifications();
    });
  }

  Future<void> _open(AppNotification n) {
    final s = ref.read(sessionProvider);
    return openNotification(
      context,
      n,
      markRead: s.markRead,
      after: () => s.refreshNotifications(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionProvider);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.gc;
        final list = s.notifications;
        final all = list ?? const <AppNotification>[];
        final unreadTotal = all.where((n) => n.unread).length;
        final shown =
            _filter == 'unread' ? all.where((n) => n.unread).toList() : all;
        Widget body;
        if (list == null) {
          if (s.notifsError != null) {
            body = ErrorView(
              message: s.notifsError!,
              onRetry: () => s.refreshNotifications(),
            );
          } else {
            body = const LoadingView();
          }
        } else if (all.isEmpty) {
          body = RefreshIndicator(
            onRefresh: s.refreshNotifications,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                EmptyView(
                  icon: Icons.notifications_none,
                  text: t('tabs.notifs.empty'),
                ),
              ],
            ),
          );
        } else {
          body = RefreshIndicator(
            onRefresh: s.refreshNotifications,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (s.notifsError != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                    child: Text(
                      t('tabs.refreshFailed', {'error': s.notifsError}),
                      style: TextStyle(fontSize: 12, color: c.red),
                    ),
                  ),
                if (shown.isEmpty)
                  EmptyView(
                    icon: Icons.check_circle_outline,
                    text: t('tabs.notifs.emptyUnread'),
                  )
                else
                  ..._grouped(context, s, shown),
              ],
            ),
          );
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
              child: Row(
                children: [
                  Text(
                    t('nav.notifs'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: s.unreadCount == 0
                        ? null
                        : () async {
                            await s.markAllRead();
                            if (mounted && context.mounted) {
                              showToast(context, t('tabs.notifs.markedAllRead'));
                            }
                          },
                    icon: const Icon(Icons.done_all, size: 16),
                    label: Text(t('tabs.notifs.markAllRead')),
                  ),
                ],
              ),
            ),
            if (all.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                child: Row(
                  children: [
                    _chip(context, 'all', t('tabs.notifs.filterAll'), all.length),
                    const SizedBox(width: 7),
                    _chip(context, 'unread', t('tabs.notifs.filterUnread'), unreadTotal),
                  ],
                ),
              ),
            Expanded(child: body),
          ],
        );
      },
    );
  }

  Widget _chip(BuildContext context, String key, String label, int count) {
    final c = context.gc;
    final on = _filter == key;
    return GestureDetector(
      onTap: () => setState(() => _filter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: on ? c.accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? c.accent.withValues(alpha: 0.5) : c.border),
        ),
        child: Text(
          '$label $count',
          style: TextStyle(
            fontSize: 12,
            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
            color: on ? c.accent : c.muted,
          ),
        ),
      ),
    );
  }

  List<Widget> _grouped(
    BuildContext context,
    Session s,
    List<AppNotification> list,
  ) {
    final c = context.gc;
    final map = <String, List<AppNotification>>{};
    for (final n in list) {
      final key = n.repoFullName.isEmpty
          ? t('tabs.notifs.otherGroup')
          : n.repoFullName;
      map.putIfAbsent(key, () => []).add(n);
    }
    final out = <Widget>[];
    map.forEach((repo, items) {
      final unread = items.where((n) => n.unread).length;
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: Row(
          children: [
            Icon(Icons.book_outlined, size: 13, color: c.muted),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                repo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.muted,
                ),
              ),
            ),
            if (unread > 0)
              Text(
                t('tabs.notifs.groupUnread', {'count': unread}),
                style: TextStyle(fontSize: 11, color: c.accent),
              ),
          ],
        ),
      ));
      for (final n in items) {
        Widget row = _NotifRow(n: n, onTap: () => _open(n));
        if (n.unread) {
          row = Dismissible(
            key: ValueKey('notif-${n.id}'),
            direction: DismissDirection.endToStart,
            confirmDismiss: (_) async {
              await s.markRead(n);
              // 列表由 Session 驱动：标已读后清掉未读样式，不真正移除条目
              return false;
            },
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 18),
              color: c.accent.withValues(alpha: 0.18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.done_all, size: 18, color: c.accent),
                  const SizedBox(width: 6),
                  Text(
                    t('tabs.notifs.markRead'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                ],
              ),
            ),
            child: row,
          );
        }
        out.add(row);
      }
    });
    return out;
  }
}

class _NotifRow extends StatelessWidget {
  const _NotifRow({required this.n, required this.onTap});

  final AppNotification n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final unread = n.unread;
    late Color col;
    late IconData icon;
    switch (n.kind) {
      case 'pull':
        col = c.purple;
        icon = Icons.call_merge;
        break;
      case 'issue':
        col = n.subjectState == 'open' ? c.green : c.purple;
        icon = n.subjectState == 'open' ? Icons.adjust : Icons.check_circle_outline;
        break;
      case 'commit':
        col = c.accent;
        icon = Icons.commit;
        break;
      default:
        col = c.yellow;
        icon = Icons.notifications_none;
    }
    final title = n.subjectTitle.isNotEmpty
        ? n.subjectTitle
        : (n.repoName.isNotEmpty
            ? n.repoName
            : t('tabs.notifs.fallbackTitle'));
    return Material(
      color: unread ? c.accent.withValues(alpha: 0.05) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.border)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: c.panel,
                  shape: BoxShape.circle,
                  border: Border.all(color: col),
                ),
                child: Icon(icon, size: 15, color: col),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: unread ? FontWeight.w600 : FontWeight.w500,
                        height: 1.4,
                        color: unread ? c.text : c.muted,
                      ),
                    ),
                    if (n.repoFullName.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          n.repoFullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        timeAgo(n.updatedAt),
                        style: TextStyle(fontSize: 11, color: c.faint),
                      ),
                    ),
                  ],
                ),
              ),
              if (unread)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 6),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
