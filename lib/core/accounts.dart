/// 已保存的账号（一个实例 + 一个 Token）。
/// 列表整体以 JSON 存在 `flutter_secure_storage` 的 `accounts` 键下。
class SavedAccount {
  const SavedAccount({
    required this.server,
    required this.token,
    required this.login,
    this.name = '',
    this.avatarUrl = '',
    this.trustSelf = true,
    this.allowHttp = true,
  });

  final String server;
  final String token;
  final String login;
  final String name;
  final String avatarUrl;
  final bool trustSelf;
  final bool allowHttp;

  /// 同一实例同一账号视为一条记录（重新登录时覆盖 Token）。
  String get id => '$server#$login';

  SavedAccount copyWith({
    String? token,
    String? name,
    String? avatarUrl,
    bool? trustSelf,
    bool? allowHttp,
  }) =>
      SavedAccount(
        server: server,
        token: token ?? this.token,
        login: login,
        name: name ?? this.name,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        trustSelf: trustSelf ?? this.trustSelf,
        allowHttp: allowHttp ?? this.allowHttp,
      );

  Map<String, dynamic> toJson() => {
        'server': server,
        'token': token,
        'login': login,
        'name': name,
        'avatarUrl': avatarUrl,
        'trustSelf': trustSelf,
        'allowHttp': allowHttp,
      };

  factory SavedAccount.fromJson(Map<String, dynamic> j) => SavedAccount(
        server: '${j['server'] ?? ''}',
        token: '${j['token'] ?? ''}',
        login: '${j['login'] ?? ''}',
        name: '${j['name'] ?? ''}',
        avatarUrl: '${j['avatarUrl'] ?? ''}',
        trustSelf: j['trustSelf'] is bool ? j['trustSelf'] as bool : true,
        allowHttp: j['allowHttp'] is bool ? j['allowHttp'] as bool : true,
      );
}
