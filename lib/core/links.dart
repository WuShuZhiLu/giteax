import 'nav.dart';

/// Markdown 链接解析结果。
sealed class LinkTarget {
  const LinkTarget();
}

/// 应用内可直达的页面路由。
class InternalLink extends LinkTarget {
  const InternalLink(this.route);
  final String route;
}

/// 外部链接，交给系统浏览器打开。
class ExternalLink extends LinkTarget {
  const ExternalLink(this.uri);
  final Uri uri;
}

/// 纯页内锚点（`#xxx`）。
class AnchorLink extends LinkTarget {
  const AnchorLink(this.fragment);
  final String fragment;
}

/// 无法识别或不应跳转的链接（保留复制行为）。
class UnknownLink extends LinkTarget {
  const UnknownLink(this.href);
  final String href;
}

/// 解析 Markdown 链接所需的上下文。
class LinkContext {
  const LinkContext({
    required this.server,
    required this.owner,
    required this.repo,
    this.ref,
    this.basePath = '',
  });

  /// 当前登录的 Gitea 服务器地址（含协议与可能的子路径）。
  final String server;
  final String owner;
  final String repo;
  final String? ref;

  /// 当前 Markdown 所在仓库内路径；根目录 README / Issue / PR 正文传空串。
  final String basePath;
}

bool _isHttp(Uri u) => u.scheme == 'http' || u.scheme == 'https';

List<String> _segments(String path) =>
    path.split('/').where((e) => e.isNotEmpty).toList();

/// 归一化仓库内路径：去掉空段与 `.`，`..` 回退一级（不会越过仓库根）。
String normalizeRepoPath(String path) {
  final out = <String>[];
  for (final seg in path.split('/')) {
    if (seg.isEmpty || seg == '.') continue;
    if (seg == '..') {
      if (out.isNotEmpty) out.removeLast();
      continue;
    }
    out.add(seg);
  }
  return out.join('/');
}

/// 解析 Markdown 中的 `href`：
/// - 同一实例的仓库网页链接（repo / issues / pulls / commit / src）→ 应用内路由；
/// - 仓库内相对路径 → 按当前文件目录解析后走 [treeRoute]（目录或文件由页面再判定）；
/// - 其他 http(s) / mailto 等 → 外部链接；
/// - `#anchor` → 锚点。
LinkTarget resolveMarkdownLink(String href, LinkContext ctx) {
  final raw = href.trim();
  if (raw.isEmpty) return UnknownLink(raw);
  if (raw.startsWith('#')) return AnchorLink(raw.substring(1));

  final uri = Uri.tryParse(raw);
  if (uri == null) return UnknownLink(raw);

  if (uri.hasScheme) {
    if (_isHttp(uri)) {
      return _fromRepoWebUrl(uri, ctx) ?? ExternalLink(uri);
    }
    return ExternalLink(uri);
  }

  // Uri.path 保留百分号编码，直接用会把 %E4... 当作普通字符再编码一次（%25E4...）；
  // pathSegments 已解码，统一用它拼接仓库内路径。
  final decodedSegments = uri.pathSegments.where((e) => e.isNotEmpty).toList();

  // 根相对路径（/xxx）：补全服务器地址后按 web 链接解析
  if (uri.path.startsWith('/')) {
    final base = Uri.tryParse(ctx.server);
    if (base == null || base.scheme.isEmpty || base.host.isEmpty) {
      return UnknownLink(raw);
    }
    final full = Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: '/${decodedSegments.join('/')}',
    );
    return _fromRepoWebUrl(full, ctx) ?? ExternalLink(full);
  }

  // 仓库内相对路径：相对当前文件所在目录解析
  if (decodedSegments.isEmpty) return UnknownLink(raw);
  final baseDir = ctx.basePath.contains('/')
      ? ctx.basePath.substring(0, ctx.basePath.lastIndexOf('/'))
      : '';
  final resolved = normalizeRepoPath('$baseDir/${decodedSegments.join('/')}');
  return InternalLink(treeRoute(ctx.owner, ctx.repo, resolved, ctx.ref));
}

bool _sameOrigin(Uri a, Uri b) {
  if (a.scheme != b.scheme) return false;
  if (a.host.toLowerCase() != b.host.toLowerCase()) return false;
  final pa = a.hasPort ? a.port : (a.scheme == 'https' ? 443 : 80);
  final pb = b.hasPort ? b.port : (b.scheme == 'https' ? 443 : 80);
  return pa == pb;
}

/// 解析后的 Markdown 图片地址：[withAuth] 为 true 时请求需带 Authorization 头
/// （仅同源地址，避免把 Token 发给第三方图床）。
class ResolvedImage {
  const ResolvedImage(this.url, {this.withAuth = false});
  final Uri url;
  final bool withAuth;
}

/// 解析 Markdown 图片 `src`：
/// - 绝对 http(s)：原样返回，仅同源时标 [ResolvedImage.withAuth]；
/// - 仓库内相对路径：按当前文件目录解析后转为 `api/v1/repos/.../raw/...`；
/// - 根相对路径（`/attachments/...` 等）：补全服务器源并带鉴权；
/// - 没有仓库上下文时相对路径返回 null。
ResolvedImage? resolveMarkdownImage(String src, LinkContext ctx) {
  final raw = src.trim();
  if (raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null) return null;
  if (!uri.hasScheme && uri.path.isEmpty && !uri.hasQuery) return null;

  if (uri.hasScheme && uri.scheme != 'http' && uri.scheme != 'https') {
    return ResolvedImage(uri);
  }

  final base = Uri.tryParse(ctx.server);
  if (base == null || base.scheme.isEmpty || base.host.isEmpty) {
    return uri.hasScheme ? ResolvedImage(uri) : null;
  }

  if (uri.hasScheme) {
    return ResolvedImage(uri, withAuth: _sameOrigin(uri, base));
  }

  if (ctx.owner.isEmpty || ctx.repo.isEmpty) return null;

  // 同 resolveMarkdownLink：用 pathSegments 取解码后的路径，避免百分号二次编码。
  final decodedSegments = uri.pathSegments.where((e) => e.isNotEmpty).toList();

  if (uri.path.startsWith('/')) {
    final full = Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: '/${decodedSegments.join('/')}',
      query: uri.hasQuery ? uri.query : null,
    );
    return ResolvedImage(full, withAuth: true);
  }

  final baseDir = ctx.basePath.contains('/')
      ? ctx.basePath.substring(0, ctx.basePath.lastIndexOf('/'))
      : '';
  final path = normalizeRepoPath('$baseDir/${decodedSegments.join('/')}');
  if (path.isEmpty) return null;

  final prefix = _segments(base.path).map(Uri.encodeComponent).join('/');
  final prefixPath = prefix.isEmpty ? '' : '/$prefix';
  final encPath = path.split('/').map(Uri.encodeComponent).join('/');
  final ref = ctx.ref ?? '';
  final refQ = ref.isEmpty ? '' : '?ref=${Uri.encodeQueryComponent(ref)}';
  final port = base.hasPort ? ':${base.port}' : '';
  final url = '${base.scheme}://${base.host}$port$prefixPath'
      '/api/v1/repos/${Uri.encodeComponent(ctx.owner)}/${Uri.encodeComponent(ctx.repo)}'
      '/raw/$encPath$refQ';
  return ResolvedImage(Uri.parse(url), withAuth: true);
}

LinkTarget? _fromRepoWebUrl(Uri uri, LinkContext ctx) {
  final base = Uri.tryParse(ctx.server);
  if (base == null || base.host.isEmpty) return null;
  if (uri.scheme != base.scheme) return null;
  if (uri.host.toLowerCase() != base.host.toLowerCase()) return null;
  final basePort = base.hasPort ? base.port : (base.scheme == 'https' ? 443 : 80);
  final uriPort = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
  if (basePort != uriPort) return null;

  final prefix = _segments(base.path).map((e) => e.toLowerCase()).toList();
  final segs = uri.pathSegments.where((e) => e.isNotEmpty).toList();
  if (segs.length < prefix.length + 2) return null;
  for (var i = 0; i < prefix.length; i++) {
    if (segs[i].toLowerCase() != prefix[i]) return null;
  }
  final rest = segs.sublist(prefix.length);
  final owner = rest[0];
  final repo = rest[1];
  if (owner.toLowerCase() != ctx.owner.toLowerCase() ||
      repo.toLowerCase() != ctx.repo.toLowerCase()) {
    return null;
  }
  final tail = rest.sublist(2);
  if (tail.isEmpty) return InternalLink(repoRoute(ctx.owner, ctx.repo));
  final head = tail[0].toLowerCase();
  switch (head) {
    case 'issues':
      if (tail.length >= 2) {
        final n = int.tryParse(tail[1]);
        if (n != null) return InternalLink(issueRoute(ctx.owner, ctx.repo, n));
      }
      return null;
    case 'pulls':
      if (tail.length >= 2) {
        final n = int.tryParse(tail[1]);
        if (n == null) return null;
        final sub = tail.length >= 3 ? tail[2].toLowerCase() : '';
        if (sub == 'files') {
          return InternalLink(prRoute(ctx.owner, ctx.repo, n, tab: 'files'));
        }
        if (sub == 'commits') {
          return InternalLink(prRoute(ctx.owner, ctx.repo, n, tab: 'commits'));
        }
        if (sub.isEmpty) return InternalLink(prRoute(ctx.owner, ctx.repo, n));
      }
      return null;
    case 'commit':
      if (tail.length >= 2 && tail[1].isNotEmpty) {
        return InternalLink(commitRoute(ctx.owner, ctx.repo, tail[1]));
      }
      return null;
    case 'src':
      // Gitea 网页地址：/owner/repo/src/branch|tag|commit/<ref>/<path>
      if (tail.length >= 3) {
        final kind = tail[1].toLowerCase();
        if (kind == 'branch' || kind == 'tag' || kind == 'commit') {
          final ref = tail[2];
          final path = tail.sublist(3).join('/');
          return InternalLink(treeRoute(ctx.owner, ctx.repo, path, ref));
        }
      }
      return null;
    default:
      return null;
  }
}
