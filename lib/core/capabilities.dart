/// 服务端能力探测：对接口缺失（404/405/501）做会话级负缓存。
///
/// Gitea / Forgejo 各版本差异很大，默认乐观启用，运行时一旦遇到
/// [ApiException.unsupported] 就标记为不支持，UI 据此隐藏入口或降级。
class Capabilities {
  final Set<String> _unsupported = <String>{};

  bool supports(String feature) => !_unsupported.contains(feature);

  void markUnsupported(String feature) => _unsupported.add(feature);

  void reset() => _unsupported.clear();
}

/// 能力标识常量。
class Cap {
  static const String dueDate = 'issue.dueDate';
  static const String labels = 'issue.labels';
  static const String milestones = 'issue.milestones';
  static const String assignees = 'issue.assignees';
  static const String mergeMethods = 'pull.mergeMethods';
  static const String mergeAuto = 'pull.mergeAuto';
  static const String branchCreate = 'branch.create';
  static const String branchDelete = 'branch.delete';
  static const String review = 'pull.review';
  static const String reviewInline = 'pull.reviewInline';
  static const String reviewResolve = 'pull.reviewResolve';
  static const String reviewRequest = 'pull.reviewRequest';
  static const String commitStatus = 'commit.status';
  static const String actions = 'actions';
  static const String actionsDispatch = 'actions.dispatch';
  static const String blame = 'blame';
  static const String wiki = 'wiki';
  static const String releases = 'releases';
  static const String notifPin = 'notif.pin';
  static const String notifFilter = 'notif.filter';
}
