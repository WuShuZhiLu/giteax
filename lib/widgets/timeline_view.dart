import 'package:flutter/material.dart';

import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'comment_card.dart';
import 'common.dart';

/// Issue / PR 事件时间线：评论用 CommentCard，其余事件以紧凑行展示。
class TimelineView extends StatelessWidget {
  const TimelineView({
    super.key,
    required this.events,
    this.linkContext,
  });

  final List<TimelineEvent> events;
  final LinkContext? linkContext;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in events) ...[
          const SizedBox(height: 10),
          if (e.type == 'comment')
            CommentCard(comment: e.toComment(), linkContext: linkContext)
          else
            _EventRow(event: e),
        ],
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});

  final TimelineEvent event;

  IconData _icon() {
    switch (event.type) {
      case 'issue_closed':
      case 'pull_closed':
        return Icons.check_circle_outline;
      case 'issue_reopened':
      case 'pull_reopened':
        return Icons.restart_alt;
      case 'pull_merged':
        return Icons.call_merge;
      case 'label_updated':
      case 'label_deleted':
        return Icons.label_outline;
      case 'assigned':
      case 'unassigned':
        return Icons.person_outline;
      case 'title_changed':
        return Icons.edit_outlined;
      case 'milestone_changed':
        return Icons.flag_outlined;
      case 'referenced':
        return Icons.link;
      default:
        return Icons.bolt_outlined;
    }
  }

  String _describe() {
    final who = event.userLogin.isEmpty ? '有人' : event.userLogin;
    switch (event.type) {
      case 'issue_closed':
        return '$who 关闭了此 Issue';
      case 'issue_reopened':
        return '$who 重新打开了此 Issue';
      case 'pull_closed':
        return '$who 关闭了此 PR';
      case 'pull_reopened':
        return '$who 重新打开了此 PR';
      case 'pull_merged':
        return '$who 合并了此 PR';
      case 'label_updated':
        return event.labelName.isNotEmpty
            ? '$who 添加了标签「${event.labelName}」'
            : '$who 更新了标签';
      case 'label_deleted':
        return event.labelName.isNotEmpty
            ? '$who 移除了标签「${event.labelName}」'
            : '$who 移除了标签';
      case 'assigned':
        return event.assigneeLogin.isNotEmpty
            ? '$who 指派给 ${event.assigneeLogin}'
            : '$who 更新了指派';
      case 'unassigned':
        return '$who 取消了指派';
      case 'title_changed':
        if (event.oldTitle.isNotEmpty && event.newTitle.isNotEmpty) {
          return '$who 将标题从「${event.oldTitle}」改为「${event.newTitle}」';
        }
        return '$who 修改了标题';
      case 'milestone_changed':
        return '$who 更新了里程碑';
      case 'referenced':
        if (event.refIssueNumber != null) {
          return '$who 引用了 #${event.refIssueNumber}';
        }
        if (event.refCommitSha.isNotEmpty) {
          final short = event.refCommitSha.length > 7
              ? event.refCommitSha.substring(0, 7)
              : event.refCommitSha;
          return '$who 引用了提交 $short';
        }
        return '$who 引用了此 Issue';
      default:
        return '$who 触发了 ${event.type}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return CardBox(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      child: Row(
        children: [
          Icon(_icon(), size: 14, color: c.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _describe(),
              style: TextStyle(fontSize: 11.5, color: c.muted, height: 1.4),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            timeAgo(event.createdAt),
            style: TextStyle(fontSize: 10.5, color: c.faint),
          ),
        ],
      ),
    );
  }
}
