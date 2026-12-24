import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/accounts.dart';
import '../core/api.dart';
import '../core/providers.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class MeTab extends ConsumerStatefulWidget {
  const MeTab({super.key});

  @override
  ConsumerState<MeTab> createState() => _MeTabState();
}

class _MeTabState extends ConsumerState<MeTab> {
  /// 正在切换的目标账号 id；非空时禁用其他账号切换。
  String? _switchingId;

  @override
  Widget build(BuildContext context) {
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
            const SectionHeader('账号'),
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ...withDividers(
                    s.accounts
                        .map((a) => _accountRow(context, s, a))
                        .toList(),
                    c.border,
                  ),
                  if (s.accounts.isNotEmpty) Divider(height: 1, color: c.border),
                  InkWell(
                    onTap: () => context.push('/login?add=1'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_outline, size: 18, color: c.accent),
                          const SizedBox(width: 12),
                          Text(
                            '添加账号',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.accent,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${s.accounts.length} 个已保存',
                            style: TextStyle(fontSize: 11.5, color: c.faint),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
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
                    onTap: () => showToast(context, '可在上方账号列表切换或添加账号'),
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

  Future<void> _switch(BuildContext context, Session s, SavedAccount a) async {
    if (a.id == s.activeAccountId || _switchingId != null) return;
    setState(() => _switchingId = a.id);
    try {
      await s.switchAccount(a.id);
      if (!mounted) return;
      if (context.mounted) context.go('/');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _switchingId = null);
      if (e.status == 401 || e.status == 403) {
        await _promptRemoveInvalid(context, s, a);
      } else if (context.mounted) {
        showToast(context, e.message);
      }
    } catch (e) {
      if (mounted) setState(() => _switchingId = null);
      if (context.mounted) showToast(context, '切换失败：$e');
    } finally {
      if (mounted && _switchingId != null) {
        setState(() => _switchingId = null);
      }
    }
  }

  /// 切换时目标 Token 失效：询问是否直接移除该账号。
  Future<void> _promptRemoveInvalid(
    BuildContext context,
    Session s,
    SavedAccount a,
  ) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Token 已失效'),
        content: Text(
          '${a.login}（${a.server}）的访问令牌已失效或权限不足，是否从已保存账号中移除？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除账号'),
          ),
        ],
      ),
    );
    if (remove == true) {
      await s.removeAccount(a.id);
      if (context.mounted) showToast(context, '已移除 ${a.login}');
    }
  }

  Future<void> _remove(BuildContext context, Session s, SavedAccount a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除账号'),
        content: Text('将从本机移除 ${a.login}（${a.server}）的登录信息。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.removeAccount(a.id);
      if (context.mounted) showToast(context, '已移除 ${a.login}');
    }
  }

  Widget _accountRow(BuildContext context, Session s, SavedAccount a) {
    final c = context.gc;
    final current = a.id == s.activeAccountId;
    final switching = _switchingId == a.id;
    final busy = _switchingId != null;
    return InkWell(
      onTap: current || busy ? null : () => _switch(context, s, a),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        child: Opacity(
          opacity: busy && !switching ? 0.55 : 1,
          child: Row(
            children: [
              NetAvatar(login: a.login, url: a.avatarUrl, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.name.isNotEmpty ? a.name : a.login,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      switching ? '正在验证并切换…' : '${a.login} · ${a.server}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (switching)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
                  ),
                )
              else if (current)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    '当前',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.green,
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: '移除账号',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close, size: 16, color: c.faint),
                  onPressed: busy ? null : () => _remove(context, s, a),
                ),
            ],
          ),
        ),
      ),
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
        content: const Text('将清除当前账号在本机保存的 Token、最近访问记录与本地已读标记，并从已保存账号中移除当前账号；其他已保存账号保留。'),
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
