import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'accounts.dart';
import 'api.dart';
import 'cache.dart';
import 'capabilities.dart';
import 'l10n.dart';
import 'models.dart';

class Session extends ChangeNotifier {
  static const String defaultServer = '';
  static const int pageSize = 30;

  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  final ResponseCache cache = ResponseCache();

  /// 服务端能力探测结果（会话级负缓存，登录 / 切换账号时重置）。
  final Capabilities capabilities = Capabilities();

  /// 本地草稿：key 为 `server|scope|target`，value 为文本正文。
  Map<String, String> drafts = {};
  static const int maxDrafts = 60;
  late final GiteaApi api = GiteaApi(this);
  SharedPreferences? _prefs;
  Dio? _dio;

  String server = defaultServer;
  String token = '';
  bool trustSelf = true;
  bool allowHttp = true;
  String themeMode = 'system';

  /// 界面语言：system（跟随系统）/ zh / en。
  String localeMode = 'system';

  /// 后台通知偏好（本机级）：开关、检查间隔（分钟）、免打扰时段（当天分钟数）。
  bool notifEnabled = false;
  int notifInterval = 30;
  bool notifQuietEnabled = false;
  int notifQuietStart = 22 * 60;
  int notifQuietEnd = 7 * 60;

  /// 通知偏好 / 登录态变化后的回调，由 main.dart 接到后台任务调度器。
  void Function()? onNotificationPrefsChanged;

  String serverVersion = '';
  bool ready = false;
  bool loggedIn = false;

  /// 正在用已保存的 Token 自动登录（登录页显示进度，不阻塞表单）。
  bool autoLoggingIn = false;

  /// 自动登录失败原因，显示在登录页；手动登录或重试成功后清空。
  String? autoLoginError;
  GiteaUser? user;

  /// 已保存的账号列表（多实例 / 多账号）；`activeAccountId` 为当前账号的 id。
  List<SavedAccount> accounts = [];
  String? activeAccountId;

  List<Repo> recentRepos = [];
  Set<int> localReadNotifs = {};

  /// 全局搜索历史（本机保存，最新在前，最多 [maxSearchHistory] 条，跨账号共享）。
  static const int maxSearchHistory = 12;
  List<String> searchHistory = [];

  /// PR 文件「已读」标记（仅本地记录，不写入服务端）。
  /// key 为 `$server|$owner/$name#$number`。
  Map<String, List<String>> prViewedFiles = {};

  List<Repo>? repos;
  bool reposLoading = false;
  String? reposError;

  /// 当前用户加入的组织（仓库 tab 的组织入口 / 组织页）。
  List<Organization>? orgs;
  bool orgsLoading = false;
  String? orgsError;

  List<AppNotification>? notifications;
  bool notifsLoading = false;
  String? notifsError;

  /// 分配给我且仍未关闭的 Issue / PR（首页待办）。
  List<Issue>? todos;
  bool todosLoading = false;
  String? todosError;

  /// 待我评审的开放 PR（首页，仅在有人协作时出现）。
  List<Issue>? reviewRequests;
  bool reviewRequestsLoading = false;

  /// 我的仓库默认分支上检查失败的最近提交（首页 CI 失败）。
  List<CiFailure>? ciFailures;
  bool ciFailuresLoading = false;

  Dio get dio => _dio!;

  @visibleForTesting
  void debugSetDio(Dio dio) {
    _dio = dio;
  }

  Map<String, String> get authHeaders => {
        if (token.isNotEmpty) 'Authorization': 'token $token',
      };

  int get unreadCount =>
      (notifications ?? const <AppNotification>[]).where((n) => n.unread).length;

  @visibleForTesting
  Dio Function(String srv, String tok, bool trust)? debugMakeDio;

  Dio _makeDio(String srv, String tok, bool trust) {
    final f = debugMakeDio;
    if (f != null) return f(srv, tok, trust);
    // 首次安装 / 退出登录后 server 为空；Dio 不接受相对 baseUrl，
    // 这里用占位主机，等真正登录时再替换为真实服务器地址。
    final base = srv.trim().isEmpty ? 'https://gitea.invalid' : srv.trim();
    final d = Dio(BaseOptions(
      baseUrl: '$base/api/v1',
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 45),
      headers: {
        'Accept': 'application/json',
        if (tok.isNotEmpty) 'Authorization': 'token $tok',
      },
    ));
    d.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 15);
        client.badCertificateCallback = (cert, host, port) => trust;
        return client;
      },
    );
    return d;
  }

  static const Duration _secureTimeout = Duration(seconds: 3);

  Future<void> _secureWrite(String key, String value) async {
    try {
      await _secure.write(key: key, value: value).timeout(_secureTimeout);
    } catch (e) {
      debugPrint('secure storage write failed（$key）：$e');
    }
  }

  Future<void> _secureDelete(String key) async {
    try {
      await _secure.delete(key: key).timeout(_secureTimeout);
    } catch (e) {
      debugPrint('secure storage delete failed（$key）：$e');
    }
  }

  /// 启动流程：只读界面偏好与加密存储里的 Token，不信任任何本地缓存的“已登录”状态。
  /// 没有 Token 停在登录页；有 Token 时调用服务器 `/user` 尝试自动登录，
  /// 成功进首页，失败留在登录页并展示 [autoLoginError]。
  Future<void> init() async {
    String? savedToken;
    try {
      try {
        _prefs = await SharedPreferences.getInstance()
            .timeout(const Duration(seconds: 2));
      } catch (e) {
        _prefs = null;
        debugPrint('failed to initialize local preferences：$e');
      }
      final p = _prefs;
      if (p != null) {
        server = p.getString('server') ?? defaultServer;
        trustSelf = p.getBool('trustSelf') ?? true;
        allowHttp = p.getBool('allowHttp') ?? true;
        themeMode = p.getString('themeMode') ?? 'system';
        localeMode = p.getString('localeMode') ?? 'system';
        recentRepos = _parseRecents(p.getString('recentRepos'));
        searchHistory = _parseStringList(
          p.getString('searchHistory'),
          maxSearchHistory,
        );
        localReadNotifs = _parseIntSet(p.getString('localRead'));
        prViewedFiles = _parsePrViewed(p.getString('prViewed'));
        drafts = _parseDrafts(p.getString('drafts'));
        notifEnabled = p.getBool('notifEnabled') ?? false;
        notifInterval = p.getInt('notifInterval') ?? 30;
        notifQuietEnabled = p.getBool('notifQuietEnabled') ?? false;
        notifQuietStart = p.getInt('notifQuietStart') ?? 22 * 60;
        notifQuietEnd = p.getInt('notifQuietEnd') ?? 7 * 60;
      }
      // 偏好已读取：让启动页立即按保存的主题 / 语言刷新，不必等 Token 校验结束。
      notifyListeners();

      // Token 只存在系统加密存储（flutter_secure_storage，Android 上由 Keystore 保护）。
      try {
        savedToken = await _secure.read(key: 'token').timeout(_secureTimeout);
      } catch (e) {
        debugPrint('failed to read secure storage：$e');
        autoLoginError = L10n.t('core.sessionReadStoredLoginFailed');
      }
      try {
        accounts = _parseAccounts(
          await _secure.read(key: 'accounts').timeout(_secureTimeout),
        );
      } catch (_) {
        accounts = [];
      }
      _dio = _makeDio(server, '', trustSelf);
      // 有保存的 Token 时在启动页内完成自动登录：成功直接进首页，失败进登录页报错。
      // `/user` 请求带超时，不会无限卡在启动页。
      if (savedToken != null && savedToken.isNotEmpty) {
        await _autoLogin(savedToken);
      }
    } catch (e) {
      debugPrint('initialization failed：$e');
    } finally {
      ready = true;
      autoLoggingIn = false;
      _dio ??= _makeDio(server, token, trustSelf);
      notifyListeners();
    }
  }

  /// 供 WorkManager 后台 isolate 使用：只读取已保存的服务器、Token 与证书偏好，
  /// 不修改界面状态；缺少必要信息时返回 null。
  static Future<Session?> loadForBackground() async {
    try {
      final s = Session();
      final prefs = await SharedPreferences.getInstance();
      s._prefs = prefs;
      final token = await s._secure.read(key: 'token').timeout(_secureTimeout);
      final server = prefs.getString('server') ?? '';
      if (token == null || token.isEmpty || server.isEmpty) return null;
      s.server = server;
      s.token = token;
      s.trustSelf = prefs.getBool('trustSelf') ?? true;
      s.allowHttp = prefs.getBool('allowHttp') ?? true;
      s._dio = s._makeDio(server, token, s.trustSelf);
      s.loggedIn = true;
      final userRaw = prefs.getString('user');
      if (userRaw != null && userRaw.isNotEmpty) {
        try {
          s.user = GiteaUser.fromJson(asMap(jsonDecode(userRaw)));
        } catch (_) {}
      }
      return s;
    } catch (_) {
      return null;
    }
  }

  /// 用已保存的 Token 向服务器确认身份；只有 `/user` 成功才算已登录。
  Future<void> _autoLogin(String savedToken) async {
    autoLoggingIn = true;
    autoLoginError = null;
    notifyListeners();
    final d = _makeDio(server, savedToken, trustSelf);
    try {
      final r = await d
          .get('/user')
          .timeout(const Duration(seconds: 10));
      final u = GiteaUser.fromJson(asMap(r.data));
      token = savedToken;
      _dio = d;
      user = u;
      serverVersion = '';
      try {
        serverVersion = await api.version()
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
      loggedIn = true;
      autoLoginError = null;
      final p = _prefs;
      if (p != null) {
        await p.setString('server', server);
        await p.setBool('trustSelf', trustSelf);
        await p.setBool('allowHttp', allowHttp);
        await p.setString('user', jsonEncode(u.toJson()));
        await p.setString('serverVersion', serverVersion);
      }
      await _rememberCurrentAccount();
      notifyListeners();
      onNotificationPrefsChanged?.call();
      unawaited(refreshRepos(silent: true));
      unawaited(refreshOrgs());
      unawaited(refreshNotifications());
      unawaited(refreshTodos());
    } on DioException catch (e) {
      final err = mapDioError(e);
      token = '';
      user = null;
      loggedIn = false;
      _dio = _makeDio(server, '', trustSelf);
      if (err.status == 401 || err.status == 403) {
        await _secureDelete('token');
        autoLoginError = L10n.t('core.sessionSavedLoginExpired');
      } else {
        autoLoginError = L10n.t(
          'core.sessionAutoLoginFailed',
          {'message': err.message},
        );
      }
    } on TimeoutException {
      token = '';
      user = null;
      loggedIn = false;
      _dio = _makeDio(server, '', trustSelf);
      autoLoginError = L10n.t('core.sessionAutoLoginTimeout');
    } catch (e) {
      token = '';
      user = null;
      loggedIn = false;
      _dio = _makeDio(server, '', trustSelf);
      autoLoginError = L10n.t('core.sessionAutoLoginFailed', {'message': e});
    } finally {
      autoLoggingIn = false;
      notifyListeners();
    }
  }

  /// 登录页「重试」：重新读取已保存的 Token 再尝试自动登录。
  Future<void> retryAutoLogin() async {
    if (autoLoggingIn) return;
    String? savedToken;
    try {
      savedToken = await _secure.read(key: 'token').timeout(_secureTimeout);
    } catch (e) {
      autoLoginError = L10n.t('core.sessionReadStoredLoginFailed');
      notifyListeners();
      return;
    }
    if (savedToken == null || savedToken.isEmpty) {
      autoLoginError = L10n.t('core.sessionNoSavedLogin');
      notifyListeners();
      return;
    }
    await _autoLogin(savedToken);
  }

  Future<void> login({
    required String serverUrl,
    required String tokenValue,
    required bool trust,
    required bool allow,
  }) async {
    final raw = serverUrl.trim();
    if (raw.isEmpty) throw ApiException(L10n.t('core.sessionServerRequired'));
    final t = tokenValue.trim();
    if (t.isEmpty) {
      throw ApiException(L10n.t('core.sessionTokenRequired'));
    }

    // 未写协议时优先 HTTPS；失败且允许明文时再回退 HTTP。
    final explicitScheme =
        raw.startsWith('http://') || raw.startsWith('https://');
    final candidates = <String>[
      explicitScheme ? raw : 'https://$raw',
      if (!explicitScheme && allow) 'http://$raw',
    ];

    String? s;
    Dio? testDio;
    GiteaUser? u;
    ApiException? lastError;
    for (var i = 0; i < candidates.length; i++) {
      var c = candidates[i];
      while (c.endsWith('/')) {
        c = c.substring(0, c.length - 1);
      }
      final uri = Uri.tryParse(c);
      if (uri == null || uri.host.isEmpty) {
        throw ApiException(L10n.t('core.sessionInvalidServerUrl'));
      }
      if (uri.scheme == 'http' && !allow) {
        final err = ApiException(L10n.t('core.sessionHttpNotAllowed'));
        if (explicitScheme) throw err;
        lastError = err;
        continue;
      }
      final d = _makeDio(c, t, trust);
      try {
        final r = await d.get('/user');
        s = c;
        testDio = d;
        u = GiteaUser.fromJson(asMap(r.data));
        break;
      } on DioException catch (e) {
        lastError = mapDioError(e);
      } catch (e) {
        lastError = ApiException(
          L10n.t('core.sessionConnectFailed', {'e': e}),
        );
      }
    }
    if (s == null || testDio == null || u == null) {
      throw lastError ?? ApiException(L10n.t('core.sessionConnectFailedShort'));
    }

    server = s;
    token = t;
    trustSelf = trust;
    allowHttp = allow;
    _dio = testDio;
    cache.clear();
    user = u;
    try {
      serverVersion = await api.version();
    } catch (_) {
      serverVersion = '';
    }
    loggedIn = true;
    capabilities.reset();
    repos = null;
    orgs = null;
    reposError = null;
    orgsError = null;
    notifications = null;
    notifsError = null;
    todos = null;
    todosError = null;
    reviewRequests = null;
    ciFailures = null;
    recentRepos = [];
    localReadNotifs = {};
    prViewedFiles = {};
    await _clearDrafts();

    await _secureWrite('token', token);
    final p = _prefs;
    if (p != null) {
      await p.setString('server', server);
      await p.setBool('trustSelf', trustSelf);
      await p.setBool('allowHttp', allowHttp);
      await p.setString('user', jsonEncode(u.toJson()));
      await p.setString('serverVersion', serverVersion);
      await p.remove('recentRepos');
      await p.remove('localRead');
      await p.remove('prViewed');
    }
    autoLoginError = null;
    await _rememberCurrentAccount();
    notifyListeners();
    onNotificationPrefsChanged?.call();
    unawaited(refreshRepos(silent: true));
    unawaited(refreshOrgs());
    unawaited(refreshNotifications());
    unawaited(refreshTodos());
  }

  Future<void> logout() async {
    final currentId = activeAccountId;
    if (currentId != null) {
      accounts = accounts.where((a) => a.id != currentId).toList();
      await _saveAccounts();
    }
    activeAccountId = null;
    loggedIn = false;
    cache.clear();
    capabilities.reset();
    user = null;
    token = '';
    serverVersion = '';
    repos = null;
    orgs = null;
    reposError = null;
    orgsError = null;
    notifications = null;
    notifsError = null;
    todos = null;
    todosError = null;
    localReadNotifs = {};
    prViewedFiles = {};
    recentRepos = [];
    await _clearDrafts();
    await _secureDelete('token');
    final p = _prefs;
    if (p != null) {
      await p.remove('user');
      await p.remove('serverVersion');
      await p.remove('localRead');
      await p.remove('prViewed');
      await p.remove('recentRepos');
    }
    _dio = _makeDio(server, '', trustSelf);
    notifyListeners();
    onNotificationPrefsChanged?.call();
  }

  /// 切换到已保存的另一个账号（多实例 / 多账号）：先验证 Token，再切换状态。
  Future<void> switchAccount(String id) async {
    SavedAccount? acc;
    for (final a in accounts) {
      if (a.id == id) {
        acc = a;
        break;
      }
    }
    if (acc == null) throw ApiException(L10n.t('core.sessionAccountNotFound'));
    final d = _makeDio(acc.server, acc.token, acc.trustSelf);
    GiteaUser u;
    try {
      final r = await d.get('/user');
      u = GiteaUser.fromJson(asMap(r.data));
    } on DioException catch (e) {
      throw mapDioError(e);
    } catch (e) {
      throw ApiException(
        L10n.t('core.sessionSwitchAccountFailed', {'e': e}),
      );
    }

    server = acc.server;
    token = acc.token;
    trustSelf = acc.trustSelf;
    allowHttp = acc.allowHttp;
    _dio = d;
    cache.clear();
    capabilities.reset();
    user = u;
    activeAccountId = acc.id;
    loggedIn = true;
    repos = null;
    orgs = null;
    reposError = null;
    orgsError = null;
    notifications = null;
    notifsError = null;
    todos = null;
    todosError = null;
    reviewRequests = null;
    ciFailures = null;
    recentRepos = [];
    localReadNotifs = {};
    prViewedFiles = {};
    await _clearDrafts();
    try {
      serverVersion = await api.version();
    } catch (_) {
      serverVersion = '';
    }
    await _secureWrite('token', token);
    final p = _prefs;
    if (p != null) {
      await p.setString('server', server);
      await p.setBool('trustSelf', trustSelf);
      await p.setBool('allowHttp', allowHttp);
      await p.setString('user', jsonEncode(u.toJson()));
      await p.setString('serverVersion', serverVersion);
      await p.remove('recentRepos');
      await p.remove('localRead');
      await p.remove('prViewed');
    }
    accounts = [
      for (final a in accounts)
        a.id == acc.id
            ? a.copyWith(token: token, name: u.fullName, avatarUrl: u.avatarUrl)
            : a,
    ];
    await _saveAccounts();
    notifyListeners();
    onNotificationPrefsChanged?.call();
    unawaited(refreshRepos(silent: true));
    unawaited(refreshOrgs());
    unawaited(refreshNotifications());
    unawaited(refreshTodos());
  }

  /// 移除已保存的账号；若移除的是当前账号则同时登出。
  Future<void> removeAccount(String id) async {
    accounts = accounts.where((a) => a.id != id).toList();
    await _saveAccounts();
    if (activeAccountId == id) {
      await logout();
      return;
    }
    notifyListeners();
  }

  Future<void> _rememberCurrentAccount() async {
    final u = user;
    if (u == null || token.isEmpty || server.isEmpty) return;
    final acc = SavedAccount(
      server: server,
      token: token,
      login: u.login,
      name: u.fullName,
      avatarUrl: u.avatarUrl,
      trustSelf: trustSelf,
      allowHttp: allowHttp,
    );
    accounts = [...accounts.where((a) => a.id != acc.id), acc];
    activeAccountId = acc.id;
    await _saveAccounts();
  }

  Future<void> _saveAccounts() async {
    await _secureWrite(
      'accounts',
      jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );
  }

  List<SavedAccount> _parseAccounts(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list
            .map((e) => SavedAccount.fromJson(asMap(e)))
            .where((a) => a.server.isNotEmpty && a.token.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  String get effectiveLang {
    if (localeMode == 'zh' || localeMode == 'en') return localeMode;
    final code = ui.PlatformDispatcher.instance.locale.languageCode;
    return code == 'zh' ? 'zh' : 'en';
  }

  Future<void> setLocaleMode(String mode) async {
    if (mode != 'system' && mode != 'zh' && mode != 'en') return;
    localeMode = mode;
    await _prefs?.setString('localeMode', mode);
    notifyListeners();
  }

  Future<void> setThemeMode(String mode) async {
    themeMode = mode;
    await _prefs?.setString('themeMode', mode);
    notifyListeners();
  }

  Future<void> setNotifEnabled(bool v) async {
    notifEnabled = v;
    await _prefs?.setBool('notifEnabled', v);
    notifyListeners();
    onNotificationPrefsChanged?.call();
  }

  Future<void> setNotifInterval(int minutes) async {
    final m = [15, 30, 60].contains(minutes) ? minutes : 30;
    notifInterval = m;
    await _prefs?.setInt('notifInterval', m);
    notifyListeners();
    onNotificationPrefsChanged?.call();
  }

  Future<void> setNotifQuietEnabled(bool v) async {
    notifQuietEnabled = v;
    await _prefs?.setBool('notifQuietEnabled', v);
    notifyListeners();
  }

  Future<void> setNotifQuiet(int startMinutes, int endMinutes) async {
    notifQuietStart = startMinutes.clamp(0, 24 * 60 - 1);
    notifQuietEnd = endMinutes.clamp(0, 24 * 60 - 1);
    await _prefs?.setInt('notifQuietStart', notifQuietStart);
    await _prefs?.setInt('notifQuietEnd', notifQuietEnd);
    notifyListeners();
  }

  Future<void> setTrustSelf(bool v) async {
    trustSelf = v;
    await _prefs?.setBool('trustSelf', v);
    await _syncCurrentAccount();
    _dio = _makeDio(server, token, trustSelf);
    notifyListeners();
  }

  Future<void> setAllowHttp(bool v) async {
    allowHttp = v;
    await _prefs?.setBool('allowHttp', v);
    await _syncCurrentAccount();
    notifyListeners();
  }

  /// 把当前会话的证书 / 明文开关回写到已保存账号条目，避免切换账号后丢设置。
  Future<void> _syncCurrentAccount() async {
    final id = activeAccountId;
    if (id == null) return;
    accounts = [
      for (final a in accounts)
        a.id == id
            ? a.copyWith(trustSelf: trustSelf, allowHttp: allowHttp)
            : a,
    ];
    await _saveAccounts();
  }

  Future<void> recordRecent(Repo r) async {
    recentRepos = [r, ...recentRepos.where((x) => x.fullName != r.fullName)];
    if (recentRepos.length > 8) recentRepos = recentRepos.sublist(0, 8);
    await _prefs?.setString(
      'recentRepos',
      jsonEncode(recentRepos.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> clearRecents() async {
    recentRepos = [];
    await _prefs?.setString('recentRepos', '[]');
    notifyListeners();
  }

  /// 记录一次全局搜索：去重并置顶，最多保留 12 条。输入防抖不调用此方法。
  Future<void> recordSearch(String q) async {
    final v = q.trim();
    if (v.isEmpty) return;
    searchHistory = [
      v,
      ...searchHistory.where((e) => e != v),
    ];
    if (searchHistory.length > maxSearchHistory) {
      searchHistory = searchHistory.sublist(0, maxSearchHistory);
    }
    await _prefs?.setString('searchHistory', jsonEncode(searchHistory));
    notifyListeners();
  }

  Future<void> clearSearchHistory() async {
    searchHistory = [];
    await _prefs?.remove('searchHistory');
    notifyListeners();
  }

  Future<void> refreshRepos({bool silent = false}) async {
    if (!loggedIn) return;
    if (reposLoading) return;
    reposLoading = true;
    if (!silent) reposError = null;
    notifyListeners();
    try {
      final list = await api.userRepos();
      list.sort((a, b) =>
          (b.updatedAt ?? DateTime(1970)).compareTo(a.updatedAt ?? DateTime(1970)));
      repos = list;
      reposError = null;
      orgsError = null;
    } on ApiException catch (e) {
      reposError = e.message;
    } catch (e) {
      reposError = L10n.t('core.sessionLoadReposFailed', {'e': e});
    }
    reposLoading = false;
    notifyListeners();
  }

  Future<void> refreshOrgs() async {
    if (!loggedIn || orgsLoading) return;
    orgsLoading = true;
    orgsError = null;
    notifyListeners();
    try {
      final list = await api.userOrgs();
      list.sort((a, b) => a.login.toLowerCase().compareTo(b.login.toLowerCase()));
      orgs = list;
      orgsError = null;
    } on ApiException catch (e) {
      orgsError = e.message;
    } catch (e) {
      orgsError = L10n.t('core.sessionLoadOrgsFailed', {'e': e});
    }
    orgsLoading = false;
    notifyListeners();
  }

  Future<void> refreshNotifications() async {
    if (!loggedIn) return;
    if (notifsLoading) return;
    notifsLoading = true;
    notifsError = null;
    notifyListeners();
    try {
      final list = await api.notifications();
      final seen = <int>{};
      final out = <AppNotification>[];
      for (final n in list) {
        if (!seen.add(n.id)) continue;
        out.add(localReadNotifs.contains(n.id) ? n.copyWith(unread: false) : n);
      }
      out.sort((a, b) =>
          (b.updatedAt ?? DateTime(1970)).compareTo(a.updatedAt ?? DateTime(1970)));
      notifications = out;
      notifsError = null;
    } on ApiException catch (e) {
      notifsError = e.message;
    } catch (e) {
      notifsError = L10n.t('core.sessionLoadNotifsFailed', {'e': e});
    }
    notifsLoading = false;
    notifyListeners();
  }

  Future<void> refreshTodos() async {
    if (!loggedIn || todosLoading) return;
    todosLoading = true;
    notifyListeners();
    try {
      final list = await api.issueSearch(
        state: 'open',
        assigned: true,
        limit: 30,
      );
      list.sort((a, b) =>
          (b.updatedAt ?? DateTime(1970)).compareTo(a.updatedAt ?? DateTime(1970)));
      todos = list;
      todosError = null;
    } on ApiException catch (e) {
      todosError = e.message;
    } catch (e) {
      todosError = L10n.t('core.sessionLoadTodosFailed', {'e': e});
    }
    todosLoading = false;
    notifyListeners();
  }

  /// 汇总「待我评审」：遍历最近 / 我的仓库（最多 8 个）的开放 PR，
  /// 找出 requested_reviewers 包含当前用户的条目。单人部署通常为空，首页自动隐藏。
  Future<void> refreshReviewRequests() async {
    if (!loggedIn || reviewRequestsLoading) return;
    reviewRequestsLoading = true;
    notifyListeners();
    final login = (user?.login ?? '').toLowerCase();
    final seen = <String>{};
    final sources = <Repo>[];
    for (final r in [...?repos, ...recentRepos]) {
      if (r.fullName.isEmpty || !seen.add(r.fullName)) continue;
      sources.add(r);
      if (sources.length >= 8) break;
    }
    final out = <Issue>[];
    try {
      for (final r in sources) {
        if (login.isEmpty) break;
        try {
          final pulls = await api.pulls(r.owner, r.name, state: 'open', limit: 30);
          for (final p in pulls) {
            if (!p.requestedReviewers.any((e) => e.toLowerCase() == login)) {
              continue;
            }
            out.add(Issue(
              number: p.number,
              title: p.title,
              body: '',
              state: p.state,
              userLogin: p.userLogin,
              userAvatar: p.userAvatar,
              labels: p.labels,
              comments: p.comments,
              createdAt: p.createdAt,
              updatedAt: p.updatedAt,
              closedAt: null,
              isPull: true,
              repoFullName: r.fullName,
            ));
          }
        } catch (_) {
          // 单个仓库不可访问 / 不支持时跳过。
        }
      }
      out.sort((a, b) =>
          (b.updatedAt ?? DateTime(1970)).compareTo(a.updatedAt ?? DateTime(1970)));
      reviewRequests = out;
    } finally {
      reviewRequestsLoading = false;
      notifyListeners();
    }
  }

  /// 汇总「CI 失败」：检查最近 / 我的仓库（最多 6 个）默认分支最新提交的合并状态。
  Future<void> refreshCiFailures() async {
    if (!loggedIn || ciFailuresLoading) return;
    if (!capabilities.supports(Cap.commitStatus)) {
      ciFailures = const [];
      notifyListeners();
      return;
    }
    ciFailuresLoading = true;
    notifyListeners();
    final seen = <String>{};
    final sources = <Repo>[];
    for (final r in [...?repos, ...recentRepos]) {
      if (r.fullName.isEmpty || !seen.add(r.fullName)) continue;
      sources.add(r);
      if (sources.length >= 6) break;
    }
    final out = <CiFailure>[];
    try {
      outer:
      for (final r in sources) {
        try {
          final commits =
              await api.commits(r.owner, r.name, ref: r.defaultBranch, limit: 1);
          if (commits.isEmpty) continue;
          final c = commits.first;
          final st = await api.commitStatus(r.owner, r.name, c.sha);
          if (st == null || !st.hasAny) continue;
          final state = st.effectiveState;
          if (state == 'failure' || state == 'error') {
            out.add(CiFailure(
              owner: r.owner,
              repo: r.name,
              repoFullName: r.fullName,
              sha: c.sha,
              title: c.title,
              state: state,
              date: c.date,
            ));
          }
        } on ApiException catch (e) {
          if (e.unsupported) {
            capabilities.markUnsupported(Cap.commitStatus);
            break outer;
          }
        } catch (_) {}
      }
      ciFailures = out;
    } finally {
      ciFailuresLoading = false;
      notifyListeners();
    }
  }

  Future<void> markRead(AppNotification n) async {
    localReadNotifs.add(n.id);
    final list = notifications;
    if (list != null) {
      notifications = [
        for (final x in list) x.id == n.id ? x.copyWith(unread: false) : x,
      ];
    }
    await _persistRead();
    notifyListeners();
    try {
      await api.markNotifRead(n.id);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    final list = notifications ?? const <AppNotification>[];
    final wasUnread = list.where((x) => x.unread).toList();
    for (final n in wasUnread) {
      localReadNotifs.add(n.id);
    }
    notifications = [for (final x in list) x.copyWith(unread: false)];
    await _persistRead();
    notifyListeners();
    try {
      await api.markAllNotifsRead();
    } catch (_) {
      for (final n in wasUnread) {
        try {
          await api.markNotifRead(n.id);
        } catch (_) {}
      }
    }
  }

  String prFileKey(String owner, String name, int number) =>
      '$server|$owner/$name#$number';

  Set<String> viewedPrFiles(String key) =>
      (prViewedFiles[key] ?? const <String>[]).toSet();

  Future<void> togglePrFileViewed(String key, String path) async {
    final set = viewedPrFiles(key);
    if (!set.add(path)) {
      set.remove(path);
    }
    prViewedFiles = {
      ...prViewedFiles,
      key: set.toList()..sort(),
    };
    await _prefs?.setString('prViewed', jsonEncode(prViewedFiles));
    notifyListeners();
  }

  Future<void> _persistRead() async {
    await _prefs?.setString('localRead', jsonEncode(localReadNotifs.toList()));
  }

  Map<String, List<String>> _parsePrViewed(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw);
      if (m is Map) {
        return m.map((k, v) => MapEntry(
              '$k',
              v is List ? v.whereType<String>().toList() : const <String>[],
            ));
      }
    } catch (_) {}
    return {};
  }

  List<String> _parseStringList(String? raw, int max) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        final out = <String>[];
        for (final e in list) {
          final s = '$e'.trim();
          if (s.isEmpty || out.contains(s)) continue;
          out.add(s);
          if (out.length >= max) break;
        }
        return out;
      }
    } catch (_) {}
    return [];
  }

  List<Repo> _parseRecents(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list.map((e) => Repo.fromJson(asMap(e))).toList();
      }
    } catch (_) {}
    return [];
  }

  Set<int> _parseIntSet(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list.map((e) => e is int ? e : int.tryParse('$e') ?? -1).where((e) => e >= 0).toSet();
      }
    } catch (_) {}
    return {};
  }

  /// 草稿 key：按服务器 + 作用域 + 目标隔离，避免多账号 / 多仓库串稿。
  String draftKey(String scope, {String target = ''}) =>
      '$server|$scope|$target';

  String draft(String key) => drafts[key] ?? '';

  /// 保存草稿；空文本等价于清除。超过 [maxDrafts] 时丢弃最早写入的条目。
  Future<void> saveDraft(String key, String text) async {
    if (text.trim().isEmpty) {
      await clearDraft(key);
      return;
    }
    final next = <String, String>{...drafts, key: text};
    while (next.length > maxDrafts) {
      next.remove(next.keys.first);
    }
    drafts = next;
    await _prefs?.setString('drafts', jsonEncode(drafts));
  }

  Future<void> clearDraft(String key) async {
    if (!drafts.containsKey(key)) return;
    final next = <String, String>{...drafts}..remove(key);
    drafts = next;
    await _prefs?.setString('drafts', jsonEncode(drafts));
  }

  Future<void> _clearDrafts() async {
    drafts = {};
    await _prefs?.remove('drafts');
  }

  Map<String, String> _parseDrafts(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw);
      if (m is Map) {
        final out = <String, String>{};
        for (final e in m.entries) {
          final v = '${e.value}';
          if (v.trim().isEmpty) continue;
          out['${e.key}'] = v;
          if (out.length >= maxDrafts) break;
        }
        return out;
      }
    } catch (_) {}
    return {};
  }
}
