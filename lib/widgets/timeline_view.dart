import 'package:flutter/material.dart';

import '../core/l10n.dart';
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
    this.currentUser = '',
    this.onEditComment,
    this.onDeleteComment,
  });

  final List<TimelineEvent> events;
  final LinkContext? linkContext;

  /// 当前登录用户 login；与评论作者一致时显示编辑 / 删除菜单。
  final String currentUser;
  final void Function(Comment comment)? onEditComment;
  final void Function(Comment comment)? onDeleteComment;

  bool _mine(String login) =>
      currentUser.isNotEmpty && login.toLowerCase() == currentUser.toLowerCase();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in events) ...[
          const SizedBox(height: 10),
          if (e.type == 'comment')
            Builder(builder: (_) {
              final cm = e.toComment();
              final mine = _mine(cm.userLogin) && cm.id > 0;
              return CommentCard(
                comment: cm,
                linkContext: linkContext,
                onEdit: mine && onEditComment != null
                    ? () => onEditComment!(cm)
                    : null,
                onDelete: mine && onDeleteComment != null
                    ? () => onDeleteComment!(cm)
                    : null,
              );
            })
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
      case 'reviewed':
        return Icons.rate_review_outlined;
      case 'review_requested':
        return Icons.person_add_alt;
      case 'review_request_removed':
        return Icons.person_off_outlined;
      default:
        return Icons.bolt_outlined;
    }
  }

  String _describe() {
    final who =
        event.userLogin.isEmpty ? t('widgets.timeline.someone') : event.userLogin;
    switch (event.type) {
      case 'issue_closed':
        return t('widgets.timeline.issueClosed', {'who': who});
      case 'issue_reopened':
        return t('widgets.timeline.issueReopened', {'who': who});
      case 'pull_closed':
        return t('widgets.timeline.pullClosed', {'who': who});
      case 'pull_reopened':
        return t('widgets.timeline.pullReopened', {'who': who});
      case 'pull_merged':
        return t('widgets.timeline.pullMerged', {'who': who});
      case 'label_updated':
        return event.labelName.isNotEmpty
            ? t('widgets.timeline.labelAdded',
                {'who': who, 'label': event.labelName})
            : t('widgets.timeline.labelUpdated', {'who': who});
      case 'label_deleted':
        return event.labelName.isNotEmpty
            ? t('widgets.timeline.labelRemoved',
                {'who': who, 'label': event.labelName})
            : t('widgets.timeline.labelRemovedEmpty', {'who': who});
      case 'assigned':
        return event.assigneeLogin.isNotEmpty
            ? t('widgets.timeline.assigned',
                {'who': who, 'assignee': event.assigneeLogin})
            : t('widgets.timeline.assignUpdated', {'who': who});
      case 'unassigned':
        return t('widgets.timeline.unassigned', {'who': who});
      case 'title_changed':
        if (event.oldTitle.isNotEmpty && event.newTitle.isNotEmpty) {
          return t('widgets.timeline.titleChanged', {
            'who': who,
            'old': event.oldTitle,
            'new': event.newTitle,
          });
        }
        return t('widgets.timeline.titleEdited', {'who': who});
      case 'milestone_changed':
        return t('widgets.timeline.milestoneChanged', {'who': who});
      case 'referenced':
        if (event.refIssueNumber != null) {
          return t('widgets.timeline.referencedIssue',
              {'who': who, 'number': event.refIssueNumber});
        }
        if (event.refCommitSha.isNotEmpty) {
          final short = event.refCommitSha.length > 7
              ? event.refCommitSha.substring(0, 7)
              : event.refCommitSha;
          return t('widgets.timeline.referencedCommit',
              {'who': who, 'sha': short});
        }
        return t('widgets.timeline.referencedThis', {'who': who});
      case 'reviewed':
        return t('widgets.timeline.reviewed', {'who': who});
      case 'review_requested':
        return t('widgets.timeline.reviewRequested', {'who': who});
      case 'review_request_removed':
        return t('widgets.timeline.reviewRequestRemoved', {'who': who});
      default:
        return t('widgets.timeline.triggered', {'who': who, 'type': event.type});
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
