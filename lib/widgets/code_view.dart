import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/highlighter.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import 'common.dart';

/// 代码行高（fontSize 12 × height 1.55），与 ListView.builder 的 itemExtent 一致。
const double kCodeLineHeight = 18.6;

class CodeView extends StatefulWidget {
  const CodeView({
    super.key,
    required this.code,
    required this.ext,
    this.title,
    this.maxLines = 4000,
    this.onRefresh,
    this.permalinkBase,
  });

  final String code;
  final String ext;
  final String? title;
  final int maxLines;
  final Future<void> Function()? onRefresh;

  /// 行号永久链接前缀（不含 `#Lx`）；提供后点击行号复制链接。
  final String? permalinkBase;

  @override
  State<CodeView> createState() => _CodeViewState();
}

class _CodeViewState extends State<CodeView> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  bool _searching = false;
  String _query = '';
  List<int> _matchLines = const [];
  int _matchIndex = 0;

  @override
  void didUpdateWidget(covariant CodeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code || oldWidget.maxLines != widget.maxLines) {
      _matchLines = _findMatches(_query);
      _matchIndex = _matchLines.isEmpty
          ? 0
          : _matchIndex.clamp(0, _matchLines.length - 1);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<String> _displayedRawLines() {
    final normalized = widget.code.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final raw = normalized.split('\n');
    return raw.length > widget.maxLines ? raw.sublist(0, widget.maxLines) : raw;
  }

  List<int> _findMatches(String q) {
    if (q.isEmpty) return const [];
    final needle = q.toLowerCase();
    final raw = _displayedRawLines();
    final out = <int>[];
    for (var i = 0; i < raw.length; i++) {
      if (raw[i].toLowerCase().contains(needle)) out.add(i);
    }
    return out;
  }

  void _onQueryChanged(String v) {
    final matches = _findMatches(v);
    setState(() {
      _query = v;
      _matchLines = matches;
      _matchIndex = 0;
    });
    if (matches.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToLine(matches.first);
      });
    }
  }

  void _stepMatch(int delta) {
    if (_matchLines.isEmpty) return;
    final next = (_matchIndex + delta + _matchLines.length) % _matchLines.length;
    setState(() => _matchIndex = next);
    _scrollToLine(_matchLines[next]);
  }

  void _scrollToLine(int line) {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final target = (8 + line * kCodeLineHeight - pos.viewportDimension * 0.3)
        .clamp(0.0, pos.maxScrollExtent);
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
    );
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _query = '';
        _matchLines = const [];
        _matchIndex = 0;
        _searchCtrl.clear();
        _searchFocus.unfocus();
      }
    });
  }

  Future<void> _copyAll(String src, int lineCount) async {
    await Clipboard.setData(ClipboardData(text: src));
    if (!mounted) return;
    showToast(context, t('widgets.code.copied', {'count': lineCount}));
  }

  Future<void> _copyPermalink(int lineNo) async {
    final base = widget.permalinkBase;
    if (base == null || base.isEmpty) return;
    final link = '$base#L$lineNo';
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    showToast(context, t('widgets.code.permalinkCopied', {'line': lineNo}));
  }

  /// 匹配行用带高亮的纯文本 span 渲染（匹配片段黄底加粗），保证跨语法分词的
  /// 关键字也能完整命中；未匹配的行保留语法高亮。
  List<InlineSpan> _matchSpans(String line, String q, GiteaxColors c) {
    final lower = line.toLowerCase();
    final needle = q.toLowerCase();
    final out = <InlineSpan>[];
    var pos = 0;
    while (needle.isNotEmpty) {
      final idx = lower.indexOf(needle, pos);
      if (idx < 0) break;
      if (idx > pos) out.add(TextSpan(text: line.substring(pos, idx)));
      out.add(TextSpan(
        text: line.substring(idx, idx + needle.length),
        style: TextStyle(
          backgroundColor: c.yellow.withValues(alpha: 0.35),
          color: c.text,
          fontWeight: FontWeight.w700,
        ),
      ));
      pos = idx + needle.length;
    }
    if (pos < line.length) out.add(TextSpan(text: line.substring(pos)));
    if (out.isEmpty) out.add(const TextSpan(text: ' '));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final normalized = widget.code.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final rawLines = normalized.split('\n');
    final truncated = rawLines.length > widget.maxLines;
    final src = truncated ? rawLines.sublist(0, widget.maxLines).join('\n') : normalized;
    final shownRaw = truncated ? rawLines.sublist(0, widget.maxLines) : rawLines;
    final lines = highlightLines(src, widget.ext, c);
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12,
      height: 1.55,
      color: c.text,
    );
    final gutterStyle = mono.copyWith(color: c.faint, fontSize: 11);
    final matchedSet = _query.isEmpty ? const <int>{} : _matchLines.toSet();

    var maxLen = 0;
    for (final line in shownRaw) {
      if (line.length > maxLen) maxLen = line.length;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded = constraints.maxHeight.isFinite;
        final contentHeight = lines.length * kCodeLineHeight + 16;
        final minWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
        final wantedWidth = 38 + maxLen * 7.2 + 16;
        final contentWidth = wantedWidth > minWidth ? wantedWidth : minWidth;

        final list = ListView.builder(
          controller: _scroll,
          itemCount: lines.length,
          itemExtent: kCodeLineHeight,
          padding: const EdgeInsets.symmetric(vertical: 8),
          physics: const AlwaysScrollableScrollPhysics(),
          itemBuilder: (context, i) {
            final isMatch = matchedSet.contains(i);
            final lineNo = i + 1;
            final isCurrent = isMatch &&
                _matchLines.isNotEmpty &&
                _matchLines[_matchIndex] == i;
            return Container(
              width: contentWidth,
              height: kCodeLineHeight,
              color: isCurrent
                  ? c.yellow.withValues(alpha: 0.16)
                  : (isMatch ? c.yellow.withValues(alpha: 0.07) : null),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 38,
                    child: Builder(
                      builder: (context) {
                        final label = Text(
                          '$lineNo',
                          textAlign: TextAlign.right,
                          style: isMatch
                              ? gutterStyle.copyWith(
                                  color: c.yellow,
                                  fontWeight: FontWeight.w700,
                                )
                              : gutterStyle,
                        );
                        if (widget.permalinkBase == null ||
                            widget.permalinkBase!.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: label,
                          );
                        }
                        return GestureDetector(
                          key: ValueKey('code-line-$lineNo'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _copyPermalink(lineNo),
                          child: Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: label,
                          ),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: isMatch
                            ? _matchSpans(shownRaw[i], _query, c)
                            : (lines[i].isEmpty
                                ? const [TextSpan(text: ' ')]
                                : lines[i]),
                      ),
                      style: mono,
                      softWrap: false,
                    ),
                  ),
                ],
              ),
            );
          },
        );

        final body = SelectionArea(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: contentWidth,
              height: bounded ? double.infinity : contentHeight.clamp(0.0, 720.0),
              child: widget.onRefresh != null
                  ? RefreshIndicator(onRefresh: widget.onRefresh!, child: list)
                  : list,
            ),
          ),
        );

        final header = widget.title == null
            ? null
            : Container(
                padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                decoration: BoxDecoration(
                  color: c.inset,
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.insert_drive_file_outlined, size: 14, color: c.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: c.muted,
                        ),
                      ),
                    ),
                    Text(
                      t('widgets.code.lineCount', {'count': lines.length}),
                      style: TextStyle(fontSize: 11, color: c.faint),
                    ),
                    IconButton(
                      tooltip: t('widgets.code.search'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      color: _searching ? c.accent : c.muted,
                      icon: const Icon(Icons.search),
                      onPressed: _toggleSearch,
                    ),
                    IconButton(
                      tooltip: t('widgets.code.copyCode'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      color: c.muted,
                      icon: const Icon(Icons.copy_all_outlined),
                      onPressed: () => _copyAll(src, lines.length),
                    ),
                  ],
                ),
              );

        final searchBar = !_searching
            ? null
            : Container(
                padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
                decoration: BoxDecoration(
                  color: c.inset,
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        focusNode: _searchFocus,
                        autofocus: true,
                        onChanged: _onQueryChanged,
                        style: const TextStyle(fontSize: 12.5),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: t('widgets.code.searchHint'),
                          hintStyle: TextStyle(fontSize: 12.5, color: c.faint),
                        ),
                      ),
                    ),
                    if (_query.isNotEmpty)
                      Text(
                        _matchLines.isEmpty
                            ? '0/0'
                            : '${_matchIndex + 1}/${_matchLines.length}',
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    IconButton(
                      tooltip: t('widgets.code.prevMatch'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      color: _matchLines.isEmpty ? c.faint : c.muted,
                      icon: const Icon(Icons.keyboard_arrow_up),
                      onPressed: _matchLines.isEmpty ? null : () => _stepMatch(-1),
                    ),
                    IconButton(
                      tooltip: t('widgets.code.nextMatch'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      color: _matchLines.isEmpty ? c.faint : c.muted,
                      icon: const Icon(Icons.keyboard_arrow_down),
                      onPressed: _matchLines.isEmpty ? null : () => _stepMatch(1),
                    ),
                    IconButton(
                      tooltip: t('widgets.code.closeSearch'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      color: c.muted,
                      icon: const Icon(Icons.close),
                      onPressed: _toggleSearch,
                    ),
                  ],
                ),
              );

        final note = truncated
            ? Container(
                padding: const EdgeInsets.all(10),
                alignment: Alignment.center,
                child: Text(
                  t('widgets.code.truncated', {'max': widget.maxLines}),
                  style: TextStyle(fontSize: 12, color: c.faint),
                ),
              )
            : null;

        final children = <Widget>[
          ?header,
          ?searchBar,
          if (bounded)
            Expanded(child: body)
          else
            SizedBox(height: contentHeight.clamp(0.0, 720.0), child: body),
          ?note,
        ];

        return Container(
          decoration: BoxDecoration(
            color: c.panel,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
            children: children,
          ),
        );
      },
    );
  }
}
