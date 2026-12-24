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
      path: uri.path,
    );
    return _fromRepoWebUrl(full, ctx) ?? ExternalLink(full);
  }

  // 仓库内相对路径：相对当前文件所在目录解析
  if (uri.path.isEmpty) return UnknownLink(raw);
  final baseDir = ctx.basePath.contains('/')
      ? ctx.basePath.substring(0, ctx.basePath.lastIndexOf('/'))
      : '';
  final resolved = normalizeRepoPath('$baseDir/${uri.path}');
  return InternalLink(treeRoute(ctx.owner, ctx.repo, resolved, ctx.ref));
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
