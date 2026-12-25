import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';
import '../widgets/repo_icon.dart';

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key, required this.onOpenTab});

  final void Function(int) onOpenTab;

  @override
  ConsumerState<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<HomeTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(sessionProvider);
      if (s.repos == null && !s.reposLoading) s.refreshRepos(silent: true);
      if (s.notifications == null && !s.notifsLoading) s.refreshNotifications();
      if (s.todos == null && !s.todosLoading) s.refreshTodos();
      _loadHomeExtras();
    });
  }

  /// 等仓库列表加载完成后，再汇总「待我评审」与「CI 失败」。
  Future<void> _loadHomeExtras() async {
    final s = ref.read(sessionProvider);
    if (s.repos == null && !s.reposLoading) {
      await s.refreshRepos(silent: true);
    }
    var tries = 0;
    while (s.reposLoading && tries++ < 40) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!mounted || !s.loggedIn) return;
    if (s.reviewRequests == null && !s.reviewRequestsLoading) {
      unawaited(s.refreshReviewRequests());
    }
    if (s.ciFailures == null && !s.ciFailuresLoading) {
      unawaited(s.refreshCiFailures());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionProvider);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.gc;
        final recents = s.recentRepos;
        final unread = s.unreadCount;
        final repos = (s.repos ?? const <Repo>[]).take(5).toList();
        final pending = (s.notifications ?? const <AppNotification>[])
            .where((n) => n.unread)
            .take(5)
            .toList();
        final todos = (s.todos ?? const <Issue>[]).take(5).toList();
        final reviewReqs = (s.reviewRequests ?? const <Issue>[]).take(5).toList();
        final ciFails = (s.ciFailures ?? const <CiFailure>[]).take(5).toList();
        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              s.refreshRepos(silent: true),
              s.refreshNotifications(),
              s.refreshTodos(),
              s.refreshReviewRequests(),
              s.refreshCiFailures(),
            ]);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Row(
                children: [
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'Gitea',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                            letterSpacing: -0.5,
                          ),
                        ),
                        TextSpan(
                          text: 'x',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: c.accent,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: t('tabs.home.searchRepos'),
                    onPressed: () => widget.onOpenTab(1),
                    icon: Icon(Icons.search, size: 21, color: c.text),
                  ),
                  GestureDetector(
                    onTap: () => widget.onOpenTab(3),
                    child: NetAvatar(
                      login: s.user?.login ?? '',
                      url: s.user?.avatarUrl,
                      size: 28,
                    ),
                  ),
                ],
              ),
              if (unread > 0) ...[
                const SizedBox(height: 6),
                CardBox(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  onTap: () => widget.onOpenTab(2),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.notifications_none, size: 17, color: c.accent),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t('tabs.home.unreadNotifs', {'count': unread}),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 18, color: c.faint),
                    ],
                  ),
                ),
              ],
              // 协作活动区块：单人部署没有待评审 / 检查失败时自动隐藏。
              if (reviewReqs.isNotEmpty) ...[
                SectionHeader(
                  t('tabs.home.reviewRequests'),
                  trailing: Text(
                    t('tabs.home.todoCount', {
                      'count': s.reviewRequests?.length ?? reviewReqs.length,
                    }),
                    style: TextStyle(fontSize: 11, color: c.faint),
                  ),
                ),
                ...reviewReqs.map((i) => _TodoRow(issue: i)),
              ],
              if (ciFails.isNotEmpty) ...[
                SectionHeader(
                  t('tabs.home.ciFailures'),
                  trailing: Text(
                    t('tabs.home.todoCount', {
                      'count': s.ciFailures?.length ?? ciFails.length,
                    }),
                    style: TextStyle(fontSize: 11, color: c.faint),
                  ),
                ),
                ...ciFails.map((f) => _CiFailureRow(failure: f)),
              ],
              SectionHeader(
                t('tabs.home.pendingNotifs'),
                trailing: unread > 0
                    ? Text(
                        t('tabs.home.unreadCountShort', {'count': unread}),
                        style: TextStyle(fontSize: 11, color: c.faint),
                      )
                    : null,
              ),
              if (s.notifications == null && s.notifsLoading)
                const SkeletonView(rows: 2),
              if (s.notifsError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      Text(
                        t('tabs.home.notifsRefreshFailed', {
                          'error': s.notifsError,
                        }),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: c.red),
                      ),
                      if (s.notifications == null)
                        TextButton(
                          onPressed: s.refreshNotifications,
                          child: Text(t('common.retry')),
                        ),
                    ],
                  ),
                ),
              if (pending.isEmpty && s.notifications != null && !s.notifsLoading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    t('tabs.notifs.emptyUnread'),
                    style: TextStyle(fontSize: 12, color: c.faint),
                  ),
                ),
              ...pending.map((n) => _PendingNotifRow(
                    notification: n,
                    onTap: () => openNotification(
                      context,
                      n,
                      markRead: s.markRead,
                      after: s.refreshNotifications,
                    ),
                  )),
              if (unread > 5)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => widget.onOpenTab(2),
                    child: Text(t('tabs.home.viewAllNotifs')),
                  ),
                ),
              SectionHeader(
                t('tabs.home.todosAssigned'),
                trailing: s.todosError == null && (s.todos?.isNotEmpty ?? false)
                    ? Text(
                        t('tabs.home.todoCount', {'count': s.todos!.length}),
                        style: TextStyle(fontSize: 11, color: c.faint),
                      )
                    : null,
              ),
              if (s.todos == null && s.todosLoading)
                const SkeletonView(rows: 2),
              if (s.todosError != null && s.todos == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      Text(
                        s.todosError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                      TextButton(
                        onPressed: s.refreshTodos,
                        child: Text(t('common.retry')),
                      ),
                    ],
                  ),
                ),
              if (todos.isEmpty &&
                  s.todos != null &&
                  s.todosLoading == false &&
                  s.todosError == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    t('tabs.home.noTodos'),
                    style: TextStyle(fontSize: 12, color: c.faint),
                  ),
                ),
              ...todos.map((i) => _TodoRow(issue: i)),
              SectionHeader(
                t('tabs.home.recents'),
                trailing: recents.isEmpty
                    ? null
                    : Text(
                        t('tabs.home.recentCount', {'count': recents.length}),
                        style: TextStyle(fontSize: 11, color: c.faint),
                      ),
              ),
              if (recents.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    t('tabs.home.recentsEmpty'),
                    style: TextStyle(fontSize: 12, color: c.faint),
                  ),
                )
              else
                SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: recents.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => _RecentCard(repo: recents[i]),
                  ),
                ),
              SectionHeader(t('tabs.home.myReposRecent')),
              if (repos.isEmpty && s.reposLoading) const LoadingView(),
              if (repos.isEmpty && s.reposError != null && !s.reposLoading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Text(
                        s.reposError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
                      ),
                      TextButton(
                        onPressed: () => s.refreshRepos(silent: true),
                        child: Text(t('common.retry')),
                      ),
                    ],
                  ),
                ),
              ...repos.map((r) => RepoRow(repo: r)),
              if (repos.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => widget.onOpenTab(1),
                    child: Text(t('tabs.home.viewAllRepos')),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.repo});

  final Repo repo;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return SizedBox(
      width: 160,
      child: CardBox(
        padding: const EdgeInsets.all(12),
        onTap: () => context.push(repoRoute(repo.owner, repo.name)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                RepoIcon(size: 15, color: c.muted),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    repo.owner,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: c.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              repo.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                if (repo.language.isNotEmpty) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: langColor(repo.language),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      repo.language,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  timeAgo(repo.updatedAt),
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CiFailureRow extends StatelessWidget {
  const _CiFailureRow({required this.failure});

  final CiFailure failure;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return CardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => context.push(commitRoute(failure.owner, failure.repo, failure.sha)),
      child: Row(
        children: [
          Icon(Icons.cancel_outlined, size: 16, color: c.red),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  failure.title.isEmpty ? failure.shortSha : failure.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  t('tabs.home.ciMeta', {
                    'repo': failure.repoFullName,
                    'sha': failure.shortSha,
                    'time': timeAgo(failure.date),
                  }),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: c.faint),
        ],
      ),
    );
  }
}

class _PendingNotifRow extends StatelessWidget {
  const _PendingNotifRow({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final n = notification;
    return CardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.subjectTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  '${n.repoFullName} · ${timeAgo(n.updatedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: c.faint),
        ],
      ),
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({required this.issue});

  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final parts = issue.repoFullName.split('/');
    final canOpen = parts.length == 2 && parts[0].isNotEmpty && parts[1].isNotEmpty;
    return CardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: canOpen
          ? () => context.push(
                issue.isPull
                    ? prRoute(parts[0], parts[1], issue.number)
                    : issueRoute(parts[0], parts[1], issue.number),
              )
          : null,
      child: Row(
        children: [
          Icon(
            issue.isPull ? Icons.call_merge : Icons.adjust,
            size: 15,
            color: issue.isPull ? c.purple : c.green,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  t('tabs.home.todoMeta', {
                    'repo': issue.repoFullName.isEmpty
                        ? t('tabs.home.unknownRepo')
                        : issue.repoFullName,
                    'number': issue.number,
                    'time': timeAgo(issue.updatedAt),
                  }),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: c.faint),
        ],
      ),
    );
  }
}
