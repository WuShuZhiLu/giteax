import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'ci_status.dart';
import 'repo_icon.dart';

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 2),
    ));
}

class NetAvatar extends ConsumerWidget {
  const NetAvatar({super.key, this.url, required this.login, this.size = 28});

  final String? url;
  final String login;
  final double size;

  static const _pairs = [
    [Color(0xFF2F81F7), Color(0xFFA371F7)],
    [Color(0xFF238636), Color(0xFF3FB950)],
    [Color(0xFFD29922), Color(0xFFDB6D28)],
    [Color(0xFF8957E5), Color(0xFFDB61A2)],
    [Color(0xFF1F6FEB), Color(0xFF39C5CF)],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final name = login.trim();
    final initial = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    final sum = name.codeUnits.fold<int>(0, (a, b) => a + b);
    final pair = _pairs[sum % _pairs.length];
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [pair[0], pair[1]]),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
          height: 1,
        ),
      ),
    );
    final u = url ?? '';
    if (u.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        u,
        width: size,
        height: size,
        fit: BoxFit.cover,
        headers: s.authHeaders,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class StatePill extends StatelessWidget {
  const StatePill({
    super.key,
    required this.kind,
    required this.state,
    this.merged = false,
  });

  final String kind; // issue | pull
  final String state;
  final bool merged;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    if (kind == 'pull') {
      if (merged) {
        return Pill(text: 'Merged', color: c.purple, icon: Icons.call_merge);
      }
      if (state == 'open') {
        return Pill(text: 'Open', color: c.green, icon: Icons.call_merge);
      }
      return Pill(text: 'Closed', color: c.red, icon: Icons.call_merge);
    }
    if (state == 'open') {
      return Pill(text: 'Open', color: c.green, icon: Icons.adjust);
    }
    return Pill(
      text: 'Closed',
      color: c.purple,
      icon: Icons.check_circle_outline,
    );
  }
}

class LabelChip extends StatelessWidget {
  const LabelChip({super.key, required this.label});
  final IssueLabel label;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: c.muted.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: Color(label.color),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label.name,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8, left: 2, right: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: c.muted,
                letterSpacing: 0.4,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class OwnerHeader extends StatelessWidget {
  const OwnerHeader({super.key, required this.name, required this.count});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8, left: 2, right: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(fontSize: 11, color: c.faint),
          ),
        ],
      ),
    );
  }
}

class CardBox extends StatelessWidget {
  const CardBox({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(12),
    this.margin = EdgeInsets.zero,
    this.radius = 12,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final content = Padding(padding: padding, child: child);
    return Padding(
      padding: margin,
      child: Material(
        color: color ?? c.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
      ),
    );
  }
}

class TappableRow extends StatelessWidget {
  const TappableRow({
    super.key,
    required this.child,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
  });

  final Widget child;
  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    );
  }
}

List<Widget> withDividers(List<Widget> rows, Color color) {
  final out = <Widget>[];
  for (var i = 0; i < rows.length; i++) {
    if (i > 0) out.add(Divider(height: 1, thickness: 1, color: color));
    out.add(rows[i]);
  }
  return out;
}

/// 首次加载时的骨架占位：保持页面结构，避免整页 spinner 的空白感。
class SkeletonView extends StatelessWidget {
  const SkeletonView({super.key, this.rows = 6});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final block = c.muted.withValues(alpha: 0.12);
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 18,
              width: 140,
              decoration: BoxDecoration(color: block, borderRadius: BorderRadius.circular(6)),
            ),
            const SizedBox(height: 8),
            Container(
              height: 12,
              width: 220,
              decoration: BoxDecoration(color: block, borderRadius: BorderRadius.circular(6)),
            ),
            const SizedBox(height: 18),
            ...List.generate(rows, (i) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    height: 62,
                    decoration: BoxDecoration(
                      color: c.panel,
                      border: Border.all(color: c.border),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          height: 11,
                          width: 90 + (i % 3) * 40.0,
                          decoration: BoxDecoration(
                            color: block,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 9,
                          width: 180 + (i % 2) * 50.0,
                          decoration: BoxDecoration(
                            color: block,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 38, color: c.faint),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: c.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 40, color: c.faint),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.muted, height: 1.55),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.accent,
                  side: BorderSide(color: c.border),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                child: Text(t('common.retry')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class InfoNote extends StatelessWidget {
  const InfoNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(11),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: c.faint),
      ),
    );
  }
}

class BranchChip extends StatelessWidget {
  const BranchChip({super.key, required this.name, this.onTap});

  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Material(
      color: c.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.commit, size: 14, color: c.muted),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 2),
                Icon(Icons.expand_more, size: 15, color: c.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CodeChip extends StatelessWidget {
  const CodeChip(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: c.muted.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11.5,
          color: c.text,
        ),
      ),
    );
  }
}

class RepoRow extends StatelessWidget {
  const RepoRow({super.key, required this.repo, this.onTap});

  final Repo repo;

  /// 自定义点击行为；为空时默认打开仓库页。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final metaStyle = TextStyle(fontSize: 11, color: c.muted);
    return CardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      onTap: onTap ?? () => context.push(repoRoute(repo.owner, repo.name)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: c.muted.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: c.border),
            ),
            child: RepoIcon(size: 18, color: c.muted),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        repo.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (repo.isPrivate) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.lock_outline, size: 13, color: c.muted),
                    ],
                    if (repo.isFork) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.fork_right, size: 13, color: c.muted),
                    ],
                  ],
                ),
                if (repo.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      repo.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.muted,
                        height: 1.4,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (repo.language.isNotEmpty) ...[
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: langColor(repo.language),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(repo.language, style: metaStyle),
                      const SizedBox(width: 10),
                    ],
                    Icon(Icons.star_border, size: 13, color: c.muted),
                    const SizedBox(width: 2),
                    Text('${repo.stars}', style: metaStyle),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        timeAgo(repo.updatedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: metaStyle,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CommitRow extends StatelessWidget {
  const CommitRow({
    super.key,
    required this.commit,
    required this.owner,
    required this.name,
    this.status,
  });

  final Commit commit;
  final String owner;
  final String name;

  /// 合并提交状态（如 success / failure / pending）；为空时不显示。
  final String? status;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return CardBox(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(commitRoute(owner, name, commit.sha)),
      child: Row(
        children: [
          NetAvatar(
            url: commit.authorAvatar,
            login: commit.authorDisplay,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  commit.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${commit.authorDisplay} · ${timeAgo(commit.date)}',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (status != null && status!.isNotEmpty) ...[
            CiStatusPill(state: status!, dense: true),
            const SizedBox(width: 8),
          ],
          Text(
            commit.shortSha,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              color: c.muted,
            ),
          ),
        ],
      ),
    );
  }
}
