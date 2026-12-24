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
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
              : _body(context, c, issue)),
    );
  }

  Widget _body(BuildContext context, GiteaxColors c, Issue issue) {
    final comments = _comments ?? const <Comment>[];
    final timeline = _timeline;
    final commentCount = timeline == null
        ? comments.length
        : timeline.where((e) => e.type == 'comment').length;
    final linkCtx = LinkContext(
      server: ref.read(sessionProvider).server,
      owner: widget.owner,
      repo: widget.name,
    );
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
              ...issue.labels.map((l) => LabelChip(label: l)),
            ],
          ),
          const SizedBox(height: 10),
          CardBox(
            child: issue.body.trim().isEmpty
                ? Text(t('detail.noDescription'), style: TextStyle(fontSize: 12, color: c.faint))
                : MarkdownView(data: issue.body, linkContext: linkCtx),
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
    );
  }
}
