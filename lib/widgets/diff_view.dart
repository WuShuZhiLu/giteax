import 'package:flutter/material.dart';

import '../core/diff.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/theme.dart';

const double _kDiffRowHeight = 20.0;
const double _kDiffBlockMaxHeight = 360.0;
const double _kReviewCommentSlot = 62.0;

/// 行内评审评论的定位：新增/上下文行按新行号匹配，删除行按旧行号匹配。
bool reviewCommentMatchesLine(ReviewComment c, DiffLine l) {
  if (l.type == '-') {
    return c.newPosition == 0 && c.oldPosition > 0 && c.oldPosition == l.oldNo;
  }
  if (l.type == '\\') return false;
  return c.newPosition > 0 && c.newPosition == l.newNo;
}

class DiffView extends StatelessWidget {
  const DiffView({
    super.key,
    required this.doc,
    this.viewedPaths,
    this.onToggleViewed,
    this.reviewComments = const [],
    this.onAddComment,
    this.splitView = false,
    this.ignoreWhitespace = false,
  });

  final DiffDoc doc;
  final Set<String>? viewedPaths;
  final void Function(String path, bool viewed)? onToggleViewed;

  /// 已有的行内评审评论（按 path + 行号挂到对应行下方）。
  final List<ReviewComment> reviewComments;

  /// 点击某行右侧的评论按钮时触发，用于新增行内评论。
  final void Function(DiffFile file, DiffLine line)? onAddComment;

  /// 并排视图（左右分栏，客户端由 unified diff 重建）。
  final bool splitView;

  /// 忽略纯空白变更：过滤仅空白差异的 hunk（客户端过滤）。
  final bool ignoreWhitespace;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    if (doc.files.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.border),
        ),
        child: Text(
          t('widgets.diff.empty'),
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
      );
    }
    final children = <Widget>[];
    for (final f in doc.files) {
      final comments = reviewComments
          .where((rc) => rc.path == f.path || rc.path == '/${f.path}')
          .toList();
      children.add(_DiffFileBlock(
        key: ValueKey('diff-${f.path}'),
        file: f,
        viewed: viewedPaths?.contains(f.path) ?? false,
        onToggleViewed: onToggleViewed == null
            ? null
            : () => onToggleViewed!(f.path, !(viewedPaths?.contains(f.path) ?? false)),
        comments: comments,
        onAddComment: onAddComment,
        splitView: splitView,
        ignoreWhitespace: ignoreWhitespace,
      ));
    }
    if (doc.truncated) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            t('widgets.diff.truncated'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: c.faint),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _DiffRow {
  _DiffRow({
    this.header,
    this.line,
    this.comments = const [],
    this.splitLeft,
    this.splitRight,
  });

  final String? header;
  final DiffLine? line;
  final List<ReviewComment> comments;

  /// 并排视图的一行：左右各一个单元（允许为空）。
  final _SplitCell? splitLeft;
  final _SplitCell? splitRight;

  double get height {
    if (header != null) return _kDiffRowHeight;
    final base = (line != null || splitLeft != null || splitRight != null)
        ? _kDiffRowHeight
        : 0.0;
    return base + comments.length * _kReviewCommentSlot;
  }
}

class _SplitCell {
  const _SplitCell(this.line, {this.isRight = false});
  final DiffLine? line;
  final bool isRight;
}

class _DiffFileBlock extends StatefulWidget {
  const _DiffFileBlock({
    super.key,
    required this.file,
    required this.viewed,
    this.onToggleViewed,
    this.comments = const [],
    this.onAddComment,
    this.splitView = false,
    this.ignoreWhitespace = false,
  });

  final DiffFile file;
  final bool viewed;
  final VoidCallback? onToggleViewed;
  final List<ReviewComment> comments;
  final void Function(DiffFile file, DiffLine line)? onAddComment;
  final bool splitView;
  final bool ignoreWhitespace;

  @override
  State<_DiffFileBlock> createState() => _DiffFileBlockState();
}

class _DiffFileBlockState extends State<_DiffFileBlock> {
  late bool _open = !widget.viewed;

  Widget _tag(BuildContext context, String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  bool _hunkIsWhitespaceOnly(DiffHunk h) {
    final removed = h.lines
        .where((l) => l.type == '-')
        .map((l) => l.text.replaceAll(RegExp(r'\s+'), ''))
        .join();
    final added = h.lines
        .where((l) => l.type == '+')
        .map((l) => l.text.replaceAll(RegExp(r'\s+'), ''))
        .join();
    return removed == added;
  }

  List<_DiffRow> _rows(DiffFile f) {
    final out = <_DiffRow>[];
    final attached = <int>{};
    for (final h in f.hunks) {
      if (widget.ignoreWhitespace && _hunkIsWhitespaceOnly(h)) continue;
      out.add(_DiffRow(header: h.header));
      for (final l in h.lines) {
        final mine = widget.comments
            .where((c) => !attached.contains(c.id) && reviewCommentMatchesLine(c, l))
            .toList();
        for (final c in mine) {
          attached.add(c.id);
        }
        if (widget.splitView && l.type != '\\') {
          final left = l.type == '+'
              ? const _SplitCell(null)
              : _SplitCell(l);
          final right = l.type == '-'
              ? const _SplitCell(null, isRight: true)
              : _SplitCell(l, isRight: true);
          out.add(_DiffRow(
            line: l,
            comments: mine,
            splitLeft: left,
            splitRight: right,
          ));
        } else {
          out.add(_DiffRow(line: l, comments: mine));
        }
      }
    }
    // 位置已过期 / 无法定位的评论单独附在文件块末尾。
    final rest = widget.comments.where((c) => !attached.contains(c.id)).toList();
    if (rest.isNotEmpty) {
      out.add(_DiffRow(comments: rest));
    }
    return out;
  }

  Widget _commentCard(BuildContext context, ReviewComment rc) {
    final c = context.gc;
    final pos = rc.newPosition > 0 ? rc.newPosition : rc.oldPosition;
    return Container(
      height: _kReviewCommentSlot - 4,
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.inset,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                rc.resolved ? Icons.check_circle_outline : Icons.rate_review_outlined,
                size: 12,
                color: rc.resolved ? c.green : c.accent,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  rc.userLogin,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${rc.path}:$pos',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'monospace', fontSize: 10, color: c.muted),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Text(
              rc.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, height: 1.35, color: c.text),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lineRow(
    BuildContext context,
    DiffFile f,
    DiffLine l,
    GiteaxColors c,
    TextStyle mono,
  ) {
    final add = l.type == '+';
    final del = l.type == '-';
    final bg = add ? c.addBg : (del ? c.delBg : null);
    final signColor = add ? c.green : (del ? c.red : c.muted);
    return Container(
      height: _kDiffRowHeight,
      color: bg,
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              l.oldNo?.toString() ?? '',
              textAlign: TextAlign.right,
              style: mono.copyWith(fontSize: 10.5, color: c.faint),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 34,
            child: Text(
              l.newNo?.toString() ?? '',
              textAlign: TextAlign.right,
              style: mono.copyWith(fontSize: 10.5, color: c.faint),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 14,
            child: Text(
              l.type == ' ' ? ' ' : l.type,
              textAlign: TextAlign.center,
              style: mono.copyWith(
                color: signColor,
                fontWeight: add || del ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              l.text.isEmpty ? ' ' : l.text,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: mono,
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }

  Widget _splitRow(
    BuildContext context,
    DiffFile f,
    _DiffRow row,
    GiteaxColors c,
    TextStyle mono,
  ) {
    Widget cell(_SplitCell? s) {
      if (s == null || s.line == null) {
        return Expanded(
          child: Container(height: _kDiffRowHeight, color: c.inset),
        );
      }
      return Expanded(child: _lineRow(context, f, s.line!, c, mono));
    }

    return SizedBox(
      height: _kDiffRowHeight,
      child: Row(
        children: [
          cell(row.splitLeft),
          Container(width: 1, color: c.border),
          cell(row.splitRight),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.file;
    final c = context.gc;
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 11.5,
      height: 1.55,
      color: c.text,
    );
    var maxLen = f.path.length + 10;
    for (final h in f.hunks) {
      if (h.header.length > maxLen) maxLen = h.header.length;
      for (final l in h.lines) {
        if (l.text.length > maxLen) maxLen = l.text.length;
      }
    }
    final rows = _open ? _rows(f) : const <_DiffRow>[];

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: c.panel,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: c.inset,
            child: InkWell(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                child: Row(
                  children: [
                    if (widget.onToggleViewed != null) ...[
                      InkWell(
                        onTap: () {
                          final nextOpen = widget.viewed;
                          widget.onToggleViewed!();
                          setState(() => _open = nextOpen);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            widget.viewed
                                ? Icons.check_box
                                : Icons.check_box_outline_blank,
                            size: 17,
                            color: widget.viewed ? c.green : c.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                    Icon(
                      _open ? Icons.expand_more : Icons.chevron_right,
                      size: 16,
                      color: c.muted,
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.insert_drive_file_outlined, size: 14, color: c.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        f.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: widget.viewed ? c.muted : c.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (f.isNew) _tag(context, t('widgets.diff.added'), c.green),
                    if (f.isDeleted) _tag(context, t('widgets.diff.deleted'), c.red),
                    if (widget.comments.isNotEmpty) ...[
                      const SizedBox(width: 2),
                      Icon(Icons.mode_comment_outlined, size: 12, color: c.muted),
                      const SizedBox(width: 2),
                      Text(
                        '${widget.comments.length}',
                        style: TextStyle(fontSize: 10.5, color: c.muted),
                      ),
                    ],
                    const SizedBox(width: 4),
                    Text('+${f.additions}',
                        style: TextStyle(fontSize: 11, color: c.green, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 5),
                    Text('−${f.deletions}',
                        style: TextStyle(fontSize: 11, color: c.red, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
          if (_open)
            if (f.isBinary)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(t('widgets.diff.binary'), style: TextStyle(fontSize: 12, color: c.muted)),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final minWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
                  final extra = widget.onAddComment != null && !widget.splitView ? 32.0 : 0.0;
                  final wanted = 104 + maxLen * 7.4 + extra;
                  final contentWidth = wanted > minWidth ? wanted : minWidth;
                  final totalHeight = rows.fold<double>(0, (n, r) => n + r.height);
                  final bodyHeight = (totalHeight + 8).clamp(0.0, _kDiffBlockMaxHeight);

                  return SizedBox(
                    height: bodyHeight,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SizedBox(
                        width: contentWidth,
                        child: ListView.builder(
                          itemCount: rows.length,
                          itemExtentBuilder: (i, _) => rows[i].height,
                          itemBuilder: (context, i) {
                            final row = rows[i];
                            if (row.header != null) {
                              return Container(
                                height: _kDiffRowHeight,
                                padding: const EdgeInsets.symmetric(horizontal: 11),
                                decoration: BoxDecoration(
                                  color: c.accent.withValues(alpha: 0.1),
                                  border: Border(
                                    top: BorderSide(color: c.border),
                                    bottom: BorderSide(color: c.border),
                                  ),
                                ),
                                child: Text(
                                  row.header!,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: c.muted,
                                  ),
                                ),
                              );
                            }
                            final l = row.line;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (l != null)
                                  SizedBox(
                                    height: _kDiffRowHeight,
                                    child: widget.splitView
                                        ? _splitRow(context, f, row, c, mono)
                                        : Stack(
                                            children: [
                                              Positioned.fill(
                                                child: _lineRow(context, f, l, c, mono),
                                              ),
                                              if (widget.onAddComment != null)
                                                Positioned(
                                                  right: 0,
                                                  top: 0,
                                                  bottom: 0,
                                                  width: 30,
                                                  child: InkWell(
                                                    key: ValueKey(
                                                      'diff-comment-${f.path}-${l.type == '-' ? 'old' : 'new'}-${l.type == '-' ? l.oldNo : l.newNo}',
                                                    ),
                                                    onTap: () =>
                                                        widget.onAddComment!(f, l),
                                                    child: Icon(
                                                      Icons.add_comment_outlined,
                                                      size: 13,
                                                      color: c.muted,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                  ),
                                for (final rc in row.comments)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    child: _commentCard(context, rc),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }
}
