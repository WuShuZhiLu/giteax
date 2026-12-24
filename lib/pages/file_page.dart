import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/api.dart';
import '../core/links.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/code_view.dart';
import '../widgets/common.dart';
import '../widgets/image_viewer.dart';
import '../widgets/markdown_view.dart';
import 'blame_page.dart';
import 'file_history_page.dart';

class FilePage extends ConsumerStatefulWidget {
  const FilePage({
    super.key,
    required this.owner,
    required this.name,
    required this.path,
    this.ref,
  });

  final String owner;
  final String name;
  final String path;
  final String? ref;

  @override
  ConsumerState<FilePage> createState() => _FilePageState();
}

class _FilePageState extends ConsumerState<FilePage> {
  FileData? _file;
  bool _loading = true;
  String? _error;
  String _latestSha = '';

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
    try {
      final f = await s.api.file(
        widget.owner,
        widget.name,
        widget.path,
        ref: widget.ref,
      );
      if (!mounted) return;
      setState(() {
        _file = f;
        _loading = false;
      });
      // 解析当前 ref 的最新提交，用于生成 commit 级永久链接（失败不影响文件展示）。
      try {
        final commits = await s.api.commits(
          widget.owner,
          widget.name,
          ref: widget.ref,
          limit: 1,
        );
        if (mounted && commits.isNotEmpty) {
          setState(() => _latestSha = commits.first.sha);
        }
      } catch (_) {}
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
    final f = _file;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.path.split('/').last,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text),
            ),
            Text(
              '${widget.name} / ${widget.path}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: c.muted),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('file-more'),
            tooltip: t('file.more'),
            onSelected: (v) {
              if (v == 'blame') _openBlame();
              if (v == 'history') _openHistory();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'blame',
                child: Row(
                  children: [
                    Icon(Icons.blur_on, size: 18, color: c.muted),
                    const SizedBox(width: 10),
                    Text(t('file.blame')),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'history',
                child: Row(
                  children: [
                    Icon(Icons.history, size: 18, color: c.muted),
                    const SizedBox(width: 10),
                    Text(t('file.history')),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _loading
          ? const SkeletonView(rows: 4)
          : (_error != null
              ? ErrorView(message: _error!, onRetry: () => _load())
              : RefreshIndicator(
                  onRefresh: () => _load(refresh: true),
                  child: _body(context, c, f!),
                )),
    );
  }

  void _openBlame() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlamePage(
          owner: widget.owner,
          name: widget.name,
          path: widget.path,
          ref: widget.ref,
        ),
      ),
    );
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FileHistoryPage(
          owner: widget.owner,
          name: widget.name,
          path: widget.path,
          ref: widget.ref,
        ),
      ),
    );
  }

  String _permalinkBase() {
    final s = ref.read(sessionProvider);
    final p = widget.path.split('/').map(Uri.encodeComponent).join('/');
    if (_latestSha.isNotEmpty) {
      return '${s.server}/${widget.owner}/${widget.name}/src/commit/$_latestSha/$p';
    }
    final r = widget.ref ?? 'HEAD';
    return '${s.server}/${widget.owner}/${widget.name}/src/branch/${Uri.encodeComponent(r)}/$p';
  }

  Widget _imageSpinner() => const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );

  Widget _imageError(GiteaxColors c) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          t('detail.imageLoadFailed'),
          style: TextStyle(fontSize: 13, color: c.muted),
        ),
      );

  Widget _body(BuildContext context, GiteaxColors c, FileData f) {
    final meta = Text(
      '${f.isMarkdown ? 'Markdown' : (f.isImage ? f.ext.toUpperCase() : langLabel(f.ext))} · ${f.isImage || f.isBinary ? formatBytes(f.size) : t('detail.lineCount', {'count': f.lineCount})}',
      style: TextStyle(fontSize: 11.5, color: c.muted),
    );

    if (f.isImage) {
      final s = ref.read(sessionProvider);
      final url = s.api.rawUrl(widget.owner, widget.name, widget.path, ref: widget.ref);
      final headers = s.authHeaders;
      final isSvg = widget.path.toLowerCase().endsWith('.svg');
      final Widget img;
      if (f.bytes != null) {
        img = isSvg
            ? SvgPicture.memory(
                f.bytes!,
                fit: BoxFit.contain,
                placeholderBuilder: (_) => _imageSpinner(),
                errorBuilder: (_, _, _) => _imageError(c),
              )
            : Image.memory(
                f.bytes!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => _imageError(c),
              );
      } else {
        img = isSvg
            ? SvgPicture.network(
                url,
                headers: headers,
                fit: BoxFit.contain,
                placeholderBuilder: (_) => _imageSpinner(),
                errorBuilder: (_, _, _) => _imageError(c),
              )
            : Image.network(
                url,
                headers: headers,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => _imageError(c),
              );
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          meta,
          const SizedBox(height: 10),
          CardBox(
            padding: const EdgeInsets.all(10),
            child: Center(
              child: GestureDetector(
                onTap: () => showImagePreview(
                  context,
                  url: f.bytes == null ? url : null,
                  bytes: f.bytes,
                  headers: f.bytes == null ? headers : null,
                  alt: widget.path.split('/').last,
                ),
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    img,
                    Container(
                      margin: const EdgeInsets.all(6),
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(Icons.zoom_in, size: 16, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (f.isBinary || !f.hasContent) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          meta,
          const SizedBox(height: 10),
          InfoNote(
            f.size > 0
                ? t('detail.binaryNotSupported', {'size': formatBytes(f.size)})
                : t('detail.emptyOrTooLarge'),
          ),
        ],
      );
    }

    if (f.isMarkdown) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          meta,
          const SizedBox(height: 10),
          CardBox(
            padding: const EdgeInsets.all(12),
            child: MarkdownView(
              data: f.text,
              linkContext: LinkContext(
                server: ref.read(sessionProvider).server,
                owner: widget.owner,
                repo: widget.name,
                ref: widget.ref,
                basePath: widget.path,
              ),
            ),
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          meta,
          const SizedBox(height: 10),
          Expanded(
            child: CodeView(
              code: f.text,
              ext: f.ext,
              title: widget.path,
              onRefresh: () => _load(refresh: true),
              permalinkBase: _permalinkBase(),
            ),
          ),
        ],
      ),
    );
  }
}
