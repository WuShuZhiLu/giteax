import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/l10n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/comment_card.dart';
import '../widgets/common.dart';
import '../widgets/markdown_view.dart';
import '../widgets/timeline_view.dart';
import 'edit_issue_page.dart';

class IssuePage extends ConsumerStatefulWidget {
  const IssuePage({
    super.key,
    required this.owner,
    required this.name,
    required this.number,
  });

  final String owner;
  final String name;
  final int number;

  @override
  ConsumerState<IssuePage> createState() => _IssuePageState();
}

class _IssuePageState extends ConsumerState<IssuePage> {
  Issue? _issue;
  List<Comment>? _comments;
  List<TimelineEvent>? _timeline;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  final TextEditingController _comment = TextEditingController();
  String _draftKey = '';

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    _draftKey = s.draftKey(
      'comment:issue',
      target: '${widget.owner}/${widget.name}#${widget.number}',
    );
    final saved = s.draft(_draftKey);
    if (saved.isNotEmpty) _comment.text = saved;
    _comment.addListener(_saveDraft);
    _load();
  }

  void _saveDraft() {
    if (_draftKey.isEmpty) return;
    unawaited(ref.read(sessionProvider).saveDraft(_draftKey, _comment.text));
  }

  @override
  void dispose() {
    _comment.removeListener(_saveDraft);
    _comment.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final s = ref.read(sessionProvider);
    try {
      await s.api.createComment(
            widget.owner,
            widget.name,
            widget.number,
            text,
          );
      _comment.clear();
      await s.clearDraft(_draftKey);
      if (mounted) showToast(context, t('detail.commentPosted'));
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          t('detail.operationFailed', {
            'error': e is ApiException ? e.message : '$e',
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editComment(Comment cm) async {
    final ctl = TextEditingController(text: cm.body);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('detail.editComment')),
        content: SizedBox(
          width: 520,
          child: TextField(
            key: const ValueKey('edit-comment-field'),
            controller: ctl,
            minLines: 4,
            maxLines: 10,
            autofocus: true,
            style: const TextStyle(fontSize: 13.5),
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('common.save')),
          ),
        ],
      ),
    );
    final text = ctl.text.trim();
    if (ok != true || text.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final s = ref.read(sessionProvider);
      await s.api.editComment(widget.owner, widget.name, cm.id, text);
      s.cache.clear();
      if (mounted) showToast(context, t('detail.commentUpdated'));
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          t('detail.operationFailed', {
            'error': e is ApiException ? e.message : '$e',
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteComment(Comment cm) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('detail.deleteComment')),
        content: Text(t('detail.deleteCommentConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final s = ref.read(sessionProvider);
      await s.api.deleteComment(widget.owner, widget.name, cm.id);
      s.cache.clear();
      if (mounted) showToast(context, t('detail.commentDeleted'));
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          t('detail.operationFailed', {
            'error': e is ApiException ? e.message : '$e',
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openEdit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditIssuePage(
          owner: widget.owner,
          name: widget.name,
          number: widget.number,
        ),
      ),
    );
    if (changed == true && mounted) await _load();
  }

  Future<void> _toggleState(Issue issue, {bool withComment = false}) async {
    if (_busy) return;
    final next = issue.state == 'open' ? 'closed' : 'open';
    if (withComment) {
      final ctl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t('detail.closeWithComment')),
          content: TextField(
            key: const ValueKey('close-comment-field'),
            controller: ctl,
            minLines: 2,
            maxLines: 6,
            autofocus: true,
            decoration: InputDecoration(
              hintText: t('detail.closeCommentHint'),
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('detail.confirmClose')),
            ),
          ],
        ),
      );
      final text = ctl.text.trim();
      if (ok != true || !mounted) return;
      setState(() => _busy = true);
      final s = ref.read(sessionProvider);
      try {
        if (text.isNotEmpty) {
          await s.api.createComment(
            widget.owner,
            widget.name,
            widget.number,
            text,
          );
        }
        await s.api.setIssueState(
          widget.owner,
          widget.name,
          widget.number,
          next,
        );
        s.cache.clear();
        if (mounted) showToast(context, t('detail.stateUpdated'));
        await _load();
      } catch (e) {
        if (mounted) {
          showToast(
            context,
            t('detail.operationFailed', {
              'error': e is ApiException ? e.message : '$e',
            }),
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    setState(() => _busy = true);
    try {
      final s = ref.read(sessionProvider);
      await s.api.setIssueState(
        widget.owner,
        widget.name,
        widget.number,
        next,
      );
      s.cache.clear();
      if (mounted) showToast(context, t('detail.stateUpdated'));
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          t('detail.operationFailed', {
            'error': e is ApiException ? e.message : '$e',
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _composer(BuildContext context, GiteaxColors c) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: c.bg,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _comment,
                minLines: 1,
                maxLines: 4,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: t('detail.commentHint'),
                  hintStyle: TextStyle(fontSize: 13, color: c.faint),
                  filled: true,
                  fillColor: c.inset,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.accent, width: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: t('detail.sendComment'),
              onPressed: _busy ? null : _sendComment,
              icon: _busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.accent,
                      ),
                    )
                  : Icon(Icons.send, color: c.accent, size: 21),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = ref.read(sessionProvider).api;
    try {
      final issue = await api.issue(widget.owner, widget.name, widget.number);
      List<TimelineEvent>? timeline;
      try {
        timeline = await api.timeline(widget.owner, widget.name, widget.number);
      } catch (_) {
        // 旧版 Gitea 无 timeline 接口，回退到评论列表。
      }
      final comments = timeline == null
          ? await api.issueComments(widget.owner, widget.name, widget.number)
          : const <Comment>[];
      if (!mounted) return;
      setState(() {
        _issue = issue;
        _timeline = timeline;
        _comments = comments;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final issue = _issue;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '#${widget.number}',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text),
            ),
            Text(
              '${widget.owner}/${widget.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: c.muted),
            ),
          ],
        ),
        actions: [
          if (issue != null)
            IconButton(
              tooltip: t('common.edit'),
              onPressed: _busy ? null : _openEdit,
              icon: Icon(Icons.edit_outlined, color: c.muted),
            ),
          if (issue != null)
            IconButton(
              tooltip: issue.state == 'open'
                  ? t('detail.closeIssue')
                  : t('detail.reopenIssue'),
              onPressed: _busy ? null : () => _toggleState(issue),
              icon: Icon(
                issue.state == 'open'
                    ? Icons.check_circle_outline
                    : Icons.replay,
                color: issue.state == 'open' ? c.green : c.accent,
              ),
            ),
          if (issue != null && issue.state == 'open')
            PopupMenuButton<String>(
              key: const ValueKey('issue-more'),
              tooltip: t('common.more'),
              enabled: !_busy,
              onSelected: (v) {
                if (v == 'closeComment') _toggleState(issue, withComment: true);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'closeComment',
                  child: Text(t('detail.closeWithComment')),
                ),
              ],
            ),
          if (issue != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: StatePill(kind: 'issue', state: issue.state),
              ),
            ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : (_error != null || issue == null
              ? ErrorView(message: _error ?? t('detail.loadFailed'), onRetry: _load)
              : Column(
                  children: [
                    Expanded(child: _body(context, c, issue)),
                    _composer(context, c),
                  ],
                )),
    );
  }

  Widget _body(BuildContext context, GiteaxColors c, Issue issue) {
    final comments = _comments ?? const <Comment>[];
    final timeline = _timeline;
    final s = ref.watch(sessionProvider);
    final me = s.user?.login ?? '';
    final commentCount = timeline == null
        ? comments.length
        : timeline.where((e) => e.type == 'comment').length;
    final linkCtx = LinkContext(
      server: s.server,
      owner: widget.owner,
      repo: widget.name,
    );
    bool mine(Comment cm) =>
        me.isNotEmpty && cm.userLogin.toLowerCase() == me.toLowerCase() && cm.id > 0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Text(
            issue.title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatePill(kind: 'issue', state: issue.state),
              Text(
                t('detail.issueCreatedBy', {
                  'user': issue.userLogin,
                  'time': timeAgo(issue.createdAt),
                }),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
              Text(
                t('detail.commentCount', {'count': commentCount}),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
              if (issue.assignees.isNotEmpty)
                Pill(
                  text: issue.assignees.join(', '),
                  color: c.accent,
                  icon: Icons.person_outline,
                ),
              ...issue.labels.map((l) => LabelChip(label: l)),
              if (issue.milestoneTitle.isNotEmpty)
                Pill(
                  text: issue.milestoneTitle,
                  color: c.orange,
                  icon: Icons.flag_outlined,
                ),
              if (issue.dueDate != null)
                Pill(
                  text: t('detail.dueDateLabel', {'date': formatDate(issue.dueDate)}),
                  color: c.yellow,
                  icon: Icons.event_outlined,
                ),
            ],
          ),
          const SizedBox(height: 10),
          CardBox(
            child: issue.body.trim().isEmpty
                ? Text(t('detail.noDescription'), style: TextStyle(fontSize: 12, color: c.faint))
                : MarkdownView(data: issue.body, linkContext: linkCtx),
          ),
          if (timeline != null)
            TimelineView(
              events: timeline,
              linkContext: linkCtx,
              currentUser: me,
              onEditComment: _editComment,
              onDeleteComment: _deleteComment,
            )
          else
            ...comments.map((cm) => Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: CommentCard(
                    comment: cm,
                    linkContext: linkCtx,
                    onEdit: mine(cm) ? () => _editComment(cm) : null,
                    onDelete: mine(cm) ? () => _deleteComment(cm) : null,
                  ),
                )),
        ],
      ),
    );
  }
}
