import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';

class NotifsTab extends ConsumerStatefulWidget {
  const NotifsTab({super.key});

  @override
  ConsumerState<NotifsTab> createState() => _NotifsTabState();
}

class _NotifsTabState extends ConsumerState<NotifsTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(sessionProvider);
      if (s.notifications == null && !s.notifsLoading) s.refreshNotifications();
    });
  }

  Future<void> _open(AppNotification n) async {
    final s = ref.read(sessionProvider);
    await s.markRead(n);
    if (!mounted) return;
    if (n.kind == 'pull' && n.number != null) {
      await context.push(prRoute(n.repoOwner, n.repoName, n.number!));
    } else if (n.kind == 'issue' && n.number != null) {
      await context.push(issueRoute(n.repoOwner, n.repoName, n.number!));
    } else if (n.kind == 'commit' && n.commitSha != null) {
      await context.push(commitRoute(n.repoOwner, n.repoName, n.commitSha!));
    } else if (n.repoOwner.isNotEmpty && n.repoName.isNotEmpty) {
      await context.push(repoRoute(n.repoOwner, n.repoName));
    }
    if (mounted) s.refreshNotifications();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionProvider);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.gc;
        final list = s.notifications;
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
        } else if (list.isEmpty) {
          body = RefreshIndicator(
            onRefresh: s.refreshNotifications,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyView(icon: Icons.notifications_none, text: '没有通知'),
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
                      '刷新失败：${s.notifsError}',
                      style: TextStyle(fontSize: 12, color: c.red),
                    ),
                  ),
                ...list.map((n) => _NotifRow(n: n, onTap: () => _open(n))),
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
                  const Text(
                    '通知',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  if (s.unreadCount > 0)
                    TextButton(
                      onPressed: () async {
                        await s.markAllRead();
                        if (mounted && context.mounted) showToast(context, '已全部标为已读');
                      },
                      child: const Text('全部已读'),
                    ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        );
      },
    );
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
        : (n.repoName.isNotEmpty ? n.repoName : '通知');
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
