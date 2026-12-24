import 'package:flutter/material.dart';

import '../core/highlighter.dart';
import '../core/theme.dart';

/// 代码行高（fontSize 12 × height 1.55），与 ListView.builder 的 itemExtent 一致。
const double kCodeLineHeight = 18.6;

class CodeView extends StatelessWidget {
  const CodeView({
    super.key,
    required this.code,
    required this.ext,
    this.title,
    this.maxLines = 4000,
    this.onRefresh,
  });

  final String code;
  final String ext;
  final String? title;
  final int maxLines;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final normalized = code.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final rawLines = normalized.split('\n');
    final truncated = rawLines.length > maxLines;
    final src = truncated ? rawLines.sublist(0, maxLines).join('\n') : normalized;
    final lines = highlightLines(src, ext, c);
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12,
      height: 1.55,
      color: c.text,
    );
    final gutterStyle = mono.copyWith(color: c.faint, fontSize: 11);

    var maxLen = 0;
    for (final line in rawLines.take(lines.length)) {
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
          itemCount: lines.length,
          itemExtent: kCodeLineHeight,
          padding: const EdgeInsets.symmetric(vertical: 8),
          physics: const AlwaysScrollableScrollPhysics(),
          itemBuilder: (context, i) => SizedBox(
            width: contentWidth,
            height: kCodeLineHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 38,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      '${i + 1}',
                      textAlign: TextAlign.right,
                      style: gutterStyle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: lines[i].isEmpty
                          ? const [TextSpan(text: ' ')]
                          : lines[i],
                    ),
                    style: mono,
                    softWrap: false,
                  ),
                ),
              ],
            ),
          ),
        );

        final body = SelectionArea(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: contentWidth,
              height: bounded ? double.infinity : contentHeight.clamp(0.0, 720.0),
              child: onRefresh != null
                  ? RefreshIndicator(onRefresh: onRefresh!, child: list)
                  : list,
            ),
          ),
        );

        final header = title == null
            ? null
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        title!,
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
                      '${lines.length} 行',
                      style: TextStyle(fontSize: 11, color: c.faint),
                    ),
                  ],
                ),
              );

        final note = truncated
            ? Container(
                padding: const EdgeInsets.all(10),
                alignment: Alignment.center,
                child: Text(
                  '文件过大，仅显示前 $maxLines 行',
                  style: TextStyle(fontSize: 12, color: c.faint),
                ),
              )
            : null;

        final children = <Widget>[
          ?header,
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
