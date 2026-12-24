import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/accounts.dart';
import '../core/api.dart';
import '../core/background.dart';
import '../core/l10n.dart';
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
            : (user?.login ?? t('me.notLoggedIn'));
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                t('nav.me'),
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
                            ? '${user?.login ?? ''} · ${t('me.connected')}'
                                '${s.serverVersion.isEmpty ? '' : ' · Gitea ${s.serverVersion}'}'
                                ' · ${t('me.tokenValid')}'
                            : t('me.disconnected'),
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
            SectionHeader(t('me.sectionAccount')),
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
                            t('me.addAccount'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.accent,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            t('me.savedCount', {'count': s.accounts.length}),
                            style: TextStyle(fontSize: 11.5, color: c.faint),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SectionHeader(t('me.sectionAppearance')),
            _Seg(
              opts: [
                ['system', t('lang.system')],
                ['dark', t('me.dark')],
                ['light', t('me.light')],
              ],
              current: s.themeMode,
              onSelect: s.setThemeMode,
            ),
            SectionHeader(t('lang.section')),
            _Seg(
              opts: [
                ['system', t('lang.system')],
                ['zh', t('lang.zh')],
                ['en', t('lang.en')],
              ],
              current: s.localeMode,
              onSelect: s.setLocaleMode,
            ),
            SectionHeader(t('me.sectionConnection')),
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.dns_outlined,
                    title: t('me.server'),
                    subtitle: t('me.serverSubtitle', {'server': s.server}),
                    onTap: () => showToast(context, t('me.serverTapToast')),
                  ),
                  Divider(height: 1, color: c.border),
                  _switchRow(
                    context,
                    icon: Icons.lock_outline,
                    title: t('login.trustSelf'),
                    subtitle: t('login.trustSelfSub'),
                    value: s.trustSelf,
                    onChanged: s.setTrustSelf,
                  ),
                  Divider(height: 1, color: c.border),
                  _switchRow(
                    context,
                    icon: Icons.link_outlined,
                    title: t('me.allowHttp'),
                    subtitle: t('me.allowHttpSub'),
                    value: s.allowHttp,
                    onChanged: s.setAllowHttp,
                  ),
                ],
              ),
            ),
            SectionHeader(t('me.sectionData')),
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.history,
                    title: t('me.recent'),
                    subtitle: t('me.recentCount', {'count': s.recentRepos.length}),
                    trailing: TextButton(
                      onPressed: s.recentRepos.isEmpty
                          ? null
                          : () async {
                              await s.clearRecents();
                              if (context.mounted) showToast(context, t('me.recentsCleared'));
                            },
                      child: Text(t('common.clear')),
                    ),
                  ),
                ],
              ),
            ),
            _buildNotificationSection(context, c, s),
            SectionHeader(t('me.sectionAbout')),
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    context,
                    icon: Icons.info_outline,
                    title: 'giteax',
                    subtitle: t('me.appSubtitle'),
                    onTap: () => showToast(context, t('me.appToast')),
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
                            t('me.logout'),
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

  static String _hhmm(int minutes) {
    final h = (minutes ~/ 60).clamp(0, 23).toString().padLeft(2, '0');
    final m = (minutes % 60).clamp(0, 59).toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickQuietTime(
    BuildContext context,
    Session s, {
    required bool start,
  }) async {
    final cur = start ? s.notifQuietStart : s.notifQuietEnd;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (picked == null) return;
    final m = picked.hour * 60 + picked.minute;
    await s.setNotifQuiet(
      start ? m : s.notifQuietStart,
      start ? s.notifQuietEnd : m,
    );
  }

  Widget _buildNotificationSection(
    BuildContext context,
    GiteaxColors c,
    Session s,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(t('me.sectionNotifications')),
        CardBox(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _switchRow(
                context,
                icon: Icons.notifications_active_outlined,
                title: t('me.notifBackground'),
                subtitle: t('me.notifBackgroundSub'),
                value: s.notifEnabled,
                onChanged: (v) async {
                  if (v) {
                    final ok = await SystemNotifications.requestPermission();
                    if (!ok && context.mounted) {
                      showToast(context, t('me.notifPermissionDenied'));
                    }
                  }
                  await s.setNotifEnabled(v);
                },
              ),
              if (s.notifEnabled) ...[
                Divider(height: 1, color: c.border),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 10, 13, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('me.notifInterval'),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                      const SizedBox(height: 6),
                      _Seg(
                        opts: [
                          ['15', t('me.notifEvery15')],
                          ['30', t('me.notifEvery30')],
                          ['60', t('me.notifEvery60')],
                        ],
                        current: '${s.notifInterval}',
                        onSelect: (v) => s.setNotifInterval(int.parse(v)),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: c.border),
                _switchRow(
                  context,
                  icon: Icons.do_not_disturb_on_outlined,
                  title: t('me.notifQuiet'),
                  subtitle: t('me.notifQuietSub'),
                  value: s.notifQuietEnabled,
                  onChanged: s.setNotifQuietEnabled,
                ),
                if (s.notifQuietEnabled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            key: const ValueKey('quiet-start'),
                            onPressed: () =>
                                _pickQuietTime(context, s, start: true),
                            child: Text(
                              '${t('me.notifQuietStart')} ${_hhmm(s.notifQuietStart)}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            key: const ValueKey('quiet-end'),
                            onPressed: () =>
                                _pickQuietTime(context, s, start: false),
                            child: Text(
                              '${t('me.notifQuietEnd')} ${_hhmm(s.notifQuietEnd)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 4, 13, 12),
                  child: Text(
                    t('me.notifNote'),
                    style: TextStyle(fontSize: 11.5, color: c.muted, height: 1.5),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _switch(BuildContext context, Session s, SavedAccount a) async {
    if (a.id == s.activeAccountId || _switchingId != null) return;
    setState(() => _switchingId = a.id);
    try {
      await s.switchAccount(a.id);
      if (!context.mounted) return;
      context.go('/');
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
      if (context.mounted) {
        showToast(context, t('me.switchFailed', {'error': e}));
      }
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
        title: Text(t('login.tokenInvalidTitle')),
        content: Text(
          t('login.tokenInvalidBody', {
            'login': a.login,
            'server': a.server,
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('login.removeAccount')),
          ),
        ],
      ),
    );
    if (remove == true) {
      await s.removeAccount(a.id);
      if (context.mounted) {
        showToast(context, t('me.accountRemoved', {'login': a.login}));
      }
    }
  }

  Future<void> _remove(BuildContext context, Session s, SavedAccount a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('login.removeAccount')),
        content: Text(
          t('me.removeConfirmBody', {
            'login': a.login,
            'server': a.server,
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('me.remove')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.removeAccount(a.id);
      if (context.mounted) {
        showToast(context, t('me.accountRemoved', {'login': a.login}));
      }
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
                      switching ? t('login.switching') : '${a.login} · ${a.server}',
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
                    t('login.current'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.green,
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: t('login.removeAccount'),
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
        title: Text(t('me.logout')),
        content: Text(t('me.logoutConfirmBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('me.logoutConfirm')),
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
