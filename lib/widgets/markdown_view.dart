import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../core/theme.dart';

class MarkdownView extends StatelessWidget {
  const MarkdownView({
    super.key,
    required this.data,
    this.shrinkWrap = true,
  });

  final String data;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final body = TextStyle(fontSize: 13.5, height: 1.6, color: c.text);
    final sheet = MarkdownStyleSheet(
      p: body,
      pPadding: const EdgeInsets.symmetric(vertical: 4),
      a: TextStyle(color: c.accent, fontSize: 13.5, height: 1.6),
      em: body.copyWith(fontStyle: FontStyle.italic),
      strong: body.copyWith(fontWeight: FontWeight.w700, color: c.text),
      code: TextStyle(
        fontFamily: 'monospace',
        fontSize: 12,
        color: c.text,
        backgroundColor: c.muted.withValues(alpha: 0.18),
      ),
      h1: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: c.text,
        height: 1.3,
      ),
      h1Padding: const EdgeInsets.only(top: 6, bottom: 6),
      h2: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: c.text,
        height: 1.3,
      ),
      h2Padding: const EdgeInsets.only(top: 14, bottom: 4),
      h3: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        color: c.text,
        height: 1.3,
      ),
      h3Padding: const EdgeInsets.only(top: 10, bottom: 3),
      blockquote: body.copyWith(color: c.muted),
      blockquotePadding: const EdgeInsets.all(8),
      blockquoteDecoration: BoxDecoration(
        color: c.muted.withValues(alpha: 0.08),
        border: Border(left: BorderSide(color: c.border, width: 3)),
      ),
      codeblockPadding: const EdgeInsets.all(10),
      codeblockDecoration: BoxDecoration(
        color: c.inset,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(8),
      ),
      listBullet: body,
      listIndent: 18,
      blockSpacing: 8,
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border)),
      ),
      tableHead: body.copyWith(fontWeight: FontWeight.w700),
      tableBody: body,
      tableBorder: TableBorder.all(color: c.border),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      tableHeadCellsDecoration: BoxDecoration(
        color: c.muted.withValues(alpha: 0.1),
      ),
    );
    return MarkdownBody(
      data: data,
      selectable: true,
      shrinkWrap: shrinkWrap,
      styleSheet: sheet,
      onTapLink: (text, href, title) {
        if (href != null && href.isNotEmpty) {
          Clipboard.setData(ClipboardData(text: href));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('链接已复制：$href'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
    );
  }
}
