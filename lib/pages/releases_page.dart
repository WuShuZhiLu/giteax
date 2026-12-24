import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/browser.dart';
import '../core/capabilities.dart';
import '../core/l10n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';
import '../widgets/markdown_view.dart';
import 'commit_page.dart';

/// 仓库发布与标签页：Release 说明、附件与标签列表（仅浏览 / 下载）。
class ReleasesPage extends ConsumerStatefulWidget {
  const ReleasesPage({super.key, required this.owner, required this.name});

  final String owner;
  final String name;

  @override
  ConsumerState<ReleasesPage> createState() => _ReleasesPageState();
}

class _ReleasesPageState extends ConsumerState<ReleasesPage> {
  List<Release>? _releases;
  List<TagEntry> _tags = const [];
  bool _loading = true;
  bool _unsupported = false;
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
      _unsupported = false;
    });
    final s = ref.read(sessionProvider);
    if (!s.capabilities.supports(Cap.releases)) {
      setState(() {
        _loading = false;
        _unsupported = true;
      });
      return;
    }
    try {
      final releases = await s.api.releases(widget.owner, widget.name);
      var tags = const <TagEntry>[];
      try {
        tags = await s.api.tagEntries(widget.owner, widget.name);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _releases = releases;
        _tags = tags;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.unsupported) s.capabilities.markUnsupported(Cap.releases);
      setState(() {
        _loading = false;
        _unsupported = e.unsupported;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  String get _webUrl {
    final s = ref.read(sessionProvider);
    return '${s.server}/${widget.owner}/${widget.name}/releases';
  }

  Future<void> _openBrowser() async {
    final url = _webUrl;
    final ok = await openInBrowser(url);
    if (!ok && mounted) {
      showToast(context, t('widgets.markdown.linkCopied', {'url': url}));
    }
  }

  Future<void> _openAsset(ReleaseAsset asset) async {
    final ok = asset.url.isNotEmpty && await openInBrowser(asset.url);
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: asset.url));
      if (mounted) {
        showToast(context, t('widgets.markdown.linkCopied', {'url': asset.url}));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final releases = _releases;
    final s = ref.watch(sessionProvider);
    Widget body;
    if (_loading && releases == null && !_unsupported) {
      body = const SkeletonView(rows: 3);
    } else if (_unsupported) {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InfoNote(t('releases.unsupported')),
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: _openBrowser,
              icon: const Icon(Icons.open_in_browser, size: 16),
              label: Text(t('releases.openInBrowser')),
            ),
          ),
        ],
      );
    } else if (_error != null && releases == null) {
      body = ErrorView(message: _error!, onRetry: _load);
    } else {
      final linkCtx = LinkContext(
        server: s.server,
        owner: widget.owner,
        repo: widget.name,
      );
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (releases == null || releases.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  t('releases.empty'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: c.faint),
                ),
              )
            else
              ...releases.map((r) => _releaseCard(context, c, r, linkCtx)),
            if (_tags.isNotEmpty) ...[
              SectionHeader(t('releases.tags')),
              CardBox(
                padding: EdgeInsets.zero,
                child: Column(
                  children: withDividers(
                    [
                      for (final t in _tags)
                        ListTile(
                          dense: true,
                          leading: Icon(Icons.sell_outlined, size: 16, color: c.muted),
                          title: Text(
                            t.name,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: t.sha.isEmpty
                              ? null
                              : Text(
                                  t.sha.length > 7 ? t.sha.substring(0, 7) : t.sha,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: c.muted,
                                  ),
                                ),
                          trailing: t.sha.isEmpty
                              ? null
                              : Icon(Icons.chevron_right, size: 16, color: c.faint),
                          onTap: t.sha.isEmpty
                              ? null
                              : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => CommitPage(
                                        owner: widget.owner,
                                        name: widget.name,
                                        sha: t.sha,
                                      ),
                                    ),
                                  ),
                        ),
                    ],
                    c.border,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(t('releases.title')),
        actions: [
          IconButton(
            tooltip: t('releases.openInBrowser'),
            onPressed: _openBrowser,
            icon: Icon(Icons.open_in_browser, size: 19, color: c.muted),
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _releaseCard(
    BuildContext context,
    GiteaxColors c,
    Release r,
    LinkContext linkCtx,
  ) {
    return CardBox(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.displayTitle,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.35),
                ),
              ),
              if (r.draft) Pill(text: t('releases.draft'), color: c.muted),
              if (r.prerelease) ...[
                const SizedBox(width: 4),
                Pill(text: t('releases.prerelease'), color: c.orange),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 7,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CodeChip(r.tagName),
              if (r.authorLogin.isNotEmpty)
                Text(r.authorLogin, style: TextStyle(fontSize: 11.5, color: c.muted)),
              Text(
                timeAgo(r.publishedAt ?? r.createdAt),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          ),
          if (r.body.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: MarkdownView(data: r.body, linkContext: linkCtx),
            ),
          if (r.assets.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                t('releases.assets'),
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.muted),
              ),
            ),
            const SizedBox(height: 4),
            ...r.assets.map((a) => InkWell(
                  key: ValueKey('release-asset-${a.id}'),
                  onTap: () => _openAsset(a),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(Icons.attach_file, size: 15, color: c.muted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${formatBytes(a.size)} · ${t('releases.downloadCount', {'count': a.downloadCount})}',
                                style: TextStyle(fontSize: 11, color: c.muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.download_outlined, size: 18, color: c.accent),
                      ],
                    ),
                  ),
                )),
          ],
        ],
      ),
    );
  }
}
