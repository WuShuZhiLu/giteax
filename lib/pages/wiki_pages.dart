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
import '../widgets/common.dart';
import '../widgets/markdown_view.dart';

/// Wiki 页面列表（只读）；接口不支持时降级到浏览器。
class WikiPagesPage extends ConsumerStatefulWidget {
  const WikiPagesPage({super.key, required this.owner, required this.name});

  final String owner;
  final String name;

  @override
  ConsumerState<WikiPagesPage> createState() => _WikiPagesPageState();
}

class _WikiPagesPageState extends ConsumerState<WikiPagesPage> {
  List<WikiPage>? _pages;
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
    if (!s.capabilities.supports(Cap.wiki)) {
      setState(() {
        _loading = false;
        _unsupported = true;
      });
      return;
    }
    try {
      final pages = await s.api.wikiPages(widget.owner, widget.name);
      if (!mounted) return;
      setState(() {
        _pages = pages;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.unsupported) s.capabilities.markUnsupported(Cap.wiki);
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

  String get _wikiHome {
    final s = ref.read(sessionProvider);
    return '${s.server}/${widget.owner}/${widget.name}/wiki';
  }

  Future<void> _openBrowser([String? url]) async {
    final target = url ?? _wikiHome;
    final ok = await openInBrowser(target);
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: target));
      if (mounted) {
        showToast(context, t('widgets.markdown.linkCopied', {'url': target}));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final pages = _pages;
    Widget body;
    if (_loading && pages == null && !_unsupported) {
      body = const SkeletonView(rows: 3);
    } else if (_unsupported) {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InfoNote(t('wiki.unsupported')),
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: _openBrowser,
              icon: const Icon(Icons.open_in_browser, size: 16),
              label: Text(t('wiki.openInBrowser')),
            ),
          ),
        ],
      );
    } else if (_error != null && pages == null) {
      body = ErrorView(message: _error!, onRetry: _load);
    } else if (pages == null || pages.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 60),
            EmptyView(icon: Icons.menu_book_outlined, text: t('wiki.empty')),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            for (final p in pages)
              CardBox(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => WikiPageView(
                      owner: widget.owner,
                      name: widget.name,
                      page: p,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.article_outlined, size: 17, color: c.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        p.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 16, color: c.faint),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(t('wiki.title')),
        actions: [
          IconButton(
            tooltip: t('wiki.openInBrowser'),
            onPressed: _openBrowser,
            icon: Icon(Icons.open_in_browser, size: 19, color: c.muted),
          ),
        ],
      ),
      body: body,
    );
  }
}

/// 单个 Wiki 页面（只读 Markdown 渲染）。
class WikiPageView extends ConsumerStatefulWidget {
  const WikiPageView({
    super.key,
    required this.owner,
    required this.name,
    required this.page,
  });

  final String owner;
  final String name;
  final WikiPage page;

  @override
  ConsumerState<WikiPageView> createState() => _WikiPageViewState();
}

class _WikiPageViewState extends ConsumerState<WikiPageView> {
  String? _content;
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
    if (!s.capabilities.supports(Cap.wiki)) {
      setState(() {
        _loading = false;
        _unsupported = true;
      });
      return;
    }
    try {
      final text = await s.api.wikiPageContent(
        widget.owner,
        widget.name,
        widget.page.name,
      );
      if (!mounted) return;
      setState(() {
        _content = text;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.unsupported) s.capabilities.markUnsupported(Cap.wiki);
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
    final p = widget.page.name.split('/').map(Uri.encodeComponent).join('/');
    return '${s.server}/${widget.owner}/${widget.name}/wiki/$p';
  }

  Future<void> _openBrowser() async {
    final url = _webUrl;
    final ok = await openInBrowser(url);
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) showToast(context, t('widgets.markdown.linkCopied', {'url': url}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final s = ref.watch(sessionProvider);
    final content = _content;
    Widget body;
    if (_loading && content == null) {
      body = const SkeletonView(rows: 4);
    } else if (_unsupported) {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InfoNote(t('wiki.pageUnsupported')),
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: _openBrowser,
              icon: const Icon(Icons.open_in_browser, size: 16),
              label: Text(t('wiki.openInBrowser')),
            ),
          ),
        ],
      );
    } else if (_error != null && content == null) {
      body = ErrorView(message: _error!, onRetry: _load);
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          CardBox(
            padding: const EdgeInsets.all(12),
            child: content == null || content.trim().isEmpty
                ? Text(t('wiki.noContent'), style: TextStyle(fontSize: 12, color: c.faint))
                : MarkdownView(
                    data: content,
                    linkContext: LinkContext(
                      server: s.server,
                      owner: widget.owner,
                      repo: widget.name,
                    ),
                  ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.page.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: t('wiki.openInBrowser'),
            onPressed: _openBrowser,
            icon: Icon(Icons.open_in_browser, size: 19, color: c.muted),
          ),
        ],
      ),
      body: body,
    );
  }
}
