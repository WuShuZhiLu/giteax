import 'package:flutter/material.dart';

import '../core/diff.dart';
import '../core/l10n.dart';
import '../core/theme.dart';

const double _kDiffRowHeight = 20.0;
const double _kDiffBlockMaxHeight = 360.0;

class DiffView extends StatelessWidget {
  const DiffView({
    super.key,
    required this.doc,
    this.viewedPaths,
    this.onToggleViewed,
  });

  final DiffDoc doc;
  final Set<String>? viewedPaths;
  final void Function(String path, bool viewed)? onToggleViewed;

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
      children.add(_DiffFileBlock(
        key: ValueKey('diff-${f.path}'),
        file: f,
        viewed: viewedPaths?.contains(f.path) ?? false,
        onToggleViewed: onToggleViewed == null
            ? null
            : () => onToggleViewed!(f.path, !(viewedPaths?.contains(f.path) ?? false)),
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
  const _DiffRow({this.header, this.line});

  final String? header;
  final DiffLine? line;
}

class _DiffFileBlock extends StatefulWidget {
  const _DiffFileBlock({
    super.key,
    required this.file,
    required this.viewed,
    this.onToggleViewed,
  });

  final DiffFile file;
  final bool viewed;
  final VoidCallback? onToggleViewed;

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

  List<_DiffRow> _rows(DiffFile f) {
    final out = <_DiffRow>[];
    for (final h in f.hunks) {
      out.add(_DiffRow(header: h.header));
      for (final l in h.lines) {
        out.add(_DiffRow(line: l));
      }
    }
    return out;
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
                  final wanted = 104 + maxLen * 7.4;
                  final contentWidth = wanted > minWidth ? wanted : minWidth;
                  final bodyHeight = (rows.length * _kDiffRowHeight + 8)
                      .clamp(0.0, _kDiffBlockMaxHeight);

                  return SizedBox(
                    height: bodyHeight,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SizedBox(
                        width: contentWidth,
                        child: ListView.builder(
                          itemCount: rows.length,
                          itemExtent: _kDiffRowHeight,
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
                            final l = row.line!;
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
                                        fontWeight:
                                            add || del ? FontWeight.w700 : FontWeight.w400,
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
