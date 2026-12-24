import 'package:dio/dio.dart';

import 'models.dart';
import 'session.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status});
  final String message;
  final int? status;

  @override
  String toString() => message;
}

ApiException mapDioError(DioException e) {
  final st = e.response?.statusCode;
  String msg = '';
  final data = e.response?.data;
  if (data is Map && data['message'] != null) {
    msg = '${data['message']}';
  } else if (data is String && data.trim().isNotEmpty && data.length < 300) {
    msg = data.trim();
  }
  if (msg.isEmpty) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        msg = '连接超时，请检查服务器地址与网络';
        break;
      case DioExceptionType.badCertificate:
        msg = 'TLS 证书校验失败，请开启“信任自签证书”';
        break;
      case DioExceptionType.connectionError:
        msg = '无法连接服务器，请检查地址、端口与 TLS 证书设置';
        break;
      case DioExceptionType.cancel:
        msg = '请求已取消';
        break;
      default:
        msg = st != null ? '请求失败（HTTP $st）' : '网络请求失败';
    }
  }
  if (st == 401) return ApiException('认证失败：token 无效或已过期（$msg）', status: st);
  if (st == 403) return ApiException('没有权限：$msg', status: st);
  if (st == 404) return ApiException('资源不存在或接口不可用：$msg', status: st);
  if (st == 409) return ApiException('仓库为空或状态冲突：$msg', status: st);
  if (st == 422) return ApiException('请求参数不被服务器接受：$msg', status: st);
  if (st == 429) return ApiException('请求过于频繁，请稍后再试', status: st);
  if (st != null && st >= 500) return ApiException('服务器错误（HTTP $st）：$msg', status: st);
  return ApiException(msg, status: st);
}

class GiteaApi {
  GiteaApi(this.s);
  final Session s;

  Dio get _d => s.dio;

  String _seg(String x) => Uri.encodeComponent(x);
  String _encPath(String p) =>
      p.split('/').where((e) => e.isNotEmpty).map(Uri.encodeComponent).join('/');
  String _repo(String o, String r) => '/repos/${_seg(o)}/${_seg(r)}';

  String rawUrl(String o, String r, String path, {String? ref}) {
    final q = (ref == null || ref.isEmpty) ? '' : '?ref=${Uri.encodeQueryComponent(ref)}';
    return '${s.server}/api/v1${_repo(o, r)}/raw/${_encPath(path)}$q';
  }

  Map<String, dynamic> _q(Map<String, dynamic> m) {
    final out = <String, dynamic>{};
    m.forEach((k, v) {
      if (v != null && !(v is String && v.isEmpty)) out[k] = v;
    });
    return out;
  }

  Future<dynamic> _req(Future<Response<dynamic>> Function() fn) async {
    try {
      final r = await fn();
      return r.data;
    } on DioException catch (e) {
      throw mapDioError(e);
    } catch (e) {
      throw ApiException('请求失败：$e');
    }
  }

  Future<dynamic> _get(
    String path, {
    Map<String, dynamic>? query,
    ResponseType? rt,
  }) =>
      _req(() => _d.get(
            path,
            queryParameters: query,
            options: Options(responseType: rt ?? ResponseType.json),
          ));

  Future<GiteaUser> me() async {
    final d = await _get('/user');
    return GiteaUser.fromJson(asMap(d));
  }

  Future<List<Repo>> userRepos() async {
    final map = <String, Repo>{};

    Future<void> addPage(String path) async {
      for (var page = 1; page <= 8; page++) {
        final d = await _get(path, query: {'page': page, 'limit': 50});
        if (d is List) {
          for (final e in d) {
            final r = Repo.fromJson(asMap(e));
            if (r.fullName.isNotEmpty) map[r.fullName] = r;
          }
          if (d.length < 50) break;
        } else {
          break;
        }
      }
    }

    // Repos the authenticated user owns or can access.
    await addPage('/user/repos');

    // Some Gitea versions do not include organization repos in /user/repos,
    // so merge the repos of every organization the user belongs to.
    try {
      final orgs = await _get('/user/orgs', query: {'page': 1, 'limit': 50});
      if (orgs is List) {
        for (final o in orgs) {
          final m = asMap(o);
          final name = '${m['username'] ?? m['login'] ?? m['name'] ?? ''}';
          if (name.isEmpty) continue;
          await addPage('/orgs/${_seg(name)}/repos');
        }
      }
    } catch (_) {
      // Organization listing is best-effort; keep whatever /user/repos returned.
    }
    return map.values.toList();
  }

  Future<List<Repo>> searchRepos(String q) async {
    final d = await _get('/repos/search', query: {'q': q, 'limit': 50, 'page': 1});
    if (d is Map && d['data'] is List) {
      return (d['data'] as List).map((e) => Repo.fromJson(asMap(e))).toList();
    }
    return const [];
  }

  Future<Repo> repo(String o, String r) async =>
      Repo.fromJson(asMap(await _get(_repo(o, r))));

  Future<List<Branch>> branches(String o, String r) async {
    final out = <Branch>[];
    for (var page = 1; page <= 3; page++) {
      final d = await _get('${_repo(o, r)}/branches', query: {'page': page, 'limit': 50});
      if (d is List) {
        out.addAll(d.map((e) => Branch.fromJson(asMap(e))));
        if (d.length < 50) break;
      } else {
        break;
      }
    }
    return out;
  }

  Future<List<TreeEntry>> contents(String o, String r, String path, {String? ref}) async {
    final p = path.isEmpty ? '' : _encPath(path);
    final q = _q({'ref': ref});
    final d = await _get('${_repo(o, r)}/contents/$p', query: q.isEmpty ? null : q);
    if (d is List) {
      return d
          .map((e) => TreeEntry.fromJson(asMap(e), parentPath: path))
          .toList();
    }
    if (d is Map) {
      return [TreeEntry.fromJson(asMap(d), parentPath: path)];
    }
    return const [];
  }

  Future<FileData> file(String o, String r, String path, {String? ref}) async {
    final q = _q({'ref': ref});
    final d = await _get(
      '${_repo(o, r)}/contents/${_encPath(path)}',
      query: q.isEmpty ? null : q,
    );
    if (d is! Map) throw ApiException('无法读取文件：$path');
    return FileData.fromContents(asMap(d), path);
  }

  Future<List<Commit>> commits(
    String o,
    String r, {
    String? ref,
    int page = 1,
    int limit = 30,
  }) async {
    final q = _q({'sha': ref, 'page': page, 'limit': limit});
    final d = await _get('${_repo(o, r)}/commits', query: q);
    if (d is List) return d.map((e) => Commit.fromJson(asMap(e))).toList();
    return const [];
  }

  Future<Commit> commit(String o, String r, String sha) async =>
      Commit.fromJson(asMap(await _get('${_repo(o, r)}/git/commits/$sha')));

  Future<String> commitDiff(String o, String r, String sha) async {
    final d = await _get(
      '${_repo(o, r)}/git/commits/$sha.diff',
      rt: ResponseType.plain,
    );
    return d == null ? '' : d.toString();
  }

  Future<List<Issue>> issues(
    String o,
    String r, {
    String state = 'all',
    int page = 1,
    int limit = 30,
  }) async {
    final q = _q({'state': state, 'type': 'issues', 'page': page, 'limit': limit});
    dynamic d;
    try {
      d = await _get('${_repo(o, r)}/issues', query: q);
    } on ApiException catch (e) {
      // Older Gitea versions may not know `type`.
      if (e.status == 400 || e.status == 422) {
        d = await _get('${_repo(o, r)}/issues', query: _q({'state': state, 'page': page, 'limit': limit}));
      } else {
        rethrow;
      }
    }
    if (d is List) {
      return d
          .map((e) => Issue.fromJson(asMap(e)))
          .where((i) => !i.isPull)
          .toList();
    }
    return const [];
  }

  Future<Issue> issue(String o, String r, int num) async =>
      Issue.fromJson(asMap(await _get('${_repo(o, r)}/issues/$num')));

  Future<List<Comment>> issueComments(String o, String r, int num) async {
    final out = <Comment>[];
    for (var page = 1; page <= 5; page++) {
      final d = await _get(
        '${_repo(o, r)}/issues/$num/comments',
        query: {'page': page, 'limit': 50},
      );
      if (d is List) {
        out.addAll(d.map((e) => Comment.fromJson(asMap(e))));
        if (d.length < 50) break;
      } else {
        break;
      }
    }
    return out;
  }

  Future<List<Pull>> pulls(
    String o,
    String r, {
    String state = 'all',
    int page = 1,
    int limit = 30,
  }) async {
    final q = _q({'state': state, 'page': page, 'limit': limit});
    final d = await _get('${_repo(o, r)}/pulls', query: q);
    if (d is List) return d.map((e) => Pull.fromJson(asMap(e))).toList();
    return const [];
  }

  Future<Pull> pull(String o, String r, int num) async =>
      Pull.fromJson(asMap(await _get('${_repo(o, r)}/pulls/$num')));

  Future<List<Commit>> pullCommits(String o, String r, int num) async {
    final d = await _get('${_repo(o, r)}/pulls/$num/commits');
    if (d is List) return d.map((e) => Commit.fromJson(asMap(e))).toList();
    return const [];
  }

  Future<String> pullDiff(String o, String r, int num) async {
    final d = await _get(
      '${_repo(o, r)}/pulls/$num.diff',
      rt: ResponseType.plain,
    );
    return d == null ? '' : d.toString();
  }

  Future<List<AppNotification>> notifications() async {
    dynamic d;
    try {
      d = await _get('/notifications', query: {'page': 1, 'limit': 40, 'all': true});
    } on ApiException catch (e) {
      if (e.status == 400 || e.status == 422) {
        d = await _get('/notifications', query: {'page': 1, 'limit': 40});
      } else {
        rethrow;
      }
    }
    if (d is List) {
      return d.map((e) => AppNotification.fromJson(asMap(e))).toList();
    }
    if (d is Map && d['data'] is List) {
      return (d['data'] as List)
          .map((e) => AppNotification.fromJson(asMap(e)))
          .toList();
    }
    return const [];
  }

  Future<void> markNotifRead(int id) async {
    await _req(() => _d.patch(
          '/notifications/threads/$id',
          queryParameters: {'to-status': 'read'},
        ));
  }

  Future<void> markAllNotifsRead() async {
    await _req(() => _d.put(
          '/notifications',
          queryParameters: {'all': true, 'to-status': 'read'},
        ));
  }
}
