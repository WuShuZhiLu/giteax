import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class MeTab extends ConsumerWidget {
  const MeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.gc;
        final user = s.user;
        final name = (user?.fullName.isNotEmpty ?? false)
            ? user!.fullName
            : (user?.login ?? '未登录');
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '我的',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            Row(
              children: [
                NetAvatar(
                  login: user?.login ?? '',
                  url: user?.avatarUrl,
                  size: 54,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.server,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        s.loggedIn
                            ? '${user?.login ?? ''} · 已连接'
                                '${s.serverVersion.isEmpty ? '' : ' · Gitea ${s.serverVersion}'}'
                                ' · token 有效'
                            : '未连接',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: s.loggedIn ? c.green : c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SectionHeader('外观'),
            _Seg(
              opts: const [
                ['system', '跟随系统'],
                ['dark', '暗色'],
                ['light', '亮色'],
              ],
              current: s.themeMode,
              onSelect: s.setThemeMode,
            ),
            const SectionHeader('连接'),
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.dns_outlined,
                    title: '服务器',
                    subtitle: '${s.server} · 自定义端口',
                    onTap: () => showToast(context, '如需更换服务器，请先退出登录'),
                  ),
                  Divider(height: 1, color: c.border),
                  _switchRow(
                    context,
                    icon: Icons.lock_outline,
                    title: '信任自签证书',
                    subtitle: '仅对此实例生效',
                    value: s.trustSelf,
                    onChanged: s.setTrustSelf,
                  ),
                  Divider(height: 1, color: c.border),
                  _switchRow(
                    context,
                    icon: Icons.link_outlined,
                    title: '允许 HTTP 明文',
                    subtitle: '用于非标端口的内网实例',
                    value: s.allowHttp,
                    onChanged: s.setAllowHttp,
                  ),
                ],
              ),
            ),
            const SectionHeader('数据'),
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.history,
                    title: '最近访问',
                    subtitle: '${s.recentRepos.length} 个仓库',
                    trailing: TextButton(
                      onPressed: s.recentRepos.isEmpty
                          ? null
                          : () async {
                              await s.clearRecents();
                              if (context.mounted) showToast(context, '已清除最近访问');
                            },
                      child: const Text('清除'),
                    ),
                  ),
                  Divider(height: 1, color: c.border),
                  _row(
                    context,
                    icon: Icons.visibility_outlined,
                    title: '只读模式',
                    subtitle: 'v1 不写入仓库、Issue 或 PR',
                    trailing: Text(
                      '开启',
                      style: TextStyle(fontSize: 12, color: c.green),
                    ),
                  ),
                ],
              ),
            ),
            const SectionHeader('关于'),
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.info_outline,
                    title: 'giteax',
                    subtitle: '0.1.0 · 只读浏览客户端',
                    onTap: () => showToast(context, 'giteax 0.1.0 · Gitea 只读客户端'),
                  ),
                  Divider(height: 1, color: c.border),
                  InkWell(
                    onTap: () => _confirmLogout(context, s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
                      child: Row(
                        children: [
                          Icon(Icons.logout, size: 18, color: c.red),
                          const SizedBox(width: 12),
                          Text(
                            '退出登录',
                            style: TextStyle(
                              fontSize: 13,
                              color: c.red,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _row(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final c = context.gc;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13)),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              trailing
            else if (onTap != null)
              Icon(Icons.chevron_right, size: 17, color: c.faint),
          ],
        ),
      ),
    );
  }

  Widget _switchRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    final c = context.gc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 4, 8, 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: c.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13)),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: (v) {
              onChanged(v);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, Session s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('将清除本机保存的 Token、最近访问记录与本地已读标记。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (ok == true) await s.logout();
  }
}

class _Seg extends StatelessWidget {
  const _Seg({
    required this.opts,
    required this.current,
    required this.onSelect,
  });

  final List<List<String>> opts;
  final String current;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.inset,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: opts.map((o) {
          final on = current == o[0];
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(o[0]),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? c.panel : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: on ? Border.all(color: c.border) : null,
                ),
                child: Text(
                  o[1],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                    color: on ? c.text : c.muted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
