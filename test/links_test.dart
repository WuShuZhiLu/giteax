import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/links.dart';
import 'package:giteax/core/nav.dart';

LinkContext _ctx({String server = 'https://gitea.example.com', String basePath = ''}) =>
    LinkContext(
      server: server,
      owner: 'o',
      repo: 'r',
      ref: 'main',
      basePath: basePath,
    );

void main() {
  group('resolveMarkdownLink：同实例仓库网页链接 → 应用内路由', () {
    test('仓库首页', () {
      final t = resolveMarkdownLink('https://gitea.example.com/o/r', _ctx());
      expect(t, isA<InternalLink>().having((l) => l.route, 'route', repoRoute('o', 'r')));
    });

    test('Issue（带页内锚点）', () {
      final t = resolveMarkdownLink(
        'https://gitea.example.com/o/r/issues/5#issuecomment-123',
        _ctx(),
      );
      expect(
        t,
        isA<InternalLink>().having((l) => l.route, 'route', issueRoute('o', 'r', 5)),
      );
    });

    test('PR 与 PR 子 tab', () {
      expect(
        resolveMarkdownLink('https://gitea.example.com/o/r/pulls/7', _ctx()),
        isA<InternalLink>().having((l) => l.route, 'route', prRoute('o', 'r', 7)),
      );
      expect(
        resolveMarkdownLink('https://gitea.example.com/o/r/pulls/7/files', _ctx()),
        isA<InternalLink>()
            .having((l) => l.route, 'route', prRoute('o', 'r', 7, tab: 'files')),
      );
      expect(
        resolveMarkdownLink('https://gitea.example.com/o/r/pulls/7/commits', _ctx()),
        isA<InternalLink>()
            .having((l) => l.route, 'route', prRoute('o', 'r', 7, tab: 'commits')),
      );
    });

    test('提交', () {
      expect(
        resolveMarkdownLink('https://gitea.example.com/o/r/commit/abcdef123456', _ctx()),
        isA<InternalLink>()
            .having((l) => l.route, 'route', commitRoute('o', 'r', 'abcdef123456')),
      );
    });

    test('src/branch 路径（文件/目录统一走 tree，由目录页转发文件页）', () {
      expect(
        resolveMarkdownLink(
          'https://gitea.example.com/o/r/src/branch/main/docs/a.md',
          _ctx(),
        ),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'docs/a.md', 'main')),
      );
      expect(
        resolveMarkdownLink(
          'https://gitea.example.com/o/r/src/tag/v1.0/dir/',
          _ctx(),
        ),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'dir', 'v1.0')),
      );
      expect(
        resolveMarkdownLink(
          'https://gitea.example.com/o/r/src/commit/abc123/src/main.c',
          _ctx(),
        ),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'src/main.c', 'abc123')),
      );
    });

    test('仓库名/用户名大小写不敏感，路由用上下文里的写法', () {
      final t = resolveMarkdownLink('https://gitea.example.com/O/R/issues/2', _ctx());
      expect(t, isA<InternalLink>().having((l) => l.route, 'route', issueRoute('o', 'r', 2)));
    });

    test('带子路径部署的服务器', () {
      final c = _ctx(server: 'https://example.com/gitea/');
      expect(
        resolveMarkdownLink('https://example.com/gitea/o/r/issues/9', c),
        isA<InternalLink>().having((l) => l.route, 'route', issueRoute('o', 'r', 9)),
      );
      expect(
        resolveMarkdownLink('https://example.com/other/o/r/issues/9', c),
        isA<ExternalLink>(),
      );
    });

    test('同实例但非仓库目标的网页路径 → 外部', () {
      expect(
        resolveMarkdownLink('https://gitea.example.com/o/r/releases', _ctx()),
        isA<ExternalLink>(),
      );
      expect(
        resolveMarkdownLink('https://gitea.example.com/o/r/raw/branch/main/a.bin', _ctx()),
        isA<ExternalLink>(),
      );
    });
  });

  group('外部链接', () {
    test('其他域名、其他仓库、mailto 都走外部', () {
      expect(
        resolveMarkdownLink('https://example.org/x?y=1', _ctx()),
        isA<ExternalLink>()
            .having((l) => l.uri.toString(), 'uri', 'https://example.org/x?y=1'),
      );
      expect(
        resolveMarkdownLink('https://gitea.example.com/other/r/issues/1', _ctx()),
        isA<ExternalLink>(),
      );
      expect(
        resolveMarkdownLink('mailto:a@b.c', _ctx()),
        isA<ExternalLink>(),
      );
    });

    test('协议与服务器不一致视为外部', () {
      expect(
        resolveMarkdownLink('http://gitea.example.com/o/r/issues/1', _ctx()),
        isA<ExternalLink>(),
      );
    });
  });

  group('仓库内相对路径与锚点', () {
    test('相对当前文件目录解析并走 tree 路由', () {
      expect(
        resolveMarkdownLink('./docs/a.md', _ctx(basePath: 'README.md')),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'docs/a.md', 'main')),
      );
      expect(
        resolveMarkdownLink('../x.md', _ctx(basePath: 'docs/sub/a.md')),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'docs/x.md', 'main')),
      );
      expect(
        resolveMarkdownLink('../../../../x.md', _ctx(basePath: 'docs/sub/a.md')),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'x.md', 'main')),
      );
      expect(
        resolveMarkdownLink('img/x.png', _ctx(basePath: 'docs/a.md')),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'docs/img/x.png', 'main')),
      );
    });

    test('根相对路径补全服务器后解析', () {
      expect(
        resolveMarkdownLink('/o/r/issues/5', _ctx()),
        isA<InternalLink>().having((l) => l.route, 'route', issueRoute('o', 'r', 5)),
      );
      expect(
        resolveMarkdownLink('/o/r/src/branch/dev/a.c', _ctx()),
        isA<InternalLink>()
            .having((l) => l.route, 'route', treeRoute('o', 'r', 'a.c', 'dev')),
      );
    });

    test('锚点与空链接', () {
      expect(
        resolveMarkdownLink('#section-1', _ctx()),
        isA<AnchorLink>().having((l) => l.fragment, 'fragment', 'section-1'),
      );
      expect(resolveMarkdownLink('', _ctx()), isA<UnknownLink>());
      expect(resolveMarkdownLink('?a=1', _ctx()), isA<UnknownLink>());
    });
  });
}
