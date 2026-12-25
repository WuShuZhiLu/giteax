import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/capabilities.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'common.dart';

bool isCiSuccess(String state) =>
    state == 'success' || state == 'passed' || state == 'passing';

bool isCiFailure(String state) =>
    state == 'failure' || state == 'failed' || state == 'error' || state == 'failing';

bool isCiPending(String state) => const {
      'pending',
      'in_progress',
      'running',
      'queued',
      'waiting',
      'blocked',
      'requested',
      'expected',
    }.contains(state);

bool isCiCancelled(String state) =>
    state == 'cancelled' || state == 'canceled' || state == 'skipped' || state == 'neutral' || state == 'stale';

String ciLabel(String state) {
  final s = state.toLowerCase();
  if (isCiSuccess(s)) return t('ci.success');
  if (isCiFailure(s)) return t('ci.failure');
  if (s == 'in_progress' || s == 'running') return t('ci.running');
  if (s == 'queued' || s == 'waiting' || s == 'blocked' || s == 'requested' || s == 'expected') {
    return t('ci.queued');
  }
  if (s == 'pending') return t('ci.pending');
  if (s == 'warning') return t('ci.warning');
  if (s == 'cancelled' || s == 'canceled') return t('ci.cancelled');
  if (s == 'skipped') return t('ci.skipped');
  if (s == 'neutral') return t('ci.neutral');
  return state.isEmpty ? t('ci.none') : state;
}

Color ciColor(GiteaxColors c, String state) {
  final s = state.toLowerCase();
  if (isCiSuccess(s)) return c.green;
  if (isCiFailure(s)) return c.red;
  if (s == 'warning') return c.orange;
  if (isCiPending(s)) return s == 'pending' ? c.yellow : c.accent;
  return c.muted;
}

IconData ciIcon(String state) {
  final s = state.toLowerCase();
  if (isCiSuccess(s)) return Icons.check_circle_outline;
  if (isCiFailure(s)) return Icons.cancel_outlined;
  if (isCiPending(s)) return Icons.hourglass_empty;
  if (s == 'cancelled' || s == 'canceled') return Icons.block;
  if (s == 'skipped') return Icons.skip_next_outlined;
  return Icons.remove_circle_outline;
}

/// 提交状态 / Actions 运行状态的统一小徽标。
class CiStatusPill extends StatelessWidget {
  const CiStatusPill({super.key, required this.state, this.label, this.dense = false});

  final String state;
  final String? label;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final s = state.toLowerCase();
    final text = label ?? ciLabel(s);
    final col = ciColor(c, s);
    final icon = ciIcon(s);
    if (dense) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: col),
          const SizedBox(width: 3),
          Text(text, style: TextStyle(fontSize: 10.5, color: col, fontWeight: FontWeight.w600)),
        ],
      );
    }
    return Pill(text: text, color: col, icon: icon);
  }
}

/// 带提交状态徽标的提交行：懒加载当前提交的合并状态，接口不支持时静默隐藏。
class CommitRowWithStatus extends ConsumerStatefulWidget {
  const CommitRowWithStatus({
    super.key,
    required this.commit,
    required this.owner,
    required this.name,
  });

  final Commit commit;
  final String owner;
  final String name;

  @override
  ConsumerState<CommitRowWithStatus> createState() => _CommitRowWithStatusState();
}

class _CommitRowWithStatusState extends ConsumerState<CommitRowWithStatus> {
  late final Future<String?> _future = _load();

  Future<String?> _load() async {
    final s = ref.read(sessionProvider);
    if (!s.capabilities.supports(Cap.commitStatus)) return null;
    try {
      final st = await s.api.commitStatus(
        widget.owner,
        widget.name,
        widget.commit.sha,
      );
      if (st == null || !st.hasAny) return null;
      return st.effectiveState;
    } on ApiException catch (e) {
      if (e.unsupported) {
        s.capabilities.markUnsupported(Cap.commitStatus);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _future,
      builder: (context, snap) => CommitRow(
        commit: widget.commit,
        owner: widget.owner,
        name: widget.name,
        status: snap.data,
      ),
    );
  }
}
