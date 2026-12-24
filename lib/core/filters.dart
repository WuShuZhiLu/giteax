import 'models.dart';

/// Issue / PR 列表的客户端筛选条件。
/// Gitea 各版本对 `labels` / `assignee` 查询参数的支持不一致（实测 28.5.0
/// 会忽略），因此列表先拉全量再在本地过滤，保证行为一致。
class IssueFilter {
  const IssueFilter({
    this.state = 'open',
    this.labels = const {},
    this.author = '',
    this.assignee = '',
  });

  /// open | closed | all
  final String state;

  /// 选中的标签名（AND：需同时包含全部选中标签）。
  final Set<String> labels;

  /// 作者登录名，空表示不限。
  final String author;

  /// 指派人登录名，空表示不限。
  final String assignee;

  bool get hasExtra => labels.isNotEmpty || author.isNotEmpty || assignee.isNotEmpty;

  int get extraCount =>
      labels.length + (author.isEmpty ? 0 : 1) + (assignee.isEmpty ? 0 : 1);

  IssueFilter copyWith({
    String? state,
    Set<String>? labels,
    String? author,
    String? assignee,
  }) =>
      IssueFilter(
        state: state ?? this.state,
        labels: labels ?? this.labels,
        author: author ?? this.author,
        assignee: assignee ?? this.assignee,
      );

  IssueFilter clearExtra() => IssueFilter(state: state);
}

bool _matchState(String state, IssueFilter f) {
  if (f.state == 'all') return true;
  return state == f.state;
}

bool _matchLabels(List<IssueLabel> labels, IssueFilter f) {
  if (f.labels.isEmpty) return true;
  final names = labels.map((l) => l.name).toSet();
  return f.labels.every(names.contains);
}

bool _matchPeople(String userLogin, List<String> assignees, IssueFilter f) {
  if (f.author.isNotEmpty && userLogin != f.author) return false;
  if (f.assignee.isNotEmpty && !assignees.contains(f.assignee)) return false;
  return true;
}

List<Issue> filterIssues(List<Issue> all, IssueFilter f) {
  return all
      .where((i) =>
          _matchState(i.state, f) &&
          _matchLabels(i.labels, f) &&
          _matchPeople(i.userLogin, i.assignees, f))
      .toList();
}

List<Pull> filterPulls(List<Pull> all, IssueFilter f) {
  return all
      .where((p) =>
          _matchState(p.state, f) &&
          _matchLabels(p.labels, f) &&
          _matchPeople(p.userLogin, p.assignees, f))
      .toList();
}

/// 从列表中聚合出可筛选的标签 / 作者 / 指派人选项。
class FilterFacets {
  const FilterFacets({
    required this.labels,
    required this.authors,
    required this.assignees,
  });

  final List<String> labels;
  final List<String> authors;
  final List<String> assignees;

  factory FilterFacets.fromIssues(List<Issue> list) {
    final labels = <String>{};
    final authors = <String>{};
    final assignees = <String>{};
    for (final i in list) {
      labels.addAll(i.labels.map((l) => l.name));
      if (i.userLogin.isNotEmpty) authors.add(i.userLogin);
      assignees.addAll(i.assignees);
    }
    return FilterFacets(
      labels: labels.toList()..sort(),
      authors: authors.toList()..sort(),
      assignees: assignees.toList()..sort(),
    );
  }

  factory FilterFacets.fromPulls(List<Pull> list) {
    final labels = <String>{};
    final authors = <String>{};
    final assignees = <String>{};
    for (final p in list) {
      labels.addAll(p.labels.map((l) => l.name));
      if (p.userLogin.isNotEmpty) authors.add(p.userLogin);
      assignees.addAll(p.assignees);
    }
    return FilterFacets(
      labels: labels.toList()..sort(),
      authors: authors.toList()..sort(),
      assignees: assignees.toList()..sort(),
    );
  }
}
