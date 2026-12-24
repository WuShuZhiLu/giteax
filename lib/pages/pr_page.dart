import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/capabilities.dart';
import '../core/diff.dart';
import '../core/l10n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/ci_status.dart';
import '../widgets/comment_card.dart';
import '../widgets/common.dart';
import '../widgets/diff_view.dart';
import '../widgets/markdown_view.dart';
import '../widgets/paged_list.dart';
import '../widgets/timeline_view.dart';
import 'edit_issue_page.dart';

class _ReviewResult {
  const _ReviewResult(this.event, this.body);
  final String event;
  final String body;
}

class PrPage extends ConsumerStatefulWidget {
  const PrPage({
    super.key,
    required this.owner,
    required this.name,
    required this.number,
    this.initialTab = 'conv',
  });

  final String owner;
  final String name;
  final int number;
  final String initialTab;

  @override
  ConsumerState<PrPage> createState() => _PrPageState();
}

class _PrPageState extends ConsumerState<PrPage> {
  Pull? _pull;
  List<Comment>? _comments;
  List<TimelineEvent>? _timeline;
  List<PullReview> _reviews = [];
  List<ReviewComment> _reviewComments = [];
  CombinedStatus? _ciStatus;
  final List<ReviewDraftComment> _pendingComments = [];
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
      'comment:pr',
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
      s.cache.clear();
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

  /* ------------------------------ Merge dialog ----------------------------- */

  Future<void> _merge(Pull p) async {
    if (_busy) return;
    final titleCtl = TextEditingController(text: '${p.title} (#${p.number})');
    final msgCtl = TextEditingController();
    String method = 'merge';
    var deleteBranch = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.gc;
        return StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            title: Text(t('detail.mergePull')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!p.mergeable)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        t('merge.conflict'),
                        style: TextStyle(fontSize: 12.5, color: c.red),
                      ),
                    ),
                  if (_ciStatus != null && _ciStatus!.hasAny)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Text(
                            '${t('ci.checks')}: ',
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                          CiStatusPill(state: _ciStatus!.effectiveState),
                        ],
                      ),
                    ),
                  Text(t('merge.method'), style: TextStyle(fontSize: 12, color: c.muted)),
                  for (final m in const [
                    ['merge', 'merge.methodMerge'],
                    ['squash', 'merge.methodSquash'],
                    ['rebase', 'merge.methodRebase'],
                  ])
                    RadioListTile<String>(
                      key: ValueKey('merge-${m[0]}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(t(m[1]), style: const TextStyle(fontSize: 13)),
                      value: m[0],
                      // ignore: deprecated_member_use
                      groupValue: method,
                      // ignore: deprecated_member_use
                      onChanged: (v) => setDlg(() => method = v ?? 'merge'),
                    ),
                  const SizedBox(height: 4),
                  TextField(
                    key: const ValueKey('merge-title'),
                    controller: titleCtl,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: t('merge.title'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('merge-message'),
                    controller: msgCtl,
                    minLines: 2,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: t('merge.message'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  CheckboxListTile(
                    key: const ValueKey('merge-delete-branch'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: deleteBranch,
                    title: Text(
                      t('merge.deleteBranch', {'branch': p.headLabel}),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    onChanged: (v) => setDlg(() => deleteBranch = v ?? false),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('common.cancel')),
              ),
              FilledButton(
                key: const ValueKey('merge-confirm'),
                onPressed: p.mergeable ? () => Navigator.pop(ctx, true) : null,
                child: Text(t('detail.mergePull')),
              ),
            ],
          ),
        );
      },
    );
    final title = titleCtl.text.trim();
    final message = msgCtl.text.trim();
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final s = ref.read(sessionProvider);
    try {
      await s.api.mergePull(
        widget.owner,
        widget.name,
        widget.number,
        method: method,
        title: title,
        message: message,
        deleteBranch: deleteBranch,
      );
      s.cache.clear();
      if (mounted) showToast(context, t('detail.merged'));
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

  /* ------------------------------ Review flow ------------------------------ */

  Future<void> _queueInlineComment(DiffFile file, DiffLine line) async {
    final ctl = TextEditingController();
    final pos = line.type == '-'
        ? '${t('review.oldLine')} ${line.oldNo ?? ''}'
        : '${t('review.newLine')} ${line.newNo ?? ''}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('review.addInline')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${file.path} · $pos',
              style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: ctx.gc.muted),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('inline-comment-field'),
              controller: ctl,
              minLines: 3,
              maxLines: 8,
              autofocus: true,
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: t('review.inlineHint'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            key: const ValueKey('inline-comment-add'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('review.add')),
          ),
        ],
      ),
    );
    final text = ctl.text.trim();
    if (ok != true || text.isEmpty || !mounted) return;
    setState(() {
      _pendingComments.add(ReviewDraftComment(
        path: file.path,
        body: text,
        oldPosition: line.type == '-' ? (line.oldNo ?? 0) : 0,
        newPosition: line.type == '-' ? 0 : (line.newNo ?? 0),
      ));
    });
    showToast(context, t('review.queued'));
  }

  List<ReviewComment> get _allReviewComments {
    final me = ref.read(sessionProvider).user;
    final pending = <ReviewComment>[];
    for (var i = 0; i < _pendingComments.length; i++) {
      final d = _pendingComments[i];
      pending.add(ReviewComment(
        id: -(i + 1),
        reviewId: 0,
        userLogin: me?.login ?? '',
        userAvatar: me?.avatarUrl ?? '',
        body: d.body,
        path: d.path,
        oldPosition: d.oldPosition,
        newPosition: d.newPosition,
        commitId: '',
        createdAt: null,
        resolved: false,
      ));
    }
    return [..._reviewComments, ...pending];
  }

  Future<void> _submitReview() async {
    if (_busy) return;
    final s = ref.read(sessionProvider);
    final draftKey = s.draftKey(
      'review:pr',
      target: '${widget.owner}/${widget.name}#${widget.number}',
    );
    final ctl = TextEditingController(text: s.draft(draftKey));
    final result = await showDialog<_ReviewResult>(
      context: context,
      builder: (ctx) {
        final c = ctx.gc;
        return AlertDialog(
          title: Text(t('review.submitTitle')),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_pendingComments.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        t('review.pendingInline', {'count': _pendingComments.length}),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ),
                  TextField(
                    key: const ValueKey('review-body'),
                    controller: ctl,
                    minLines: 4,
                    maxLines: 10,
                    style: const TextStyle(fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: t('review.bodyHint'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (!s.capabilities.supports(Cap.reviewInline) && _pendingComments.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        t('review.inlineUnsupported'),
                        style: TextStyle(fontSize: 12, color: c.red),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton(
                        key: const ValueKey('review-comment'),
                        onPressed: () => Navigator.pop(ctx, _ReviewResult('COMMENT', ctl.text)),
                        child: Text(t('review.eventComment')),
                      ),
                      OutlinedButton(
                        key: const ValueKey('review-request-changes'),
                        onPressed: () =>
                            Navigator.pop(ctx, _ReviewResult('REQUEST_CHANGES', ctl.text)),
                        child: Text(t('review.eventRequestChanges')),
                      ),
                      FilledButton(
                        key: const ValueKey('review-approve'),
                        onPressed: () => Navigator.pop(ctx, _ReviewResult('APPROVED', ctl.text)),
                        child: Text(t('review.eventApprove')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('common.cancel')),
            ),
          ],
        );
      },
    );
    if (result == null || !mounted) return;
    final body = result.body.trim();
    if (result.event == 'COMMENT' && body.isEmpty && _pendingComments.isEmpty) {
      showToast(context, t('review.contentRequired'));
      return;
    }
    if (body.isNotEmpty) await s.saveDraft(draftKey, body);
    setState(() => _busy = true);
    try {
      await s.api.createPullReview(
        widget.owner,
        widget.name,
        widget.number,
        event: result.event,
        body: body,
        comments: List.of(_pendingComments),
      );
      await s.clearDraft(draftKey);
      s.cache.clear();
      if (mounted) showToast(context, t('review.submitted'));
      if (mounted) {
        setState(() {
          _pendingComments.clear();
          _busy = false;
        });
        await _load();
      }
    } on ApiException catch (e) {
      if (e.unsupported) s.capabilities.markUnsupported(Cap.review);
      if (mounted) {
        setState(() => _busy = false);
        showToast(
          context,
          t('detail.operationFailed', {'error': e.message}),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showToast(
          context,
          t('detail.operationFailed', {'error': '$e'}),
        );
      }
    }
  }

  Future<void> _requestReviewers() async {
    final s = ref.read(sessionProvider);
    if (!s.capabilities.supports(Cap.reviewRequest)) return;
    List<GiteaUser> users;
    try {
      users = await s.api.repoAssignees(widget.owner, widget.name);
    } on ApiException catch (e) {
      if (e.unsupported) s.capabilities.markUnsupported(Cap.assignees);
      if (mounted) {
        showToast(context, t('detail.operationFailed', {'error': e.message}));
      }
      return;
    } catch (e) {
      if (mounted) {
        showToast(context, t('detail.operationFailed', {'error': '$e'}));
      }
      return;
    }
    if (!mounted) return;
    final selected = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(t('review.requestReviewers')),
          content: users.isEmpty
              ? Text(t('review.noReviewers'))
              : Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final u in users)
                      FilterChip(
                        label: Text(u.login),
                        selected: selected.contains(u.login),
                        onSelected: (on) => setDlg(() {
                          if (on) {
                            selected.add(u.login);
                          } else {
                            selected.remove(u.login);
                          }
                        }),
                      ),
                  ],
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('common.cancel')),
            ),
            FilledButton(
              onPressed: selected.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: Text(t('review.request')),
            ),
          ],
        ),
      ),
    );
    if (ok != true || selected.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await s.api.requestReviewers(
        widget.owner,
        widget.name,
        widget.number,
        selected.toList(),
      );
      s.cache.clear();
      if (mounted) showToast(context, t('review.requested'));
      await _load();
    } on ApiException catch (e) {
      if (e.unsupported) s.capabilities.markUnsupported(Cap.reviewRequest);
      if (mounted) {
        showToast(context, t('detail.operationFailed', {'error': e.message}));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /* --------------------------------- Load ---------------------------------- */

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final s = ref.read(sessionProvider);
    final api = s.api;
    try {
      final pull = await api.pull(widget.owner, widget.name, widget.number);
      List<TimelineEvent>? timeline;
      try {
        timeline = await api.timeline(widget.owner, widget.name, widget.number);
      } catch (_) {
        // 旧版 Gitea 无 timeline 接口，回退到评论列表。
      }
      final comments = timeline == null
          ? await api.issueComments(widget.owner, widget.name, widget.number)
          : const <Comment>[];
      var reviews = <PullReview>[];
      final reviewComments = <ReviewComment>[];
      CombinedStatus? ci;
      if (s.capabilities.supports(Cap.review)) {
        try {
          reviews = await api.pullReviews(widget.owner, widget.name, widget.number);
          if (s.capabilities.supports(Cap.reviewInline)) {
            for (final r in reviews) {
              if (r.id <= 0 || r.isRequest || r.isPending) continue;
              try {
                final list = await api.pullReviewComments(
                  widget.owner,
                  widget.name,
                  widget.number,
                  r.id,
                );
                reviewComments.addAll(list);
              } on ApiException catch (e) {
                if (e.unsupported) {
                  s.capabilities.markUnsupported(Cap.reviewInline);
                  break;
                }
              } catch (_) {}
            }
          }
        } on ApiException catch (e) {
          if (e.unsupported) s.capabilities.markUnsupported(Cap.review);
        } catch (_) {}
      }
      if (pull.headSha.isNotEmpty && s.capabilities.supports(Cap.commitStatus)) {
        try {
          ci = await api.commitStatus(widget.owner, widget.name, pull.headSha);
        } on ApiException catch (e) {
          if (e.unsupported) s.capabilities.markUnsupported(Cap.commitStatus);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _pull = pull;
        _timeline = timeline;
        _comments = comments;
        _reviews = reviews;
        _reviewComments = reviewComments;
        _ciStatus = ci;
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

  /* --------------------------------- Build --------------------------------- */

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

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final p = _pull;
    final s = ref.watch(sessionProvider);
    final initial = widget.initialTab == 'files'
        ? 2
        : (widget.initialTab == 'commits' ? 1 : 0);
    final canReview = s.capabilities.supports(Cap.review) &&
        p != null &&
        p.state == 'open' &&
        !p.merged;
    final canRequest = s.capabilities.supports(Cap.reviewRequest) &&
        p != null &&
        p.state == 'open' &&
        !p.merged;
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
          if (p != null)
            IconButton(
              tooltip: t('common.edit'),
              onPressed: _busy ? null : _openEdit,
              icon: Icon(Icons.edit_outlined, color: c.muted),
            ),
          if (canReview)
            IconButton(
              tooltip: t('review.review'),
              onPressed: _busy ? null : _submitReview,
              icon: Badge(
                isLabelVisible: _pendingComments.isNotEmpty,
                label: Text('${_pendingComments.length}'),
                child: Icon(Icons.rate_review_outlined, color: c.muted),
              ),
            ),
          if (canRequest || canReview)
            PopupMenuButton<String>(
              key: const ValueKey('pr-more'),
              tooltip: t('common.more'),
              enabled: !_busy,
              onSelected: (v) {
                if (v == 'reviewers') _requestReviewers();
              },
              itemBuilder: (_) => [
                if (canRequest)
                  PopupMenuItem(
                    value: 'reviewers',
                    child: Text(t('review.requestReviewers')),
                  ),
              ],
            ),
          if (p != null && !p.merged && p.state == 'open')
            IconButton(
              tooltip: t('detail.mergePull'),
              onPressed: _busy ? null : () => _merge(p),
              icon: Icon(Icons.call_merge, color: c.purple),
            ),
          if (p != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: StatePill(kind: 'pull', state: p.state, merged: p.merged),
              ),
            ),
        ],
      ),
      body: p == null
          ? (_loading
              ? const LoadingView()
              : ErrorView(message: _error ?? t('detail.loadFailed'), onRetry: _load))
          : DefaultTabController(
              length: 3,
              initialIndex: initial,
              child: Column(
                children: [
                  TabBar(
                    labelColor: c.text,
                    unselectedLabelColor: c.muted,
                    indicatorColor: c.orange,
                    indicatorWeight: 2,
                    dividerColor: c.border,
                    labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    tabs: [
                      Tab(text: t('detail.tabConversation')),
                      Tab(text: t('detail.tabCommits')),
                      Tab(text: t('detail.tabFiles')),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _convTab(context, c, p),
                        PagedListView<Commit>(
                          loader: (page) async {
                            if (page > 1) {
                              return const PageResult<Commit>([], rawCount: 0, total: 0);
                            }
                            final list = await ref
                                .read(sessionProvider)
                                .api
                                .pullCommits(widget.owner, widget.name, widget.number);
                            return PageResult(list, rawCount: list.length, total: list.length);
                          },
                          pageSize: 1000,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                          header: _header(context, p),
                          emptyIcon: Icons.commit,
                          emptyText: t('detail.noCommits'),
                          itemBuilder: (context, commit) => CommitRowWithStatus(
                            commit: commit,
                            owner: widget.owner,
                            name: widget.name,
                          ),
                        ),
                        _PrFilesTab(
                          owner: widget.owner,
                          name: widget.name,
                          number: widget.number,
                          header: _header(context, p),
                          reviewComments: _allReviewComments,
                          onAddComment: s.capabilities.supports(Cap.review)
                              ? _queueInlineComment
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _reviewCard(BuildContext context, PullReview r) {
    final c = context.gc;
    final approved = r.isApproved;
    final changes = r.isChangesRequested;
    final col = approved ? c.green : (changes ? c.red : c.muted);
    final label = approved
        ? t('review.stateApproved')
        : (changes ? t('review.stateChangesRequested') : t('review.stateCommented'));
    final linkCtx = LinkContext(
      server: ref.read(sessionProvider).server,
      owner: widget.owner,
      repo: widget.name,
    );
    return CardBox(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NetAvatar(login: r.userLogin, url: r.userAvatar, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  r.userLogin,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              Pill(
                text: label,
                color: col,
                icon: approved
                    ? Icons.check_circle_outline
                    : (changes ? Icons.error_outline : Icons.rate_review_outlined),
              ),
            ],
          ),
          if (r.body.trim().isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: c.border),
            ),
            MarkdownView(data: r.body, linkContext: linkCtx),
          ],
        ],
      ),
    );
  }

  Widget _convTab(BuildContext context, GiteaxColors c, Pull p) {
    final comments = _comments ?? const <Comment>[];
    final timeline = _timeline;
    final s = ref.watch(sessionProvider);
    final me = s.user?.login ?? '';
    final linkCtx = LinkContext(
      server: s.server,
      owner: widget.owner,
      repo: widget.name,
    );
    bool mine(Comment cm) =>
        me.isNotEmpty && cm.userLogin.toLowerCase() == me.toLowerCase() && cm.id > 0;
    final shownReviews = _reviews
        .where((r) => !r.isRequest && !r.isPending && r.id > 0)
        .toList();
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _header(context, p),
                if (p.body.trim().isNotEmpty)
                  CardBox(
                    margin: const EdgeInsets.only(top: 10),
                    child: MarkdownView(data: p.body, linkContext: linkCtx),
                  ),
                ...shownReviews.map((r) => _reviewCard(context, r)),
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
          ),
        ),
        _composer(context, c),
      ],
    );
  }

  Widget _header(BuildContext context, Pull p) {
    final c = context.gc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: c.panel,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Wrap(
            spacing: 7,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CodeChip(p.headLabel),
              Icon(Icons.arrow_forward, size: 14, color: c.muted),
              CodeChip(p.baseRef),
              if (p.isDraft) Pill(text: 'Draft', color: c.muted),
              if (!p.mergeable)
                Pill(
                  text: t('merge.conflictShort'),
                  color: c.red,
                  icon: Icons.warning_amber_outlined,
                ),
              if (_ciStatus != null && _ciStatus!.hasAny)
                CiStatusPill(state: _ciStatus!.effectiveState),
              Text(
                timeAgo(p.createdAt),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            NetAvatar(login: p.userLogin, url: p.userAvatar, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t('detail.prMergeRequest', {
                  'user': p.userLogin,
                  'base': p.baseRef,
                }),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ),
          ],
        ),
        if (p.labels.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ...p.labels.map((l) => LabelChip(label: l)),
                if (p.milestoneTitle.isNotEmpty)
                  Pill(text: p.milestoneTitle, color: c.orange, icon: Icons.flag_outlined),
              ],
            ),
          ),
      ],
    );
  }
}

class _PrFilesTab extends ConsumerStatefulWidget {
  const _PrFilesTab({
    required this.owner,
    required this.name,
    required this.number,
    required this.header,
    required this.reviewComments,
    this.onAddComment,
  });

  final String owner;
  final String name;
  final int number;
  final Widget header;
  final List<ReviewComment> reviewComments;
  final void Function(DiffFile file, DiffLine line)? onAddComment;

  @override
  ConsumerState<_PrFilesTab> createState() => _PrFilesTabState();
}

class _PrFilesTabState extends ConsumerState<_PrFilesTab> {
  DiffDoc? _doc;
  bool _loading = true;
  bool _unsupported = false;
  String? _error;
  bool _splitView = false;
  bool _ignoreWhitespace = false;
  String _pathFilter = '';
  final TextEditingController _filterCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  Future<void> _jumpToFile(List<DiffFile> files) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final c = ctx.gc;
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: Text(
                    t('detail.jumpToFile'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.text),
                  ),
                ),
                Divider(height: 1, color: c.border),
                Expanded(
                  child: ListView(
                    children: [
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.list, size: 16, color: c.muted),
                        title: Text(t('detail.allFiles'), style: const TextStyle(fontSize: 13)),
                        onTap: () => Navigator.pop(ctx, ''),
                      ),
                      for (final f in files)
                        ListTile(
                          dense: true,
                          leading: Icon(Icons.insert_drive_file_outlined, size: 16, color: c.muted),
                          title: Text(
                            f.path,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                          ),
                          subtitle: Text(
                            '+${f.additions} −${f.deletions}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () => Navigator.pop(ctx, f.path),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _pathFilter = picked;
      _filterCtrl.text = picked;
    });
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      _unsupported = false;
    });
    final s = ref.read(sessionProvider);
    if (refresh) s.cache.clear();
    try {
      final diff = await s.api.pullDiff(
        widget.owner,
        widget.name,
        widget.number,
      );
      if (!mounted) return;
      setState(() {
        _doc = parseUnifiedDiff(diff);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _unsupported = e is ApiException && e.unsupported;
        _error = e is ApiException ? e.message : '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final s = ref.watch(sessionProvider);
    final doc = _doc;
    final sum = doc == null ? null : summarizeDiff(doc.files);
    final fileKey = s.prFileKey(widget.owner, widget.name, widget.number);
    final filtered = doc == null
        ? null
        : (_pathFilter.trim().isEmpty
            ? doc
            : DiffDoc(
                files: doc.files
                    .where((f) => f.path
                        .toLowerCase()
                        .contains(_pathFilter.trim().toLowerCase()))
                    .toList(),
                truncated: doc.truncated,
              ));
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final viewed = s.viewedPrFiles(fileKey);
        return RefreshIndicator(
          onRefresh: () => _load(refresh: true),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              widget.header,
              const SizedBox(height: 12),
              if (_loading)
                const SkeletonView(rows: 2)
              else if (_error != null)
                _unsupported
                    ? InfoNote(
                        t('detail.prDiffUnsupported', {'error': _error!}),
                      )
                    : ErrorView(message: _error!, onRetry: () => _load())
              else if (doc != null) ...[
                if (sum != null && doc.files.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2, left: 2),
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                        children: [
                          TextSpan(
                            text: t('detail.filesChanged', {'count': sum.files}),
                          ),
                          TextSpan(
                            text: '+${sum.additions}',
                            style: TextStyle(color: c.green, fontWeight: FontWeight.w600),
                          ),
                          const TextSpan(text: ' '),
                          TextSpan(
                            text: '−${sum.deletions}',
                            style: TextStyle(color: c.red, fontWeight: FontWeight.w600),
                          ),
                          TextSpan(
                            text: t('detail.viewedCount', {
                              'viewed': viewed.length,
                              'total': sum.files,
                            }),
                            style: TextStyle(color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextField(
                    key: const ValueKey('diff-path-filter'),
                    controller: _filterCtrl,
                    onChanged: (v) => setState(() => _pathFilter = v),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: t('detail.filterFilesHint'),
                      prefixIcon: const Icon(Icons.filter_list, size: 18),
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (doc.files.length > 1)
                        ActionChip(
                          key: const ValueKey('diff-jump-file'),
                          avatar: const Icon(Icons.alt_route, size: 15),
                          label: Text(t('detail.jumpToFile')),
                          onPressed: () => _jumpToFile(doc.files),
                        ),
                      FilterChip(
                        key: const ValueKey('diff-split-toggle'),
                        label: Text(t('detail.splitView')),
                        selected: _splitView,
                        onSelected: (v) => setState(() => _splitView = v),
                      ),
                      FilterChip(
                        key: const ValueKey('diff-ignore-ws-toggle'),
                        label: Text(t('detail.ignoreWhitespace')),
                        selected: _ignoreWhitespace,
                        onSelected: (v) => setState(() => _ignoreWhitespace = v),
                      ),
                    ],
                  ),
                ),
                if (filtered != null && filtered.files.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      t('detail.noMatchingFiles'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                  )
                else
                  DiffView(
                    doc: filtered ?? doc,
                    viewedPaths: viewed,
                    onToggleViewed: (path, _) => s.togglePrFileViewed(fileKey, path),
                    reviewComments: widget.reviewComments,
                    onAddComment: widget.onAddComment,
                    splitView: _splitView,
                    ignoreWhitespace: _ignoreWhitespace,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
