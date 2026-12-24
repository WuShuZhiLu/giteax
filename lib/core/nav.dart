import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

String _q(String base, Map<String, String> params) {
  final clean = <String, String>{};
  params.forEach((k, v) {
    if (v.isNotEmpty) clean[k] = v;
  });
  return Uri(path: base, queryParameters: clean.isEmpty ? null : clean).toString();
}

String repoRoute(String owner, String name, {String? tab}) =>
    _q('/repo/$owner/$name', {if (tab != null) 'tab': tab});

String treeRoute(String owner, String name, String path, String? ref) =>
    _q('/repo/$owner/$name/tree', {'path': path, 'ref': ref ?? ''});

String fileRoute(String owner, String name, String path, String? ref) =>
    _q('/repo/$owner/$name/blob', {'path': path, 'ref': ref ?? ''});

String commitRoute(String owner, String name, String sha) =>
    _q('/repo/$owner/$name/commit', {'sha': sha});

String issueRoute(String owner, String name, int num) =>
    '/repo/$owner/$name/issue/$num';

String prRoute(String owner, String name, int num, {String? tab}) =>
    _q('/repo/$owner/$name/pr/$num', {if (tab != null) 'tab': tab});

Future<T?> pushRepo<T>(BuildContext context, String owner, String name, {String? tab}) =>
    context.push<T>(repoRoute(owner, name, tab: tab));
