import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/markdown_html.dart';

void main() {
  tearDown(() => L10n.lang = 'zh');

  test('img / a 转为 Markdown，保留相对地址与 SVG 路径', () {
    final out = preprocessMarkdownHtml(
      '<p align="center">\n'
      '  <img src="docs/logo.svg" alt="Logo" width="120">\n'
      '</p>\n'
      '<a href="https://example.com"><img src="badge.png" alt="Build"></a>',
    );
    expect(out, contains('![Logo](docs/logo.svg)'));
    expect(out, contains('[![Build](badge.png)](https://example.com)'));
    expect(out, isNot(contains('<img')));
    expect(out, isNot(contains('<p')));
  });

  test('br / kbd / strong / details / table 常见写法', () {
    final out = preprocessMarkdownHtml(
      'line1<br>line2<br/>line3\n'
      'Press <kbd>Ctrl</kbd>+<kbd>C</kbd>\n'
      '<details><summary>更多</summary>\n内容 **粗体**\n</details>\n'
      '<table><tr><th>A</th><th>B</th></tr><tr><td>1</td><td>2</td></tr></table>',
    );
    expect(out, contains('line1  \nline2  \nline3'));
    expect(out, contains('`Ctrl`+`C`'));
    expect(out, contains('**更多**'));
    expect(out, contains('内容 **粗体**'));
    expect(out, contains('A | B'));
  });

  test('script / style 被移除，iframe 转为外部链接', () {
    L10n.lang = 'en';
    final out = preprocessMarkdownHtml(
      '<script>alert(1)</script>\n'
      '<style>.x{color:red}</style>\n'
      '<iframe src="https://video.example.com/1"></iframe>\n'
      '正常文本',
    );
    expect(out, isNot(contains('alert')));
    expect(out, isNot(contains('color:red')));
    expect(out, contains('[Open embedded content in browser](https://video.example.com/1)'));
    expect(out, contains('正常文本'));
  });

  test('围栏代码块内部的 HTML 原样保留', () {
    const src = '```html\n<img src="a.png">\n<div>raw</div>\n```\n'
        '外部 <img src="b.png" alt="B">';
    final out = preprocessMarkdownHtml(src);
    expect(out, contains('<img src="a.png">'));
    expect(out, contains('<div>raw</div>'));
    expect(out, contains('![B](b.png)'));
  });

  test('实体与未知标签处理，Markdown 自动链接不受影响', () {
    final out = preprocessMarkdownHtml(
      '<span>A&nbsp;B &amp; C</span> <https://example.com> <custom-tag>x</custom-tag>',
    );
    expect(out, contains('A B & C'));
    expect(out, contains('<https://example.com>'));
    expect(out, contains('x'));
    expect(out, isNot(contains('custom-tag')));
  });
}
