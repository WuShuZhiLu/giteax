import 'l10n.dart';

/// 把 Gitea Markdown 中常见的内嵌 HTML 子集转换为 Markdown / 纯文本，
/// 以便复用现有 Markdown 渲染、图片鉴权（含 SVG）与链接解析。
///
/// 支持：img、a、br、hr、p/div/center 对齐容器、details/summary、kbd、
/// b/strong、i/em、code、sub/sup、简单的 td/th/tr/li 结构。
/// 忽略：script、style、iframe（iframe 转成外部链接），其余未知标签剥离。
String preprocessMarkdownHtml(String input) {
  if (!input.contains('<')) return input;

  // 保留代码块内容不被改写。
  final lines = input.split('\n');
  final out = StringBuffer();
  final plain = StringBuffer();
  String? fence;

  void flush() {
    if (plain.isEmpty) return;
    out.write(_transformHtml(plain.toString()));
    plain.clear();
  }

  for (final line in lines) {
    final trimmed = line.trimLeft();
    final m = RegExp(r'^(`{3,}|~{3,})').firstMatch(trimmed);
    if (m != null) {
      final marker = m.group(1)!;
      if (fence == null) {
        flush();
        fence = marker[0];
        out.writeln(line);
      } else if (marker[0] == fence) {
        fence = null;
        out.writeln(line);
      } else {
        out.writeln(line);
      }
      continue;
    }
    if (fence != null) {
      out.writeln(line);
    } else {
      plain.writeln(line);
    }
  }
  flush();
  return out.toString();
}

String _transformHtml(String src) {
  var s = src;

  // 危险 / 不可内嵌的块整体处理。
  s = s.replaceAll(
    RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false),
    '',
  );
  s = s.replaceAll(
    RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false),
    '',
  );
  s = s.replaceAllMapped(
    RegExp(r'<iframe\b[^>]*>[\s\S]*?</iframe>',
        caseSensitive: false),
    (m) {
      final tag = m.group(0)!;
      final srcMatch =
          RegExp(r'''src\s*=\s*["']([^"']+)["']''', caseSensitive: false)
              .firstMatch(tag);
      if (srcMatch == null) return '';
      final url = srcMatch.group(1)!;
      return '\n[${L10n.t('widgets.markdown.openEmbedded')}]($url)\n';
    },
  );
  // 自闭合 / 未闭合的 iframe
  s = s.replaceAllMapped(
    RegExp(r'<iframe\b[^>]*/?>', caseSensitive: false),
    (m) {
      final tag = m.group(0)!;
      final srcMatch =
          RegExp(r'''src\s*=\s*["']([^"']+)["']''', caseSensitive: false)
              .firstMatch(tag);
      if (srcMatch == null) return '';
      return '\n[${L10n.t('widgets.markdown.openEmbedded')}](${srcMatch.group(1)})\n';
    },
  );

  // details / summary → 粗体标题 + 内容
  s = s.replaceAllMapped(
    RegExp(
      r'<details\b[^>]*>[\s\S]*?<summary\b[^>]*>([\s\S]*?)</summary>([\s\S]*?)</details>',
      caseSensitive: false,
    ),
    (m) {
      final title = m.group(1)!.replaceAll(RegExp(r'<[^>]+>'), '').trim();
      final body = m.group(2)!.trim();
      return '\n**$title**\n\n$body\n\n';
    },
  );
  s = s.replaceAll(
    RegExp(r'</?details\b[^>]*>|</?summary\b[^>]*>', caseSensitive: false),
    '',
  );

  // 图片：保留相对地址与 alt，后续 imageBuilder 统一做鉴权 / SVG。
  s = s.replaceAllMapped(
    RegExp(r'<img\b[^>]*>', caseSensitive: false),
    (m) {
      final tag = m.group(0)!;
      final src = _attr(tag, 'src');
      if (src == null || src.isEmpty) return '';
      final alt = _attr(tag, 'alt') ?? '';
      return '![${_escapeAlt(alt)}]($src)';
    },
  );

  // 链接：内部 a 允许包含已转换的图片。
  s = s.replaceAllMapped(
    RegExp(
      r'''<a\b[^>]*href\s*=\s*["']([^"']+)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ),
    (m) {
      final href = m.group(1)!;
      var inner = m.group(2)!.trim();
      inner = inner.replaceAll(RegExp(r'<[^>]+>'), '').trim();
      if (inner.isEmpty) return '';
      if (inner.startsWith('![')) return '[$inner]($href)';
      return '[${inner.replaceAll('[', r'\[').replaceAll(']', r'\]')}]($href)';
    },
  );

  // 简单排版标签。
  s = s.replaceAllMapped(
    RegExp(r'<kbd\b[^>]*>([\s\S]*?)</kbd>', caseSensitive: false),
    (m) => '`${m.group(1)!.replaceAll('`', "'")}`',
  );
  s = s.replaceAllMapped(
    RegExp(r'<(b|strong)\b[^>]*>([\s\S]*?)</\1>', caseSensitive: false),
    (m) => '**${m.group(2)!}**',
  );
  s = s.replaceAllMapped(
    RegExp(r'<(i|em)\b[^>]*>([\s\S]*?)</\1>', caseSensitive: false),
    (m) => '*${m.group(2)!}*',
  );
  s = s.replaceAllMapped(
    RegExp(r'<code\b[^>]*>([\s\S]*?)</code>', caseSensitive: false),
    (m) => '`${m.group(1)!}`',
  );
  s = s.replaceAll(
    RegExp(r'</?(sub|sup)\b[^>]*>', caseSensitive: false),
    '',
  );
  s = s.replaceAll(
    RegExp(r'<br\s*/?>', caseSensitive: false),
    '  \n',
  );
  s = s.replaceAll(
    RegExp(r'<hr\s*/?>', caseSensitive: false),
    '\n---\n',
  );
  s = s.replaceAll(
    RegExp(r'<li\b[^>]*>', caseSensitive: false),
    '\n- ',
  );
  s = s.replaceAll(
    RegExp(r'</li\s*>', caseSensitive: false),
    '\n',
  );
  s = s.replaceAll(
    RegExp(r'</t[dh]\s*>', caseSensitive: false),
    ' | ',
  );
  s = s.replaceAll(
    RegExp(r'</tr\s*>', caseSensitive: false),
    '\n',
  );
  s = s.replaceAll(
    RegExp(r'</?(table|thead|tbody|tfoot|tr|td|th|caption)\b[^>]*>',
        caseSensitive: false),
    '',
  );
  s = s.replaceAll(
    RegExp(
      r'</?(p|div|center|section|article|header|footer|figure|figcaption|blockquote|ul|ol|span|font|mark|small|del|s|u)\b[^>]*>',
      caseSensitive: false,
    ),
    '\n',
  );

  // 其余 HTML 标签剥离（不影响 Markdown 自动链接 <https://...>）。
  s = s.replaceAll(
    RegExp(r'</?[a-zA-Z][a-zA-Z0-9-]*(?:\s[^<>]*)?/?>'),
    '',
  );

  // 常见实体。
  s = s
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');

  // 压缩过多空行。
  s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s;
}

String? _attr(String tag, String name) {
  final m = RegExp(
    '$name\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\'|([^\\s>]+))',
    caseSensitive: false,
  ).firstMatch(tag);
  if (m == null) return null;
  return m.group(1) ?? m.group(2) ?? m.group(3);
}

String _escapeAlt(String alt) =>
    alt.replaceAll('[', '\\[').replaceAll(']', '\\]');
