import 'package:flutter/material.dart';

import '../core/diff.dart';
import '../core/theme.dart';

class DiffView extends StatelessWidget {
  const DiffView({super.key, required this.doc});

  final DiffDoc doc;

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
          '没有文件差异（可能是空提交或合并提交）',
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
      );
    }
    final children = <Widget>[];
    for (final f in doc.files) {
      children.add(_DiffFileBlock(key: ValueKey('diff-${f.path}'), file: f));
    }
    if (doc.truncated) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '差异过大，已截断显示',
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

class _DiffFileBlock extends StatefulWidget {
  const _DiffFileBlock({super.key, required this.file});

  final DiffFile file;

  @override
  State<_DiffFileBlock> createState() => _DiffFileBlockState();
}

class _DiffFileBlockState extends State<_DiffFileBlock> {
  bool _open = true;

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
    // Compute a fixed content width so backgrounds span the full row.
    var maxLen = f.path.length + 10;
    for (final h in f.hunks) {
      if (h.header.length > maxLen) maxLen = h.header.length;
      for (final l in h.lines) {
        if (l.text.length > maxLen) maxLen = l.text.length;
      }
    }
    final contentWidth = 104 + maxLen * 7.4;
    final rows = <Widget>[];
    if (_open) {
      for (final h in f.hunks) {
        rows.add(Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: c.accent.withValues(alpha: 0.1),
            border: Border(
              top: BorderSide(color: c.border),
              bottom: BorderSide(color: c.border),
            ),
          ),
          child: Text(
            h.header,
            style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: c.muted),
          ),
        ));
        for (final l in h.lines) {
          final add = l.type == '+';
          final del = l.type == '-';
          final bg = add ? c.addBg : (del ? c.delBg : null);
          final signColor = add ? c.green : (del ? c.red : c.muted);
          rows.add(Container(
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
          ));
        }
      }
    }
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
                          color: c.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (f.isNew) _tag(context, '新增', c.green),
                    if (f.isDeleted) _tag(context, '已删除', c.red),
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
                child: Text('二进制文件，不显示差异', style: TextStyle(fontSize: 12, color: c.muted)),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: SizedBox(
                  width: contentWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: rows,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
