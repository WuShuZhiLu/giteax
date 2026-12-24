import 'package:flutter/material.dart';

import '../core/highlighter.dart';
import '../core/theme.dart';

class CodeView extends StatelessWidget {
  const CodeView({
    super.key,
    required this.code,
    required this.ext,
    this.title,
    this.maxLines = 4000,
  });

  final String code;
  final String ext;
  final String? title;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final normalized = code.replaceAll('\r\n', '\n');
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
    final lineWidgets = <Widget>[];
    for (var i = 0; i < lines.length; i++) {
      lineWidgets.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 38,
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(
                  '${i + 1}',
                  textAlign: TextAlign.right,
                  style: mono.copyWith(color: c.faint, fontSize: 11),
                ),
              ),
            ),
            Text.rich(
              TextSpan(
                children: lines[i].isEmpty
                    ? const [TextSpan(text: ' ')]
                    : lines[i],
              ),
              style: mono,
              softWrap: false,
            ),
          ],
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: c.panel,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Container(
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
            ),
          SelectionArea(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: lineWidgets,
              ),
            ),
          ),
          if (truncated)
            Container(
              padding: const EdgeInsets.all(10),
              alignment: Alignment.center,
              child: Text(
                '文件过大，仅显示前 $maxLines 行',
                style: TextStyle(fontSize: 12, color: c.faint),
              ),
            ),
        ],
      ),
    );
  }
}
