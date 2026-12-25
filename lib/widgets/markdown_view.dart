import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n.dart';
import '../core/links.dart';
import '../core/markdown_html.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'image_viewer.dart';

class MarkdownView extends ConsumerWidget {
  const MarkdownView({
    super.key,
    required this.data,
    this.shrinkWrap = true,
    this.linkContext,
  });

  final String data;
  final bool shrinkWrap;

  /// 链接上下文：为空时保持旧行为（点击仅复制链接）。
  final LinkContext? linkContext;

  void _copy(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(t('widgets.markdown.linkCopied', {'url': text})),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _onTapLink(BuildContext context, String? href) async {
    if (href == null || href.isEmpty) return;
    final ctx = linkContext;
    if (ctx == null) {
      _copy(context, href);
      return;
    }
    final target = resolveMarkdownLink(href, ctx);
    switch (target) {
      case InternalLink(:final route):
        try {
          context.push(route);
        } catch (_) {
          _copy(context, href);
        }
      case ExternalLink(:final uri):
        var ok = false;
        try {
          ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        } catch (_) {
          ok = false;
        }
        if (!ok && context.mounted) _copy(context, uri.toString());
      case AnchorLink(:final fragment):
        _copy(context, '#$fragment');
      case UnknownLink():
        _copy(context, href);
    }
  }

  Widget _brokenImage(BuildContext context, String? alt) {
    final c = context.gc;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.inset,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, size: 16, color: c.faint),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              (alt == null || alt.isEmpty)
                  ? t('widgets.image.loadFailed')
                  : t('widgets.image.loadFailedAlt', {'alt': alt}),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.gc;
    final session = ref.read(sessionProvider);
    final ctx = linkContext;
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
      data: preprocessMarkdownHtml(data),
      selectable: true,
      shrinkWrap: shrinkWrap,
      styleSheet: sheet,
      onTapLink: (text, href, title) => _onTapLink(context, href),
      imageBuilder: (uri, title, alt) {
        final resolved = ctx == null
            ? ResolvedImage(uri)
            : resolveMarkdownImage(uri.toString(), ctx);
        final headers =
            (resolved?.withAuth ?? false) ? session.authHeaders : null;
        final url = (resolved?.url ?? uri).toString();
        final parsedUri = Uri.tryParse(url);
        final isSvg = parsedUri != null &&
            parsedUri.path.toLowerCase().endsWith('.svg');
        final loader = Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.faint),
          ),
        );
        return GestureDetector(
          onTap: () => showImagePreview(
            context,
            url: url,
            headers: headers,
            alt: alt ?? '',
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: isSvg
                ? SvgPicture.network(
                    url,
                    headers: headers,
                    fit: BoxFit.contain,
                    placeholderBuilder: (_) => loader,
                    errorBuilder: (_, _, _) => _brokenImage(context, alt),
                  )
                : Image.network(
                    url,
                    headers: headers,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => _brokenImage(context, alt),
                  ),
          ),
        );
      },
    );
  }
}
