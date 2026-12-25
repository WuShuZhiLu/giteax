import 'dart:convert';

import 'package:dio/dio.dart';

import 'l10n.dart';
import 'models.dart';
import 'session.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status, this.unsupported = false});
  final String message;
  final int? status;

  /// 服务端不支持该接口（404/405/501 一类端点缺失，常见于旧版本 Gitea）。
  final bool unsupported;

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
        msg = t('core.apiTimeout');
        break;
      case DioExceptionType.badCertificate:
        msg = t('core.apiTlsCert');
        break;
      case DioExceptionType.connectionError:
        msg = t('core.apiConnError');
        break;
      case DioExceptionType.cancel:
        msg = t('core.apiCancelled');
        break;
      default:
        msg = st != null
            ? t('core.apiHttpFailed', {'status': st})
            : t('core.apiNetworkFailed');
    }
  }
  if (st == 401) {
    return ApiException(
      t('core.apiUnauthorized', {'msg': msg}),
      status: st,
    );
  }
  if (st == 403) {
    return ApiException(
      t('core.apiForbidden', {'msg': msg}),
      status: st,
    );
  }
  if (st == 404) {
    return ApiException(
      t('core.apiNotFound', {'msg': msg}),
      status: st,
      unsupported: true,
    );
  }
  if (st == 405 || st == 501) {
    return ApiException(
      t('core.apiUnsupported', {'status': st, 'msg': msg}),
      status: st,
      unsupported: true,
    );
  }
  if (st == 409) {
    return ApiException(
      t('core.apiConflict', {'msg': msg}),
      status: st,
    );
  }
  if (st == 422) {
    return ApiException(
      t('core.apiUnprocessable', {'msg': msg}),
      status: st,
    );
  }
  if (st == 429) {
    return ApiException(
      t('core.apiTooManyRequests'),
      status: st,
    );
  }
  if (st != null && st >= 500) {
    return ApiException(
      t('core.apiServerError', {'status': st, 'msg': msg}),
      status: st,
    );
  }
  return ApiException(msg, status: st);
}

/// 一页列表数据。[rawCount] 是服务端本页返回的原始条数（客户端过滤前），
/// [total] 来自响应头 `X-Total-Count`（服务端未返回时为 null）。
class PageResult<T> {
  const PageResult(this.items, {this.rawCount, this.total});
  final List<T> items;
  final int? rawCount;
  final int? total;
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

  Future<Response<dynamic>> _request(Future<Response<dynamic>> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw mapDioError(e);
    } catch (e) {
      throw ApiException(t('core.apiRequestFailed', {'e': e}));
    }
  }

  /// 清空响应缓存（用于下拉刷新）。
  void invalidate() => s.cache.clear();

  String _cacheKey(String path, Map<String, dynamic>? query, ResponseType? rt) {
    final parts = <String>[
      if (query != null) ...query.entries.map((e) => '${e.key}=${e.value}'),
    ]..sort();
    return '${s.server}|${s.token.length}:${s.token.hashCode}|$path|${parts.join('&')}|${rt ?? ResponseType.json}';
  }

  Future<Response<dynamic>> _getResponse(
    String path, {
    Map<String, dynamic>? query,
    ResponseType? rt,
    bool cache = false,
  }) async {
    final key = cache ? _cacheKey(path, query, rt) : '';
    if (cache) {
      final hit = s.cache.get(key);
      if (hit != null) {
        return Response<dynamic>(
          data: hit,
          statusCode: 200,
          requestOptions: RequestOptions(path: path),
        );
      }
    }
    final resp = await _request(() => _d.get(
          path,
          queryParameters: query,
          options: Options(responseType: rt ?? ResponseType.json),
        ));
    if (cache && resp.data != null) s.cache.set(key, resp.data as Object);
    return resp;
  }

  Future<dynamic> _get(
    String path, {
    Map<String, dynamic>? query,
    ResponseType? rt,
    bool cache = false,
  }) async =>
      (await _getResponse(path, query: query, rt: rt, cache: cache)).data;

  /// 列表接口的响应体：多数是数组，`/repos/search` 与旧版通知是 `{data: [...]}`。
  List<dynamic> _listData(dynamic d) {
    if (d is List) return d;
    if (d is Map && d['data'] is List) return d['data'] as List;
    return const [];
  }

  int? _totalOf(Response<dynamic> r) {
    final v = r.headers.value('x-total-count');
    return v == null ? null : int.tryParse(v.trim());
  }

  /// 循环拉全列表。有 `X-Total-Count` 时以总数判定结束；没有时一直翻到空页，
  /// 避免服务端把 limit 压小（旧版本或管理员配置）时提前停止漏数据。
  Future<List<dynamic>> _collect(
    String path, {
    Map<String, dynamic>? query,
    int limit = 50,
    int maxPages = 8,
    bool cache = false,
  }) async {
    final out = <dynamic>[];
    var rawSeen = 0;
    for (var page = 1; page <= maxPages; page++) {
      final resp = await _getResponse(
        path,
        query: {...?query, 'page': page, 'limit': limit},
        cache: cache,
      );
      final raw = _listData(resp.data);
      if (raw.isEmpty) break;
      out.addAll(raw);
      rawSeen += raw.length;
      final total = _totalOf(resp);
      if (total != null && rawSeen >= total) break;
    }
    return out;
  }

  /// 服务端版本号（`GET /version`，1.21 与 28.x 都返回 `{version}`）；失败返回空串。
  Future<String> version() async {
    try {
      final d = await _get('/version');
      if (d is Map) return '${d['version'] ?? ''}'.trim();
    } catch (_) {}
    return '';
  }

  Future<GiteaUser> me() async {
    final d = await _get('/user');
    return GiteaUser.fromJson(asMap(d));
  }

  Future<List<Repo>> userRepos() async {
    final map = <String, Repo>{};

    Future<void> addPage(String path) async {
      for (final e in await _collect(path, limit: 50, maxPages: 8)) {
        final r = Repo.fromJson(asMap(e));
        if (r.fullName.isNotEmpty) map[r.fullName] = r;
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

  /// 当前用户加入的组织列表（`GET /user/orgs`）。
  Future<List<Organization>> userOrgs() async {
    final raw = await _collect('/user/orgs', limit: 50, maxPages: 4);
    return raw
        .map((e) => Organization.fromJson(asMap(e)))
        .where((o) => o.login.isNotEmpty)
        .toList();
  }

  /// 组织资料（`GET /orgs/{org}`）。
  Future<Organization> org(String name) async =>
      Organization.fromJson(asMap(await _get('/orgs/${_seg(name)}', cache: true)));

  /// 组织下的仓库（`GET /orgs/{org}/repos`）。
  Future<List<Repo>> orgRepos(String name) async {
    final raw = await _collect(
      '/orgs/${_seg(name)}/repos',
      limit: 50,
      maxPages: 8,
      cache: true,
    );
    return raw
        .map((e) => Repo.fromJson(asMap(e)))
        .where((r) => r.fullName.isNotEmpty)
        .toList();
  }

  /// 组织成员（`GET /orgs/{org}/members`）。
  Future<List<GiteaUser>> orgMembers(String name) async {
    final raw = await _collect(
      '/orgs/${_seg(name)}/members',
      limit: 50,
      maxPages: 4,
    );
    return raw
        .map((e) => GiteaUser.fromJson(asMap(e)))
        .where((u) => u.login.isNotEmpty)
        .toList();
  }

  Future<List<Repo>> searchRepos(String q) async {
    final d = await _get('/repos/search', query: {'q': q, 'limit': 50, 'page': 1});
    if (d is Map && d['data'] is List) {
      return (d['data'] as List).map((e) => Repo.fromJson(asMap(e))).toList();
    }
    return const [];
  }

  Future<Repo> repo(String o, String r) async =>
      Repo.fromJson(asMap(await _get(_repo(o, r), cache: true)));

  Future<List<Branch>> branches(String o, String r) async {
    final raw = await _collect('${_repo(o, r)}/branches', limit: 50, maxPages: 3, cache: true);
    return raw.map((e) => Branch.fromJson(asMap(e))).toList();
  }

  /// 标签名列表（`/repos/{o}/{r}/tags`）。
  Future<List<String>> tags(String o, String r) async {
    final raw = await _collect('${_repo(o, r)}/tags', limit: 50, maxPages: 3, cache: true);
    return raw
        .map((e) => '${asMap(e)['name'] ?? ''}')
        .where((n) => n.isNotEmpty)
        .toList();
  }

  /// 递归读取仓库指定 ref 下的完整文件树（`GET /repos/{o}/{r}/git/trees/{ref}`）。
  /// 只返回 `blob`（文件）条目；服务端支持 `page` / `per_page` 时自动翻页，
  /// 忽略分页参数的旧版本会因后续页无新条目而停止。
  /// 接口不存在或不支持时抛出带 `unsupported` 的 [ApiException]。
  Future<List<TreeEntry>> treeRecursive(String o, String r, {String? ref}) async {
    final treeRef = (ref == null || ref.isEmpty) ? 'HEAD' : ref;
    const pageSize = 1000;
    final seen = <String>{};
    final out = <TreeEntry>[];
    for (var page = 1; page <= 20; page++) {
      final d = await _get(
        '${_repo(o, r)}/git/trees/${_seg(treeRef)}',
        query: {'recursive': 1, 'per_page': pageSize, 'page': page},
      );
      if (d is! Map || d['tree'] is! List) break;
      final raw = d['tree'] as List;
      if (raw.isEmpty) break;
      var added = 0;
      for (final e in raw) {
        final entry = TreeEntry.fromJson(asMap(e));
        if (entry.type != 'blob') continue;
        final key = entry.path.isNotEmpty ? entry.path : entry.sha;
        if (key.isEmpty || !seen.add(key)) continue;
        out.add(entry);
        added++;
      }
      if (added == 0) break;
    }
    return out;
  }

  Future<List<TreeEntry>> contents(String o, String r, String path, {String? ref}) async {
    final p = path.isEmpty ? '' : _encPath(path);
    final q = _q({'ref': ref});
    final d = await _get(
      '${_repo(o, r)}/contents/$p',
      query: q.isEmpty ? null : q,
      cache: true,
    );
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
      cache: true,
    );
    if (d is! Map) {
      throw ApiException(t('core.apiReadFileFailed', {'path': path}));
    }
    return FileData.fromContents(asMap(d), path);
  }

  Future<PageResult<Commit>> commitsPage(
    String o,
    String r, {
    String? ref,
    String? path,
    int page = 1,
    int limit = Session.pageSize,
  }) async {
    final resp = await _getResponse(
      '${_repo(o, r)}/commits',
      query: _q({'sha': ref, 'path': path, 'page': page, 'limit': limit}),
    );
    final raw = _listData(resp.data);
    return PageResult(
      raw.map((e) => Commit.fromJson(asMap(e))).toList(),
      rawCount: raw.length,
      total: _totalOf(resp),
    );
  }

  /// 读仓库根目录 README：先列根目录找 README 候选（兼容 README.rst /
  /// README.txt / Readme.md 等命名），再取文件内容；没有或读取失败返回 null。
  Future<ReadmeFile?> readme(String o, String r, {String? ref}) async {
    List<TreeEntry> entries;
    try {
      entries = await contents(o, r, '', ref: ref);
    } catch (_) {
      return null;
    }
    final pick = pickReadmeEntry(entries);
    if (pick == null) return null;
    try {
      return ReadmeFile(pick.path, await file(o, r, pick.path, ref: ref));
    } catch (_) {
      return null;
    }
  }

  Future<List<Commit>> commits(
    String o,
    String r, {
    String? ref,
    int page = 1,
    int limit = Session.pageSize,
  }) async =>
      (await commitsPage(o, r, ref: ref, page: page, limit: limit)).items;

  Future<Commit> commit(String o, String r, String sha) async =>
      Commit.fromJson(asMap(await _get('${_repo(o, r)}/git/commits/$sha', cache: true)));

  Future<String> commitDiff(String o, String r, String sha) async {
    final d = await _get(
      '${_repo(o, r)}/git/commits/$sha.diff',
      rt: ResponseType.plain,
      cache: true,
    );
    return d == null ? '' : d.toString();
  }

  Future<PageResult<Issue>> issuesPage(
    String o,
    String r, {
    String state = 'all',
    int page = 1,
    int limit = Session.pageSize,
  }) async {
    final q = _q({'state': state, 'type': 'issues', 'page': page, 'limit': limit});
    Response<dynamic> resp;
    try {
      resp = await _getResponse('${_repo(o, r)}/issues', query: q);
    } on ApiException catch (e) {
      // Older Gitea versions may not know `type`.
      if (e.status == 400 || e.status == 422) {
        resp = await _getResponse(
          '${_repo(o, r)}/issues',
          query: _q({'state': state, 'page': page, 'limit': limit}),
        );
      } else {
        rethrow;
      }
    }
    final raw = _listData(resp.data);
    return PageResult(
      raw
          .map((e) => Issue.fromJson(asMap(e)))
          .where((i) => !i.isPull)
          .toList(),
      rawCount: raw.length,
      total: _totalOf(resp),
    );
  }

  Future<List<Issue>> issues(
    String o,
    String r, {
    String state = 'all',
    int page = 1,
    int limit = Session.pageSize,
  }) async =>
      (await issuesPage(o, r, state: state, page: page, limit: limit)).items;

  /// 拉取仓库全部 Issue（循环分页，兼容服务端压缩 limit 与旧版缺少
  /// `type=issues` 的情况），供客户端多维筛选使用。
  Future<List<Issue>> issuesAll(String o, String r, {String state = 'all'}) async {
    final out = <Issue>[];
    var rawSeen = 0;
    for (var page = 1; page <= 10; page++) {
      final res = await issuesPage(o, r, state: state, page: page, limit: 50);
      final raw = res.rawCount ?? res.items.length;
      if (raw == 0) break;
      out.addAll(res.items);
      rawSeen += raw;
      if (res.total != null && rawSeen >= res.total!) break;
      if (res.total == null && raw < 50) break;
    }
    return out;
  }

  /// 全站 Issue / PR 搜索（`GET /repos/issues/search`）。
  /// 旧版 Gitea 不认识 `type` 时去掉该参数，再在客户端按 `pull_request` 过滤；
  /// `assigned` 不被支持时直接报错，避免返回语义错误的全量列表。
  Future<List<Issue>> issueSearch({
    String q = '',
    String state = 'open',
    String? type,
    bool? assigned,
    int page = 1,
    int limit = 30,
  }) async {
    final keyword = q.trim();
    final query = <String, dynamic>{
      'state': state,
      if (keyword.isNotEmpty) 'q': keyword,
      'type': ?type,
      'assigned': ?assigned,
      'page': page,
      'limit': limit,
    };
    dynamic d;
    try {
      d = await _get('/repos/issues/search', query: query);
    } on ApiException catch (e) {
      if ((e.status == 400 || e.status == 422) && type != null) {
        query.remove('type');
        d = await _get('/repos/issues/search', query: query);
      } else {
        rethrow;
      }
    }
    final items = _listData(d).map((e) => Issue.fromJson(asMap(e))).toList();
    if (type == 'issues') return items.where((i) => !i.isPull).toList();
    if (type == 'pulls') return items.where((i) => i.isPull).toList();
    return items;
  }

  Future<Issue> issue(String o, String r, int num) async =>
      Issue.fromJson(asMap(await _get('${_repo(o, r)}/issues/$num')));

  Future<List<Comment>> issueComments(String o, String r, int num) async {
    final raw = await _collect(
      '${_repo(o, r)}/issues/$num/comments',
      limit: 50,
      maxPages: 5,
    );
    return raw.map((e) => Comment.fromJson(asMap(e))).toList();
  }

  Future<Comment> createComment(
    String o,
    String r,
    int num,
    String body,
  ) async {
    final resp = await _request(() => _d.post(
          '${_repo(o, r)}/issues/$num/comments',
          data: {'body': body},
        ));
    return Comment.fromJson(asMap(resp.data));
  }

  /// 关闭 / 重新打开工单（`PATCH /repos/{o}/{r}/issues/{num}`）。
  Future<void> setIssueState(String o, String r, int num, String state) async {
    await _request(() => _d.patch(
          '${_repo(o, r)}/issues/$num',
          data: {'state': state},
        ));
  }

  /// 新建工单（`POST /repos/{o}/{r}/issues`）。
  Future<Issue> createIssue(
    String o,
    String r, {
    required String title,
    String body = '',
  }) async {
    final resp = await _request(() => _d.post(
          '${_repo(o, r)}/issues',
          data: {'title': title, 'body': body},
        ));
    return Issue.fromJson(asMap(resp.data));
  }

  /// 编辑工单 / PR（`PATCH /repos/{o}/{r}/issues/{num}`）。
  /// 只发送显式传入的字段；[milestoneId] 为 0 表示清除里程碑。
  Future<Issue> editIssue(
    String o,
    String r,
    int num, {
    String? title,
    String? body,
    String? state,
    List<int>? labelIds,
    List<String>? assignees,
    int? milestoneId,
    String? dueDate,
    bool clearDueDate = false,
  }) async {
    final data = <String, dynamic>{
      'title': ?title,
      'body': ?body,
      'state': ?state,
      'labels': ?labelIds,
      'assignees': ?assignees,
      'milestone': ?milestoneId,
      'due_date': ?dueDate,
      if (clearDueDate) 'due_date': null,
    };
    final resp = await _request(() => _d.patch(
          '${_repo(o, r)}/issues/$num',
          data: data,
        ));
    final d = resp.data;
    if (d is Map && d['number'] != null) return Issue.fromJson(asMap(d));
    return issue(o, r, num);
  }

  /// 修改自己的评论（`PATCH /repos/{o}/{r}/issues/comments/{id}`）。
  Future<Comment> editComment(
    String o,
    String r,
    int id,
    String body,
  ) async {
    final resp = await _request(() => _d.patch(
          '${_repo(o, r)}/issues/comments/$id',
          data: {'body': body},
        ));
    final d = resp.data;
    if (d is Map && (d['id'] != null || d['body'] != null)) {
      return Comment.fromJson(asMap(d));
    }
    return Comment(
      id: id,
      userLogin: '',
      userAvatar: '',
      body: body,
      createdAt: null,
    );
  }

  /// 删除自己的评论（`DELETE /repos/{o}/{r}/issues/comments/{id}`）。
  Future<void> deleteComment(String o, String r, int id) async {
    await _request(() => _d.delete('${_repo(o, r)}/issues/comments/$id'));
  }

  /// 仓库标签（`GET /repos/{o}/{r}/labels`）。
  Future<List<IssueLabel>> repoLabels(String o, String r) async {
    final raw = await _collect('${_repo(o, r)}/labels', limit: 50, maxPages: 4);
    return raw
        .map((e) => IssueLabel.fromJson(asMap(e)))
        .where((l) => l.id > 0 && l.name.isNotEmpty)
        .toList();
  }

  /// 仓库里程碑（`GET /repos/{o}/{r}/milestones`）。
  Future<List<Milestone>> repoMilestones(String o, String r) async {
    final raw = await _collect(
      '${_repo(o, r)}/milestones',
      query: {'state': 'open'},
      limit: 50,
      maxPages: 4,
    );
    return raw
        .map((e) => Milestone.fromJson(asMap(e)))
        .where((m) => m.id > 0)
        .toList();
  }

  /// 可指派用户（优先 `/assignees`，旧版不支持时回退 `/collaborators`）。
  Future<List<GiteaUser>> repoAssignees(String o, String r) async {
    List<dynamic> raw;
    try {
      raw = await _collect('${_repo(o, r)}/assignees', limit: 50, maxPages: 4);
    } on ApiException catch (e) {
      if (!e.unsupported) rethrow;
      raw = await _collect('${_repo(o, r)}/collaborators', limit: 50, maxPages: 4);
    }
    final seen = <String>{};
    final out = <GiteaUser>[];
    for (final e in raw) {
      final u = GiteaUser.fromJson(asMap(e));
      if (u.login.isNotEmpty && seen.add(u.login)) out.add(u);
    }
    return out;
  }

  /// 合并合并请求（`PUT /repos/{o}/{r}/pulls/{num}/merge`）。
  Future<void> mergePull(
    String o,
    String r,
    int num, {
    String method = 'merge',
    String? title,
    String? message,
    bool deleteBranch = false,
  }) async {
    final data = <String, dynamic>{'Do': method};
    if (title != null && title.isNotEmpty) {
      data['merge_title_field'] = title;
    }
    if (message != null && message.isNotEmpty) {
      data['merge_message_field'] = message;
    }
    if (deleteBranch) data['delete_branch_after_merge'] = true;
    await _request(() => _d.put(
          '${_repo(o, r)}/pulls/$num/merge',
          data: data,
        ));
  }

  /// Issue / PR 事件时间线；旧版 Gitea 不支持时抛出 unsupported 异常。
  Future<List<TimelineEvent>> timeline(String o, String r, int num) async {
    final d = await _get('${_repo(o, r)}/issues/$num/timeline');
    if (d is! List) return const [];
    return d.map((e) => TimelineEvent.fromJson(asMap(e))).toList();
  }

  Future<PageResult<Pull>> pullsPage(
    String o,
    String r, {
    String state = 'all',
    int page = 1,
    int limit = Session.pageSize,
  }) async {
    final resp = await _getResponse(
      '${_repo(o, r)}/pulls',
      query: _q({'state': state, 'page': page, 'limit': limit}),
    );
    final raw = _listData(resp.data);
    return PageResult(
      raw.map((e) => Pull.fromJson(asMap(e))).toList(),
      rawCount: raw.length,
      total: _totalOf(resp),
    );
  }

  Future<List<Pull>> pulls(
    String o,
    String r, {
    String state = 'all',
    int page = 1,
    int limit = Session.pageSize,
  }) async =>
      (await pullsPage(o, r, state: state, page: page, limit: limit)).items;

  /// 拉取仓库全部 PR（循环分页），供客户端多维筛选使用。
  Future<List<Pull>> pullsAll(String o, String r, {String state = 'all'}) async {
    final out = <Pull>[];
    var rawSeen = 0;
    for (var page = 1; page <= 10; page++) {
      final res = await pullsPage(o, r, state: state, page: page, limit: 50);
      final raw = res.rawCount ?? res.items.length;
      if (raw == 0) break;
      out.addAll(res.items);
      rawSeen += raw;
      if (res.total != null && rawSeen >= res.total!) break;
      if (res.total == null && raw < 50) break;
    }
    return out;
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
      cache: true,
    );
    return d == null ? '' : d.toString();
  }

  /// 新建分支（`POST /repos/{o}/{r}/branches`）。
  Future<Branch> createBranch(
    String o,
    String r,
    String newBranch, {
    String? from,
  }) async {
    final resp = await _request(() => _d.post(
          '${_repo(o, r)}/branches',
          data: {
            'new_branch_name': newBranch,
            if (from != null && from.isNotEmpty) 'old_branch_name': from,
          },
        ));
    final d = resp.data;
    if (d is Map && d['name'] != null) return Branch.fromJson(asMap(d));
    return Branch(name: newBranch, commitId: '');
  }

  /// 删除分支（`DELETE /repos/{o}/{r}/branches/{name}`）。
  Future<void> deleteBranch(String o, String r, String branch) async {
    await _request(() => _d.delete('${_repo(o, r)}/branches/${_seg(branch)}'));
  }

  /// PR 评审列表（`GET /repos/{o}/{r}/pulls/{num}/reviews`）。
  Future<List<PullReview>> pullReviews(String o, String r, int num) async {
    final d = await _get('${_repo(o, r)}/pulls/$num/reviews');
    if (d is! List) return const [];
    return d
        .map((e) => PullReview.fromJson(asMap(e)))
        .where((e) => e.id > 0)
        .toList();
  }

  /// 某次评审的行内评论（`GET .../reviews/{reviewId}/comments`）。
  Future<List<ReviewComment>> pullReviewComments(
    String o,
    String r,
    int num,
    int reviewId,
  ) async {
    final d = await _get('${_repo(o, r)}/pulls/$num/reviews/$reviewId/comments');
    if (d is! List) return const [];
    return d
        .map((e) => ReviewComment.fromJson(asMap(e)))
        .where((e) => e.id > 0)
        .toList();
  }

  /// 提交评审（`POST /repos/{o}/{r}/pulls/{num}/reviews`）。
  /// [event] 取 `APPROVED` / `REQUEST_CHANGES` / `COMMENT`。
  Future<PullReview?> createPullReview(
    String o,
    String r,
    int num, {
    required String event,
    String body = '',
    List<ReviewDraftComment> comments = const [],
  }) async {
    final data = <String, dynamic>{
      'event': event,
      'body': body,
      if (comments.isNotEmpty)
        'comments': comments.map((e) => e.toJson()).toList(),
    };
    final resp = await _request(() => _d.post(
          '${_repo(o, r)}/pulls/$num/reviews',
          data: data,
        ));
    final d = resp.data;
    if (d is Map && d.isNotEmpty) return PullReview.fromJson(asMap(d));
    return null;
  }

  /// 请求评审人（`POST /repos/{o}/{r}/pulls/{num}/requested_reviewers`）。
  Future<void> requestReviewers(
    String o,
    String r,
    int num,
    List<String> logins,
  ) async {
    await _request(() => _d.post(
          '${_repo(o, r)}/pulls/$num/requested_reviewers',
          data: {'reviewers': logins},
        ));
  }

  /// 移除评审请求（`DELETE .../requested_reviewers`）。
  Future<void> removeRequestedReviewers(
    String o,
    String r,
    int num,
    List<String> logins,
  ) async {
    await _request(() => _d.delete(
          '${_repo(o, r)}/pulls/$num/requested_reviewers',
          data: {'reviewers': logins},
        ));
  }

  /// 文件 blame（`GET /repos/{o}/{r}/blame/{ref}/{path}`）；旧版不支持时抛 unsupported。
  Future<List<BlameLine>> blame(
    String o,
    String r, {
    required String ref,
    required String path,
  }) async {
    final d = await _get(
      '${_repo(o, r)}/blame/${_seg(ref.isEmpty ? 'HEAD' : ref)}/${_encPath(path)}',
    );
    return parseBlame(d);
  }

  /// 提交的合并状态（`GET /repos/{o}/{r}/commits/{ref}/status`）。
  Future<CombinedStatus?> commitStatus(String o, String r, String ref) async {
    final d = await _get('${_repo(o, r)}/commits/${_seg(ref)}/status');
    if (d is! Map) return null;
    final cs = CombinedStatus.fromJson(asMap(d));
    if (cs.state.isEmpty && cs.statuses.isEmpty) return null;
    return cs;
  }

  /// 提交的全部状态列表（`GET /repos/{o}/{r}/commits/{ref}/statuses`）。
  Future<List<CommitStatus>> commitStatuses(String o, String r, String ref) async {
    final d = await _get('${_repo(o, r)}/commits/${_seg(ref)}/statuses');
    if (d is! List) return const [];
    return d.map((e) => CommitStatus.fromJson(asMap(e))).toList();
  }

  static List<dynamic> _runsList(dynamic d) {
    if (d is List) return d;
    if (d is Map) {
      for (final k in const ['workflow_runs', 'workflows', 'runs', 'jobs', 'data']) {
        if (d[k] is List) return d[k] as List;
      }
    }
    return const [];
  }

  /// Actions 运行列表（`GET /repos/{o}/{r}/actions/runs`）。
  Future<List<ActionRun>> actionRuns(
    String o,
    String r, {
    int page = 1,
    int limit = 20,
  }) async {
    final d = await _get(
      '${_repo(o, r)}/actions/runs',
      query: {'page': page, 'limit': limit},
    );
    return _runsList(d)
        .map((e) => ActionRun.fromJson(asMap(e)))
        .where((e) => e.id > 0)
        .toList();
  }

  /// 仓库工作流列表（`GET /repos/{o}/{r}/actions/workflows`）。
  Future<List<ActionWorkflow>> actionWorkflows(String o, String r) async {
    final d = await _get('${_repo(o, r)}/actions/workflows');
    return _runsList(d)
        .map((e) => ActionWorkflow.fromJson(asMap(e)))
        .where((e) => e.refId.isNotEmpty)
        .toList();
  }

  /// 手动触发工作流（`POST /repos/{o}/{r}/actions/workflows/{id}/dispatches`）。
  /// 不发送 `inputs`，仅指定运行分支或标签。
  Future<void> dispatchActionWorkflow(
    String o,
    String r,
    String workflowId, {
    required String ref,
  }) async {
    final fullRef = ref.startsWith('refs/') ? ref : 'refs/heads/$ref';
    await _request(() => _d.post(
          '${_repo(o, r)}/actions/workflows/${_seg(workflowId)}/dispatches',
          data: {'ref': fullRef},
        ));
  }

  /// 某次运行的任务列表（`GET /repos/{o}/{r}/actions/runs/{runId}/jobs`）。
  Future<List<ActionJob>> actionJobs(String o, String r, int runId) async {
    final d = await _get('${_repo(o, r)}/actions/runs/$runId/jobs');
    return _runsList(d)
        .map((e) => ActionJob.fromJson(asMap(e)))
        .where((e) => e.id > 0)
        .toList();
  }

  /// 任务日志（`GET /repos/{o}/{r}/actions/runs/{runId}/jobs/{jobId}/logs`），纯文本。
  Future<String> actionJobLogs(String o, String r, int runId, int jobId) async {
    final d = await _get(
      '${_repo(o, r)}/actions/runs/$runId/jobs/$jobId/logs',
      rt: ResponseType.plain,
    );
    return d == null ? '' : d.toString();
  }

  /// 重跑运行（`POST /repos/{o}/{r}/actions/runs/{runId}/rerun`）。
  Future<void> rerunActionRun(String o, String r, int runId) async {
    await _request(() => _d.post('${_repo(o, r)}/actions/runs/$runId/rerun'));
  }

  /// 取消运行（`POST /repos/{o}/{r}/actions/runs/{runId}/cancel`）。
  Future<void> cancelActionRun(String o, String r, int runId) async {
    await _request(() => _d.post('${_repo(o, r)}/actions/runs/$runId/cancel'));
  }

  /// 发布列表（`GET /repos/{o}/{r}/releases`）。
  Future<List<Release>> releases(String o, String r) async {
    final raw = await _collect('${_repo(o, r)}/releases', limit: 50, maxPages: 4);
    return raw
        .map((e) => Release.fromJson(asMap(e)))
        .where((r) => r.tagName.isNotEmpty || r.displayTitle.isNotEmpty)
        .toList();
  }

  /// 标签及其指向的提交（`GET /repos/{o}/{r}/tags`）。
  Future<List<TagEntry>> tagEntries(String o, String r) async {
    final raw = await _collect(
      '${_repo(o, r)}/tags',
      limit: 50,
      maxPages: 3,
      cache: true,
    );
    return raw
        .map((e) => TagEntry.fromJson(asMap(e)))
        .where((e) => e.name.isNotEmpty)
        .toList();
  }

  /// Wiki 页面列表（`GET /repos/{o}/{r}/wiki/pages`）；接口缺失抛 unsupported。
  Future<List<WikiPage>> wikiPages(String o, String r) async {
    final d = await _get('${_repo(o, r)}/wiki/pages');
    final raw = d is List ? d : (d is Map && d['pages'] is List ? d['pages'] as List : null);
    if (raw == null) throw ApiException(t('core.apiRequestFailed', {'e': 'invalid wiki response'}));
    final seen = <String>{};
    final out = <WikiPage>[];
    for (final e in raw) {
      final p = e is String
          ? WikiPage(title: e, name: e, htmlUrl: '')
          : WikiPage.fromJson(asMap(e));
      if (p.name.isEmpty || !seen.add(p.name)) continue;
      out.add(p);
    }
    return out;
  }

  /// Wiki 页面内容（`GET /repos/{o}/{r}/wiki/page/{name}`）；接口缺失抛 unsupported。
  Future<String> wikiPageContent(String o, String r, String page) async {
    final d = await _get('${_repo(o, r)}/wiki/page/${_seg(page)}');
    if (d is String) return d;
    if (d is Map) {
      var content = d['content'];
      if (content is String) {
        final enc = '${d['encoding'] ?? ''}'.toLowerCase();
        if (enc == 'base64') {
          try {
            return _decodeUtf8(content);
          } catch (_) {}
        }
        return content;
      }
      if (d['content_base64'] is String) {
        try {
          return _decodeUtf8(d['content_base64'] as String);
        } catch (_) {}
      }
    }
    return '';
  }

  String _decodeUtf8(String b64) {
    final clean = b64.replaceAll(RegExp(r'\s'), '');
    return utf8.decode(base64Decode(clean), allowMalformed: true);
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
    await _request(() => _d.patch(
          '/notifications/threads/$id',
          queryParameters: {'to-status': 'read'},
        ));
  }

  Future<void> markAllNotifsRead() async {
    await _request(() => _d.put(
          '/notifications',
          queryParameters: {'all': true, 'to-status': 'read'},
        ));
  }
}
