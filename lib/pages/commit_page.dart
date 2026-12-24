import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/browser.dart';
import '../core/capabilities.dart';
import '../core/diff.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/ci_status.dart';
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
  bool _diffLoading = false;
  bool _diffUnsupported = false;
  String? _diffError;
  String? _error;
  CombinedStatus? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final s = ref.read(sessionProvider);
    if (refresh) s.cache.clear();
    final api = s.api;
    try {
      final commit = await api.commit(widget.owner, widget.name, widget.sha);
      if (!mounted) return;
      setState(() {
        _commit = commit;
        _loading = false;
      });
      unawaited(_loadStatus(api));
      await _loadDiff(api);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  /// 差异单独加载：失败不影响提交信息展示，并区分「服务器不支持该接口」与
  /// 「网络等其他错误」。
  /// 合并状态单独加载：接口缺失时静默隐藏，不影响提交与差异展示。
  Future<void> _loadStatus(GiteaApi api) async {
    final s = ref.read(sessionProvider);
    if (!s.capabilities.supports(Cap.commitStatus)) return;
    try {
      final st = await api.commitStatus(widget.owner, widget.name, widget.sha);
      if (mounted) setState(() => _status = st);
    } on ApiException catch (e) {
      if (e.unsupported) s.capabilities.markUnsupported(Cap.commitStatus);
    } catch (_) {}
  }

  Future<void> _loadDiff(GiteaApi api) async {
    setState(() {
      _diffLoading = true;
      _diffError = null;
      _diffUnsupported = false;
      _doc = null;
    });
    try {
      final diff = await api.commitDiff(widget.owner, widget.name, widget.sha);
      if (!mounted) return;
      setState(() {
        _doc = parseUnifiedDiff(diff);
        _diffLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _diffLoading = false;
        _diffUnsupported = e is ApiException && e.unsupported;
        _diffError = e is ApiException ? e.message : '$e';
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
          ? const SkeletonView(rows: 3)
          : (_error != null || commit == null
              ? ErrorView(message: _error ?? t('detail.loadFailed'), onRetry: () => _load())
              : _body(context, c, commit)),
    );
  }

  Widget _body(BuildContext context, GiteaxColors c, Commit commit) {
    final doc = _doc;
    final sum = doc == null ? null : summarizeDiff(doc.files);
    final hasDiff = doc != null && doc.files.isNotEmpty;
    final files = hasDiff ? sum!.files : commit.fileCount;
    final additions = hasDiff ? sum!.additions : commit.additions;
    final deletions = hasDiff ? sum!.deletions : commit.deletions;
    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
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
                      TextSpan(
                        text: t('detail.filesChanged', {'count': files}),
                      ),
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
          if (_status != null && _status!.hasAny) ...[
            SectionHeader(
              t('ci.checks'),
              trailing: CiStatusPill(state: _status!.effectiveState),
            ),
            CardBox(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < _status!.statuses.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: c.border),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          CiStatusPill(state: _status!.statuses[i].state, dense: true),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _status!.statuses[i].context,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (_status!.statuses[i].description.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      _status!.statuses[i].description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11.5, color: c.muted),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_status!.statuses[i].targetUrl.isNotEmpty)
                            IconButton(
                              tooltip: t('ci.viewTarget'),
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.open_in_new, size: 16, color: c.muted),
                              onPressed: () =>
                                  openInBrowser(_status!.statuses[i].targetUrl),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (_diffLoading)
            const LoadingView()
          else if (_diffError != null) ...[
            const SizedBox(height: 10),
            if (_diffUnsupported)
              InfoNote(
                t('detail.diffUnsupported', {'error': _diffError!}),
              )
            else ...[
              InfoNote(t('detail.diffLoadFailed', {'error': _diffError!})),
              Center(
                child: TextButton(
                  onPressed: () =>
                      _loadDiff(ref.read(sessionProvider).api),
                  child: Text(t('common.retry')),
                ),
              ),
            ],
          ] else if (hasDiff) ...[
            SectionHeader(t('detail.changedFiles')),
            DiffView(doc: doc),
          ] else
            InfoNote(t('detail.noDiff')),
        ],
      ),
    );
  }
}
