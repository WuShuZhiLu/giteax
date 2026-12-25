import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/browser.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import 'app_icon.dart';
import 'common.dart';

const String giteaxRepoUrl = 'https://github.com/WuShuZhiLu/giteax';

/// 与原型一致的「关于」悬浮弹窗：应用图标、版本行、检查更新与仓库链接。
Future<void> showGiteaxAbout(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.58),
    builder: (dialogContext) => _GiteaxAboutDialog(parentContext: context),
  );
}

class _GiteaxAboutDialog extends StatelessWidget {
  const _GiteaxAboutDialog({required this.parentContext});

  final BuildContext parentContext;

  Future<void> _openLink(BuildContext dialogContext, String url) async {
    final ok = await openInBrowser(url);
    if (ok || !dialogContext.mounted) return;
    Navigator.of(dialogContext).pop();
    if (parentContext.mounted) {
      showToast(parentContext, t('about.openFailed', {'url': url}));
    }
  }

  void _checkUpdate(BuildContext dialogContext) {
    Navigator.of(dialogContext).pop();
    if (parentContext.mounted) {
      showToast(parentContext, t('about.upToDate'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          decoration: BoxDecoration(
            color: c.panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 36,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const AppIcon(size: 54),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GiteaX',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t('about.subtitle'),
                              style: TextStyle(fontSize: 12, color: c.muted, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 26),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const _AboutVersionRow(),
                  _AboutLink(
                    icon: Icons.refresh,
                    title: t('about.checkUpdate'),
                    subtitle: t('about.upToDate'),
                    onTap: () => _checkUpdate(context),
                  ),
                  _AboutLink(
                    icon: Icons.menu_book_outlined,
                    title: t('about.gitRepo'),
                    subtitle: t('about.gitRepoSub'),
                    onTap: () => _openLink(context, giteaxRepoUrl),
                  ),
                  _AboutLink(
                    icon: Icons.error_outline,
                    title: t('about.issues'),
                    subtitle: t('about.issuesSub'),
                    onTap: () => _openLink(context, '$giteaxRepoUrl/issues'),
                  ),
                  _AboutLink(
                    icon: Icons.star_outline,
                    iconColor: c.yellow,
                    title: t('about.star'),
                    subtitle: t('about.starSub'),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.yellow.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star, size: 12, color: c.yellow),
                          const SizedBox(width: 3),
                          Text(
                            t('about.starBadge'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: c.yellow,
                            ),
                          ),
                        ],
                      ),
                    ),
                    onTap: () => _openLink(context, giteaxRepoUrl),
                  ),
                ],
              ),
              Positioned(
                top: -12,
                right: -10,
                child: IconButton(
                  tooltip: t('common.close'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, size: 18, color: c.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutVersionRow extends StatefulWidget {
  const _AboutVersionRow();

  @override
  State<_AboutVersionRow> createState() => _AboutVersionRowState();
}

class _AboutVersionRowState extends State<_AboutVersionRow> {
  late final Future<String> _version = _loadVersion();

  Future<String> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final version = info.version.trim();
      if (version.isEmpty) return '—';
      final build = info.buildNumber.trim();
      return build.isEmpty ? version : '$version+$build';
    } catch (_) {
      return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: c.inset,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: FutureBuilder<String>(
        future: _version,
        builder: (context, snapshot) {
          return Row(
            children: [
              Icon(Icons.sell_outlined, size: 14, color: c.muted),
              const SizedBox(width: 6),
              Text(t('about.currentVersion'), style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  snapshot.data ?? '…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.text),
                ),
              ),
              if (!kReleaseMode) ...[
                const SizedBox(width: 8),
                Text(t('about.devVersion'), style: TextStyle(fontSize: 11, color: c.muted)),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AboutLink extends StatelessWidget {
  const _AboutLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor,
    this.trailing,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 11),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: iconColor ?? c.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: c.muted, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ?? Icon(Icons.chevron_right, size: 16, color: c.faint),
            ],
          ),
        ),
      ),
    );
  }
}
