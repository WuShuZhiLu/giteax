import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'models.dart';

String _q(String base, Map<String, String> params) {
  final clean = <String, String>{};
  params.forEach((k, v) {
    if (v.isNotEmpty) clean[k] = v;
  });
  return Uri(path: base, queryParameters: clean.isEmpty ? null : clean).toString();
}

String orgRoute(String org) => '/org/${Uri.encodeComponent(org)}';

String newIssueRoute(String owner, String name) =>
    '/repo/$owner/$name/issues/new';

String repoRoute(String owner, String name, {String? tab}) =>
    _q('/repo/$owner/$name', {'tab': ?tab});

String treeRoute(String owner, String name, String path, String? ref) =>
    _q('/repo/$owner/$name/tree', {'path': path, 'ref': ref ?? ''});

String fileRoute(String owner, String name, String path, String? ref) =>
    _q('/repo/$owner/$name/blob', {'path': path, 'ref': ref ?? ''});

String fileSearchRoute(String owner, String name, String? ref) =>
    _q('/repo/$owner/$name/files', {'ref': ref ?? ''});

String commitRoute(String owner, String name, String sha) =>
    _q('/repo/$owner/$name/commit', {'sha': sha});

String issueRoute(String owner, String name, int num) =>
    '/repo/$owner/$name/issue/$num';

String prRoute(String owner, String name, int num, {String? tab}) =>
    _q('/repo/$owner/$name/pr/$num', {'tab': ?tab});

Future<T?> pushRepo<T>(BuildContext context, String owner, String name, {String? tab}) =>
    context.push<T>(repoRoute(owner, name, tab: tab));

/// 打开通知对应的页面并先标为已读；首页与通知页共用，避免两套跳转逻辑。
Future<void> openNotification(
  BuildContext context,
  AppNotification n, {
  required Future<void> Function(AppNotification) markRead,
  Future<void> Function()? after,
}) async {
  await markRead(n);
  if (!context.mounted) return;
  if (n.kind == 'pull' && n.number != null) {
    await context.push(prRoute(n.repoOwner, n.repoName, n.number!));
  } else if (n.kind == 'issue' && n.number != null) {
    await context.push(issueRoute(n.repoOwner, n.repoName, n.number!));
  } else if (n.kind == 'commit' && n.commitSha != null) {
    await context.push(commitRoute(n.repoOwner, n.repoName, n.commitSha!));
  } else if (n.repoOwner.isNotEmpty && n.repoName.isNotEmpty) {
    await context.push(repoRoute(n.repoOwner, n.repoName));
  }
  if (after != null) await after();
}
