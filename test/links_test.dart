import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/links.dart';
import 'package:giteax/core/nav.dart';
import 'package:giteax/core/l10n.dart';

LinkContext _ctx({String server = 'https://gitea.example.com', String basePath = ''}) =>
    LinkContext(
      server: server,
      owner: 'o',
      repo: 'r',
      ref: 'main',
      basePath: basePath,
    );

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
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

  group('resolveMarkdownImage：图片地址解析', () {
    test('仓库内相对图片按当前文件目录转 raw 地址并标鉴权', () {
      final r = resolveMarkdownImage(
        'img/a.png',
        _ctx(basePath: 'docs/README.md'),
      );
      expect(r, isNotNull);
      expect(r!.withAuth, isTrue);
      expect(
        r.url.toString(),
        'https://gitea.example.com/api/v1/repos/o/r/raw/docs/img/a.png?ref=main',
      );
    });

    test('百分号编码的相对图片只编码一次', () {
      final r = resolveMarkdownImage(
        '%E5%9B%BE%20%E7%89%87.png',
        _ctx(basePath: 'docs/README.md'),
      );
      expect(r, isNotNull);
      expect(r!.withAuth, isTrue);
      expect(r.url.toString(), contains('/raw/docs/'));
      expect(r.url.toString(), contains('%E5%9B%BE%20%E7%89%87.png'));
      expect(r.url.toString(), isNot(contains('%25')));

      final root = resolveMarkdownImage(
        '/attachments/100-AI%E4%B8%8E.png',
        _ctx(),
      );
      expect(root!.url.toString(), 'https://gitea.example.com/attachments/100-AI%E4%B8%8E.png');
    });

    test('从根目录 README 引用相对图片', () {
      final r = resolveMarkdownImage('./a.png', _ctx(basePath: 'README.md'));
      expect(r!.url.toString(), endsWith('/raw/a.png?ref=main'));
    });

    test('同源绝对图片带鉴权，外域图片不带鉴权', () {
      final same = resolveMarkdownImage(
        'https://gitea.example.com/attachments/1.png',
        _ctx(),
      );
      expect(same!.withAuth, isTrue);
      expect(same.url.toString(), 'https://gitea.example.com/attachments/1.png');

      final ext = resolveMarkdownImage('https://cdn.example.org/x.png', _ctx());
      expect(ext!.withAuth, isFalse);
      expect(ext.url.toString(), 'https://cdn.example.org/x.png');
    });

    test('根相对图片补全服务器地址', () {
      final r = resolveMarkdownImage('/o/r/media/branch/main/a.png', _ctx());
      expect(r!.withAuth, isTrue);
      expect(r.url.toString(), 'https://gitea.example.com/o/r/media/branch/main/a.png');
    });

    test('子路径实例的 raw 地址保留子路径', () {
      final r = resolveMarkdownImage(
        'a.png',
        _ctx(server: 'https://example.com/gitea', basePath: 'README.md'),
      );
      expect(
        r!.url.toString(),
        'https://example.com/gitea/api/v1/repos/o/r/raw/a.png?ref=main',
      );
    });

    test('没有仓库上下文时相对图片返回 null；data URI 原样返回', () {
      final c = const LinkContext(server: 'https://gitea.example.com', owner: '', repo: '');
      expect(resolveMarkdownImage('a.png', c), isNull);
      final data = resolveMarkdownImage('data:image/png;base64,AAAA', _ctx());
      expect(data!.url.scheme, 'data');
      expect(resolveMarkdownImage('   ', _ctx()), isNull);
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

    test('百分号编码的相对路径先解码再生成路由，避免二次编码', () {
      final t = resolveMarkdownLink(
        '00-AI%E4%B8%8E%E7%AB%AF%E4%BA%A7%E7%89%A9%E9%9B%86.md',
        _ctx(basePath: 'docs/common/index.md'),
      );
      expect(
        t,
        isA<InternalLink>().having(
          (l) => Uri.parse(l.route).queryParameters['path'],
          'path',
          'docs/common/00-AI与端产物集.md',
        ),
      );
      expect(
        resolveMarkdownLink(
          '%E4%B8%AD%E6%96%87/%E8%AF%B4%E6%98%8E.md',
          _ctx(basePath: 'README.md'),
        ),
        isA<InternalLink>().having(
          (l) => Uri.parse(l.route).queryParameters['path'],
          'path',
          '中文/说明.md',
        ),
      );
      // 编码的根相对链接和同实例网页链接同样得到解码后的内容路径
      expect(
        resolveMarkdownLink(
          '/o/r/src/branch/main/docs/common/00-AI%E4%B8%8E.md',
          _ctx(),
        ),
        isA<InternalLink>().having(
          (l) => Uri.parse(l.route).queryParameters['path'],
          'path',
          'docs/common/00-AI与.md',
        ),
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
