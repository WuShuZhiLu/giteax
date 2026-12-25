import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/browser.dart';
import '../core/capabilities.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';
import 'commit_page.dart';

/// 文件逐行归属（Blame）：按提交分段展示作者、提交与行文本。
/// 服务端不支持 blame 接口时降级为浏览器打开。
class BlamePage extends ConsumerStatefulWidget {
  const BlamePage({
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
  ConsumerState<BlamePage> createState() => _BlamePageState();
}

class _BlamePageState extends ConsumerState<BlamePage> {
  List<BlameLine>? _lines;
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
    if (!s.capabilities.supports(Cap.blame)) {
      setState(() {
        _loading = false;
        _unsupported = true;
      });
      return;
    }
    try {
      final lines = await s.api.blame(
        widget.owner,
        widget.name,
        ref: widget.ref ?? '',
        path: widget.path,
      );
      if (!mounted) return;
      setState(() {
        _lines = lines;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.unsupported) s.capabilities.markUnsupported(Cap.blame);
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
    final refName = (widget.ref == null || widget.ref!.isEmpty)
        ? 'HEAD'
        : widget.ref!;
    final p = widget.path.split('/').map(Uri.encodeComponent).join('/');
    return '${s.server}/${widget.owner}/${widget.name}/blame/${Uri.encodeComponent(refName)}/$p';
  }

  Future<void> _openBrowser() async {
    final url = _webUrl;
    final ok = await openInBrowser(url);
    if (!ok && mounted) {
      showToast(context, t('widgets.markdown.linkCopied', {'url': url}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final lines = _lines;
    Widget body;
    if (_loading && lines == null) {
      body = const SkeletonView(rows: 4);
    } else if (_unsupported) {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InfoNote(t('blame.unsupported')),
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: _openBrowser,
              icon: const Icon(Icons.open_in_browser, size: 16),
              label: Text(t('blame.openInBrowser')),
            ),
          ),
        ],
      );
    } else if (_error != null && lines == null) {
      body = ErrorView(message: _error!, onRetry: _load);
    } else if (lines == null || lines.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(t('blame.empty'), style: TextStyle(fontSize: 13, color: c.muted)),
        ),
      );
    } else {
      body = _blameList(context, c, lines);
    }
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('blame.title'),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text),
            ),
            Text(
              widget.path,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: c.muted),
            ),
          ],
        ),
      ),
      body: body,
    );
  }

  Widget _blameList(BuildContext context, GiteaxColors c, List<BlameLine> lines) {
    // 把连续同一提交的行合并为一段：段头（提交信息）+ 行列表。
    final rows = <_BlameRow>[];
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      final newBlock = i == 0 || lines[i - 1].sha != l.sha;
      if (newBlock) rows.add(_BlameRow(header: l));
      rows.add(_BlameRow(line: l, lineNo: i + 1));
    }
    var maxLen = 0;
    for (final l in lines) {
      if (l.text.length > maxLen) maxLen = l.text.length;
    }
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 11.5,
      height: 1.55,
      color: c.text,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final minWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
        final wanted = 46 + maxLen * 7.2 + 20;
        final contentWidth = wanted > minWidth ? wanted : minWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: contentWidth,
            height: constraints.maxHeight,
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: rows.length,
              itemExtentBuilder: (i, _) => rows[i].header != null ? 38.0 : 19.0,
              itemBuilder: (context, i) {
                final row = rows[i];
                final h = row.header;
                if (h != null) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: h.sha.isEmpty
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CommitPage(
                                  owner: widget.owner,
                                  name: widget.name,
                                  sha: h.sha,
                                ),
                              ),
                            ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: c.inset,
                        border: Border(
                          top: BorderSide(color: c.border),
                          bottom: BorderSide(color: c.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          NetAvatar(login: h.authorDisplay, url: h.authorAvatar, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${h.authorDisplay} · ${timeAgo(h.date)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: c.muted),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            h.shortSha,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: c.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final l = row.line!;
                return SizedBox(
                  height: 19,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 42,
                        child: Text(
                          '${row.lineNo}',
                          textAlign: TextAlign.right,
                          style: mono.copyWith(fontSize: 10.5, color: c.faint),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l.text.isEmpty ? ' ' : l.text,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: mono,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _BlameRow {
  const _BlameRow({this.header, this.line, this.lineNo = 0});

  final BlameLine? header;
  final BlameLine? line;
  final int lineNo;
}
