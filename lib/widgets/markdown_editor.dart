import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/links.dart';
import '../core/theme.dart';
import 'markdown_view.dart';

/// 可复用的 Markdown 编辑框：工具栏（加粗/斜体/代码/标题/列表/引用/链接）
/// + 编辑 / 预览切换。文本由外部 [controller] 持有，父组件负责草稿保存。
class MarkdownEditor extends StatefulWidget {
  const MarkdownEditor({
    super.key,
    required this.controller,
    this.hintText,
    this.labelText,
    this.linkContext,
    this.minLines = 5,
    this.maxLines = 14,
    this.onChanged,
  });

  final TextEditingController controller;
  final String? hintText;
  final String? labelText;
  final LinkContext? linkContext;
  final int minLines;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  @override
  State<MarkdownEditor> createState() => _MarkdownEditorState();
}

class _MarkdownEditorState extends State<MarkdownEditor> {
  bool _preview = false;

  void _insert(String prefix, String suffix, String placeholder) {
    final c = widget.controller;
    final text = c.text;
    final sel = c.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final chosen = text.substring(start, end);
    final inner = chosen.isEmpty ? placeholder : chosen;
    final next = text.replaceRange(start, end, '$prefix$inner$suffix');
    c.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(
        offset: start + prefix.length + inner.length,
      ),
    );
    widget.onChanged?.call(next);
  }

  void _prefixLines(String prefix) {
    final c = widget.controller;
    final text = c.text;
    final sel = c.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final lineStart = text.lastIndexOf('\n', start > 0 ? start - 1 : 0) + 1;
    var lineEnd = text.indexOf('\n', end);
    if (lineEnd < 0) lineEnd = text.length;
    final block = text.substring(lineStart, lineEnd);
    final next = block
        .split('\n')
        .map((l) => l.startsWith(prefix) ? l : '$prefix$l')
        .join('\n');
    final updated = text.replaceRange(lineStart, lineEnd, next);
    c.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: lineStart + next.length),
    );
    widget.onChanged?.call(updated);
  }

  Widget _tool(IconData icon, String tip, VoidCallback onTap) {
    final c = context.gc;
    return IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: EdgeInsets.zero,
      iconSize: 18,
      color: c.muted,
      icon: Icon(icon),
      onPressed: _preview ? null : onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _tool(Icons.format_bold, t('editor.bold'), () => _insert('**', '**', 'bold')),
                  _tool(Icons.format_italic, t('editor.italic'), () => _insert('*', '*', 'italic')),
                  _tool(Icons.code, t('editor.code'), () => _insert('`', '`', 'code')),
                  _tool(Icons.title, t('editor.heading'), () => _prefixLines('## ')),
                  _tool(Icons.format_list_bulleted, t('editor.list'), () => _prefixLines('- ')),
                  _tool(Icons.format_quote, t('editor.quote'), () => _prefixLines('> ')),
                  _tool(Icons.link, t('editor.link'), () => _insert('[', '](https://)', 'text')),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _preview = !_preview),
              icon: Icon(_preview ? Icons.edit_outlined : Icons.visibility_outlined, size: 16),
              label: Text(_preview ? t('editor.edit') : t('editor.preview')),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_preview)
          Container(
            constraints: const BoxConstraints(minHeight: 110),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.inset,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: c.border),
            ),
            child: widget.controller.text.trim().isEmpty
                ? Text(
                    t('editor.nothingToPreview'),
                    style: TextStyle(fontSize: 12, color: c.faint),
                  )
                : MarkdownView(
                    data: widget.controller.text,
                    linkContext: widget.linkContext,
                  ),
          )
        else
          TextField(
            controller: widget.controller,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            onChanged: widget.onChanged,
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: widget.hintText,
              labelText: widget.labelText,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
      ],
    );
  }
}
