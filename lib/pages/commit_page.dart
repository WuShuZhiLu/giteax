import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/diff.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';
import '../widgets/diff_view.dart';

class CommitPage extends ConsumerStatefulWidget {
  const CommitPage({
    super.key,
    required this.owner,
    required this.name,
    required this.sha,
  });

  final String owner;
  final String name;
  final String sha;

  @override
  ConsumerState<CommitPage> createState() => _CommitPageState();
}

class _CommitPageState extends ConsumerState<CommitPage> {
  Commit? _commit;
  DiffDoc? _doc;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String> _safeDiff(GiteaApi api) async {
    try {
      return await api.commitDiff(widget.owner, widget.name, widget.sha);
    } catch (_) {
      return '';
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = ref.read(sessionProvider).api;
    try {
      final res = await Future.wait<dynamic>([
        api.commit(widget.owner, widget.name, widget.sha),
        _safeDiff(api),
      ]);
      if (!mounted) return;
      final commit = res[0] as Commit;
      final diff = res[1] as String;
      setState(() {
        _commit = commit;
        _doc = parseUnifiedDiff(diff);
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
    final commit = _commit;
    final short = widget.sha.length > 7 ? widget.sha.substring(0, 7) : widget.sha;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              short,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
            Text(
              '${widget.name} · ${commit?.authorDisplay ?? ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: c.muted),
            ),
          ],
        ),
      ),
      body: _loading
          ? const LoadingView()
          : (_error != null || commit == null
              ? ErrorView(message: _error ?? '加载失败', onRetry: _load)
              : _body(context, c, commit)),
    );
  }

  Widget _body(BuildContext context, GiteaxColors c, Commit commit) {
    final doc = _doc ?? DiffDoc(files: const [], truncated: false);
    final sum = summarizeDiff(doc.files);
    final files = doc.files.isNotEmpty ? sum.files : commit.fileCount;
    final additions = doc.files.isNotEmpty ? sum.additions : commit.additions;
    final deletions = doc.files.isNotEmpty ? sum.deletions : commit.deletions;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  commit.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                if (commit.body.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      commit.body,
                      style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.55),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    NetAvatar(
                      login: commit.authorDisplay,
                      url: commit.authorAvatar,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${commit.authorDisplay} · ${timeAgo(commit.date)}',
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  commit.sha,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: c.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                    children: [
                      TextSpan(text: '$files 个文件变更 · '),
                      TextSpan(
                        text: '+$additions',
                        style: TextStyle(color: c.green, fontWeight: FontWeight.w600),
                      ),
                      const TextSpan(text: ' '),
                      TextSpan(
                        text: '−$deletions',
                        style: TextStyle(color: c.red, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (doc.files.isNotEmpty) ...[
            const SectionHeader('文件变更'),
            DiffView(doc: doc),
          ] else
            const ReadOnlyNote('没有可显示的文件差异'),
          const ReadOnlyNote('只读模式 · v1 不支持评论或操作提交'),
        ],
      ),
    );
  }
}
