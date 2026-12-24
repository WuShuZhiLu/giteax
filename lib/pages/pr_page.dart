import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/diff.dart';
import '../core/l10n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/comment_card.dart';
import '../widgets/common.dart';
import '../widgets/diff_view.dart';
import '../widgets/markdown_view.dart';
import '../widgets/paged_list.dart';
import '../widgets/timeline_view.dart';
import 'edit_issue_page.dart';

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
  bool _loading = true;
  bool _busy = false;
  String? _error;
  final TextEditingController _comment = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider).api.createComment(
            widget.owner,
            widget.name,
            widget.number,
            text,
          );
      _comment.clear();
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

  Future<void> _merge() async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('detail.mergePull')),
        content: Text(t('detail.mergeConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('detail.mergePull')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(sessionProvider)
          .api
          .mergePull(widget.owner, widget.name, widget.number);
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
      if (!mounted) return;
      setState(() {
        _pull = pull;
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
    final p = _pull;
    final initial = widget.initialTab == 'files'
        ? 2
        : (widget.initialTab == 'commits' ? 1 : 0);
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
          if (p != null && !p.merged && p.state == 'open')
            IconButton(
              tooltip: t('detail.mergePull'),
              onPressed: _busy ? null : _merge,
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
                          itemBuilder: (context, commit) => CommitRow(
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
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _convTab(BuildContext context, GiteaxColors c, Pull p) {
    final comments = _comments ?? const <Comment>[];
    final timeline = _timeline;
    final linkCtx = LinkContext(
      server: ref.read(sessionProvider).server,
      owner: widget.owner,
      repo: widget.name,
    );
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
                if (timeline != null)
                  TimelineView(events: timeline, linkContext: linkCtx)
                else
                  ...comments.map((cm) => Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: CommentCard(comment: cm, linkContext: linkCtx),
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
              if (p.isDraft)
                Pill(text: 'Draft', color: c.muted),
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
  });

  final String owner;
  final String name;
  final int number;
  final Widget header;

  @override
  ConsumerState<_PrFilesTab> createState() => _PrFilesTabState();
}

class _PrFilesTabState extends ConsumerState<_PrFilesTab> {
  DiffDoc? _doc;
  bool _loading = true;
  bool _unsupported = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
            DiffView(
              doc: doc,
              viewedPaths: viewed,
              onToggleViewed: (path, _) => s.togglePrFileViewed(fileKey, path),
            ),
          ],
        ],
      ),
        );
      },
    );
  }
}
