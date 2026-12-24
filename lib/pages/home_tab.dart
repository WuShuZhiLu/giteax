import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';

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
    });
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
        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              s.refreshRepos(silent: true),
              s.refreshNotifications(),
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
                          text: 'gitea',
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
                    tooltip: '搜索仓库',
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
                          '$unread 条未读通知',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 18, color: c.faint),
                    ],
                  ),
                ),
              ],
              SectionHeader(
                '最近访问',
                trailing: recents.isEmpty
                    ? null
                    : Text(
                        '${recents.length} 个',
                        style: TextStyle(fontSize: 11, color: c.faint),
                      ),
              ),
              if (recents.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '打开过的仓库会出现在这里',
                    style: TextStyle(fontSize: 12, color: c.faint),
                  ),
                )
              else
                SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: recents.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => _RecentCard(repo: recents[i]),
                  ),
                ),
              const SectionHeader('我的仓库 · 最近更新'),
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
                        child: const Text('重试'),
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
                    child: const Text('查看全部仓库'),
                  ),
                ),
              const ReadOnlyNote('v1 只读浏览 · 不发帖、不评论、不合并'),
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
                Icon(Icons.menu_book_outlined, size: 15, color: c.muted),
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
