import 'dart:convert';
import 'dart:typed_data';

String _s(dynamic v) => v == null ? '' : v.toString();
int _i(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;
bool _b(dynamic v) => v == true;
DateTime? _dt(dynamic v) {
  if (v == null) return null;
  final s = v.toString();
  if (s.isEmpty || s.startsWith('0001-01-01')) return null;
  return DateTime.tryParse(s);
}

Map<String, dynamic> asMap(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

class GiteaUser {
  const GiteaUser({
    required this.login,
    required this.fullName,
    required this.email,
    required this.avatarUrl,
    required this.isAdmin,
  });
  final String login;
  final String fullName;
  final String email;
  final String avatarUrl;
  final bool isAdmin;

  factory GiteaUser.fromJson(Map<String, dynamic> j) => GiteaUser(
        login: _s(j['login']),
        fullName: _s(j['full_name']),
        email: _s(j['email']),
        avatarUrl: _s(j['avatar_url']),
        isAdmin: _b(j['is_admin']),
      );

  Map<String, dynamic> toJson() => {
        'login': login,
        'full_name': fullName,
        'email': email,
        'avatar_url': avatarUrl,
        'is_admin': isAdmin,
      };

  String get displayName => fullName.isNotEmpty ? fullName : login;
}

class Organization {
  const Organization({
    required this.login,
    required this.fullName,
    required this.avatarUrl,
    required this.description,
    required this.website,
    required this.location,
  });

  final String login;
  final String fullName;
  final String avatarUrl;
  final String description;
  final String website;
  final String location;

  factory Organization.fromJson(Map<String, dynamic> j) => Organization(
        login: _s(j['username'] ?? j['login'] ?? j['name']),
        fullName: _s(j['full_name']),
        avatarUrl: _s(j['avatar_url']),
        description: _s(j['description']),
        website: _s(j['website']),
        location: _s(j['location']),
      );

  String get displayName => fullName.isNotEmpty ? fullName : login;
}

class Repo {
  const Repo({
    required this.id,
    required this.name,
    required this.fullName,
    required this.owner,
    required this.ownerAvatar,
    required this.description,
    required this.isPrivate,
    required this.isFork,
    required this.empty,
    required this.language,
    required this.stars,
    required this.forks,
    required this.openIssues,
    required this.openPulls,
    required this.defaultBranch,
    required this.updatedAt,
    required this.createdAt,
    required this.htmlUrl,
    required this.topics,
  });

  final int id;
  final String name;
  final String fullName;
  final String owner;
  final String ownerAvatar;
  final String description;
  final bool isPrivate;
  final bool isFork;
  final bool empty;
  final String language;
  final int stars;
  final int forks;
  final int openIssues;
  final int openPulls;
  final String defaultBranch;
  final DateTime? updatedAt;
  final DateTime? createdAt;
  final String htmlUrl;
  final List<String> topics;

  factory Repo.fromJson(Map<String, dynamic> j) {
    final owner = asMap(j['owner']);
    final branch = _s(j['default_branch']);
    return Repo(
      id: _i(j['id']),
      name: _s(j['name']),
      fullName: _s(j['full_name']),
      owner: _s(owner['login']).isNotEmpty ? _s(owner['login']) : _s(j['owner']),
      ownerAvatar: _s(owner['avatar_url']),
      description: _s(j['description']),
      isPrivate: _b(j['private']),
      isFork: _b(j['fork']),
      empty: _b(j['empty']),
      language: _s(j['language']),
      stars: _i(j['stars_count']),
      forks: _i(j['forks_count']),
      openIssues: _i(j['open_issues_count']),
      openPulls: _i(j['open_pr_counter']),
      defaultBranch: branch.isEmpty ? 'main' : branch,
      updatedAt: _dt(j['updated_at']),
      createdAt: _dt(j['created_at']),
      htmlUrl: _s(j['html_url']),
      topics: (j['topics'] is List)
          ? (j['topics'] as List).map((e) => e.toString()).toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'full_name': fullName,
        'owner': {'login': owner, 'avatar_url': ownerAvatar},
        'description': description,
        'private': isPrivate,
        'fork': isFork,
        'empty': empty,
        'language': language,
        'stars_count': stars,
        'forks_count': forks,
        'open_issues_count': openIssues,
        'open_pr_counter': openPulls,
        'default_branch': defaultBranch,
        'updated_at': updatedAt?.toIso8601String(),
        'created_at': createdAt?.toIso8601String(),
        'html_url': htmlUrl,
        'topics': topics,
      };
}

class Branch {
  const Branch({required this.name, required this.commitId});
  final String name;
  final String commitId;

  factory Branch.fromJson(Map<String, dynamic> j) => Branch(
        name: _s(j['name']),
        commitId: _s(asMap(j['commit'])['id']),
      );
}

class TreeEntry {
  const TreeEntry({
    required this.name,
    required this.path,
    required this.type,
    required this.size,
    required this.sha,
  });
  final String name;
  final String path;
  final String type;
  final int size;
  final String sha;

  bool get isDir => type == 'dir';

  factory TreeEntry.fromJson(Map<String, dynamic> j, {String? parentPath}) {
    final name = _s(j['name']);
    final rawPath = _s(j['path']);
    final path = rawPath.isNotEmpty
        ? rawPath
        : (parentPath == null || parentPath.isEmpty ? name : '$parentPath/$name');
    return TreeEntry(
      name: name,
      path: path,
      type: _s(j['type']),
      size: _i(j['size']),
      sha: _s(j['sha']),
    );
  }
}

const imageExts = {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'ico'};

class ReadmeFile {
  const ReadmeFile(this.path, this.file);
  final String path;
  final FileData file;
}

/// 从仓库根目录条目里挑 README：忽略大小写匹配 `readme` 或 `readme.<扩展名>`，
/// 优先 Markdown，其次 rst / txt / 无扩展名等；目录不算。
TreeEntry? pickReadmeEntry(List<TreeEntry> entries) {
  final re = RegExp(r'^readme(\.[a-z0-9]+)?$', caseSensitive: false);
  const extScore = <String, int>{
    'md': 0,
    'markdown': 1,
    'mdown': 1,
    'rst': 2,
    'txt': 3,
    'adoc': 5,
    'org': 6,
    '': 4,
  };
  TreeEntry? best;
  var bestScore = 1 << 30;
  for (final e in entries) {
    if (e.isDir || !re.hasMatch(e.name)) continue;
    final lower = e.name.toLowerCase();
    final ext = lower.contains('.') ? lower.split('.').last : '';
    final score =
        (extScore[ext] ?? 7) * 2 + (e.name.startsWith('README') ? 0 : 1);
    if (score < bestScore) {
      bestScore = score;
      best = e;
    }
  }
  return best;
}
const markdownExts = {'md', 'markdown', 'mdown', 'mkd'};
const _binaryExts = {
  'pdf', 'zip', 'gz', 'tgz', 'bz2', 'xz', 'tar', '7z', 'rar', 'jar', 'apk',
  'exe', 'dll', 'so', 'dylib', 'wasm', 'o', 'a', 'class', 'pyc', 'mp3', 'mp4',
  'wav', 'flac', 'ogg', 'mov', 'avi', 'mkv', 'woff', 'woff2', 'ttf', 'otf',
  'eot', 'db', 'sqlite', 'sqlite3', 'bin', 'img', 'iso', 'doc', 'docx', 'xls',
  'xlsx', 'ppt', 'pptx', 'psd', 'sketch', 'fig',
};

List<int> _decodeBase64(String content) {
  final clean = content.replaceAll(RegExp(r'\s'), '');
  return base64Decode(clean);
}

class FileData {
  const FileData({
    required this.name,
    required this.path,
    required this.size,
    required this.bytes,
    required this.text,
    required this.isImage,
    required this.isBinary,
    required this.isMarkdown,
    required this.ext,
  });

  final String name;
  final String path;
  final int size;
  final Uint8List? bytes;
  final String text;
  final bool isImage;
  final bool isBinary;
  final bool isMarkdown;
  final String ext;

  bool get hasContent => bytes != null;
  int get lineCount => text.isEmpty ? 0 : '\n'.allMatches(text).length + 1;

  static FileData build({
    required String name,
    required String path,
    required int size,
    required List<int>? raw,
  }) {
    final ext = path.contains('.')
        ? path.split('.').last.toLowerCase()
        : '';
    final isImg = imageExts.contains(ext);
    Uint8List? bytes;
    if (raw != null) {
      bytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
    }
    var binary = _binaryExts.contains(ext);
    if (!isImg && bytes != null) {
      final n = bytes.length < 8000 ? bytes.length : 8000;
      for (var i = 0; i < n; i++) {
        if (bytes[i] == 0) {
          binary = true;
          break;
        }
      }
    }
    String text = '';
    if (bytes != null && !binary && !isImg) {
      text = utf8.decode(bytes, allowMalformed: true);
    }
    return FileData(
      name: name,
      path: path,
      size: size,
      bytes: bytes,
      text: text,
      isImage: isImg,
      isBinary: binary && !isImg,
      isMarkdown: markdownExts.contains(ext),
      ext: ext,
    );
  }

  static FileData fromContents(Map<String, dynamic> j, String path) {
    final content = _s(j['content']);
    final size = _i(j['size']);
    final name = _s(j['name']).isNotEmpty ? _s(j['name']) : path.split('/').last;
    List<int>? raw;
    if (content.isNotEmpty) {
      try {
        raw = _decodeBase64(content);
      } catch (_) {
        raw = null;
      }
    }
    return build(name: name, path: path, size: size, raw: raw);
  }
}

class IssueLabel {
  const IssueLabel({this.id = 0, required this.name, required this.color});
  final int id;
  final String name;
  final int color;

  factory IssueLabel.fromJson(Map<String, dynamic> j) {
    var hex = _s(j['color']).replaceAll('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    final v = int.tryParse(hex, radix: 16);
    return IssueLabel(
      id: _i(j['id']),
      name: _s(j['name']),
      color: v ?? 0xFF8B949E,
    );
  }
}

/// 仓库里程碑（`/repos/{o}/{r}/milestones`）。
class Milestone {
  const Milestone({
    required this.id,
    required this.title,
    required this.state,
    required this.dueDate,
  });
  final int id;
  final String title;
  final String state;
  final DateTime? dueDate;

  bool get isOpen => state != 'closed';

  factory Milestone.fromJson(Map<String, dynamic> j) => Milestone(
        id: _i(j['id']),
        title: _s(j['title']),
        state: _s(j['state']).isEmpty ? 'open' : _s(j['state']),
        dueDate: _dt(j['due_date']),
      );
}

class Comment {
  const Comment({
    required this.id,
    required this.userLogin,
    required this.userAvatar,
    required this.body,
    required this.createdAt,
  });
  final int id;
  final String userLogin;
  final String userAvatar;
  final String body;
  final DateTime? createdAt;

  factory Comment.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['user']);
    return Comment(
      id: _i(j['id']),
      userLogin: _s(u['login']),
      userAvatar: _s(u['avatar_url']),
      body: _s(j['body']),
      createdAt: _dt(j['created_at']),
    );
  }
}

/// Issue / PR 时间线事件（`/repos/{o}/{r}/issues/{n}/timeline`）。
/// `comment` 事件可直接转换为 [Comment] 复用评论卡片。
class TimelineEvent {
  const TimelineEvent({
    required this.id,
    required this.type,
    required this.userLogin,
    required this.userAvatar,
    required this.createdAt,
    required this.body,
    required this.labelName,
    required this.oldTitle,
    required this.newTitle,
    required this.assigneeLogin,
    required this.refIssueNumber,
    required this.refCommitSha,
  });

  final int id;
  final String type;
  final String userLogin;
  final String userAvatar;
  final DateTime? createdAt;
  final String body;
  final String labelName;
  final String oldTitle;
  final String newTitle;
  final String assigneeLogin;
  final int? refIssueNumber;
  final String refCommitSha;

  factory TimelineEvent.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['user']);
    final label = asMap(j['label']);
    final assignee = asMap(j['assignee']);
    final ref = j['ref_issue'];
    return TimelineEvent(
      id: _i(j['id']),
      type: _s(j['type']),
      userLogin: _s(u['login']),
      userAvatar: _s(u['avatar_url']),
      createdAt: _dt(j['created_at']),
      body: _s(j['body']),
      labelName: _s(label['name']),
      oldTitle: _s(j['old_title']),
      newTitle: _s(j['new_title']),
      assigneeLogin: _s(assignee['login']),
      refIssueNumber: ref is Map && ref['number'] != null ? _i(ref['number']) : null,
      refCommitSha: _s(j['ref_commit_sha']),
    );
  }

  Comment toComment() => Comment(
        id: id,
        userLogin: userLogin,
        userAvatar: userAvatar,
        body: body,
        createdAt: createdAt,
      );
}

class Issue {
  const Issue({
    required this.number,
    required this.title,
    required this.body,
    required this.state,
    required this.userLogin,
    required this.userAvatar,
    required this.labels,
    required this.comments,
    required this.createdAt,
    required this.updatedAt,
    required this.closedAt,
    required this.isPull,
    this.repoFullName = '',
    this.assignees = const [],
    this.milestoneId = 0,
    this.milestoneTitle = '',
    this.dueDate,
  });
  final int number;
  final String title;
  final String body;
  final String state;
  final String userLogin;
  final String userAvatar;
  final List<IssueLabel> labels;
  final int comments;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? closedAt;
  final bool isPull;

  /// 全局搜索返回的所属仓库 `owner/repo`；仓库内列表为空。
  final String repoFullName;

  /// 指派人登录名列表（来自 `assignees`，旧版无该字段时回退 `assignee`）。
  final List<String> assignees;

  /// 里程碑 id / 标题（无里程碑时 id 为 0）。
  final int milestoneId;
  final String milestoneTitle;

  /// 截止日期（`due_date`）。
  final DateTime? dueDate;

  bool get isOpen => state == 'open';

  factory Issue.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['user']);
    final ms = asMap(j['milestone']);
    return Issue(
      number: _i(j['number']),
      title: _s(j['title']),
      body: _s(j['body']),
      state: _s(j['state']).isEmpty ? 'open' : _s(j['state']),
      userLogin: _s(u['login']),
      userAvatar: _s(u['avatar_url']),
      labels: (j['labels'] is List)
          ? (j['labels'] as List)
              .map((e) => IssueLabel.fromJson(asMap(e)))
              .toList()
          : const [],
      comments: _i(j['comments']),
      createdAt: _dt(j['created_at']),
      updatedAt: _dt(j['updated_at']),
      closedAt: _dt(j['closed_at']),
      isPull: j['pull_request'] != null,
      repoFullName: _s(asMap(j['repository'])['full_name']),
      assignees: _logins(j),
      milestoneId: _i(ms['id']),
      milestoneTitle: _s(ms['title']),
      dueDate: _dt(j['due_date']),
    );
  }
}

/// 从 `assignees` 数组（或旧版单个 `assignee`）提取登录名列表。
/// [key] 可指定其他用户数组字段（如 `requested_reviewers`）。
List<String> _logins(Map<String, dynamic> j, {String key = 'assignees'}) {
  final out = <String>[];
  if (j[key] is List) {
    for (final e in j[key] as List) {
      final login = _s(asMap(e)['login']);
      if (login.isNotEmpty && !out.contains(login)) out.add(login);
    }
  }
  if (out.isEmpty && key == 'assignees') {
    final single = _s(asMap(j['assignee'])['login']);
    if (single.isNotEmpty) out.add(single);
  }
  return out;
}

class Pull {
  const Pull({
    required this.number,
    required this.title,
    required this.body,
    required this.state,
    required this.merged,
    required this.mergedAt,
    required this.userLogin,
    required this.userAvatar,
    required this.headLabel,
    required this.baseRef,
    required this.comments,
    required this.additions,
    required this.deletions,
    required this.changedFiles,
    required this.createdAt,
    required this.updatedAt,
    required this.isDraft,
    this.labels = const [],
    this.assignees = const [],
    this.milestoneId = 0,
    this.milestoneTitle = '',
    this.dueDate,
    this.mergeable = true,
    this.headSha = '',
    this.baseSha = '',
    this.requestedReviewers = const [],
  });
  final int number;
  final String title;
  final String body;
  final String state;
  final bool merged;
  final DateTime? mergedAt;
  final String userLogin;
  final String userAvatar;
  final String headLabel;
  final String baseRef;
  final int comments;
  final int additions;
  final int deletions;
  final int changedFiles;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isDraft;

  /// PR 列表项在 Gitea 28.x 也带 `labels` 与 `assignees`（旧版可能为空）。
  final List<IssueLabel> labels;
  final List<String> assignees;
  final int milestoneId;
  final String milestoneTitle;
  final DateTime? dueDate;

  /// 是否可合并（`mergeable`）；合并框与冲突提示使用。
  final bool mergeable;
  final String headSha;
  final String baseSha;

  /// 被请求评审的登录名列表（`requested_reviewers`）。
  final List<String> requestedReviewers;

  factory Pull.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['user']);
    final head = asMap(j['head']);
    final base = asMap(j['base']);
    final ms = asMap(j['milestone']);
    var headLabel = _s(head['label']);
    if (headLabel.isEmpty) {
      headLabel = _s(head['ref']).replaceFirst('refs/heads/', '');
      headLabel = headLabel.replaceFirst('refs/pull/', '');
    }
    headLabel = headLabel.replaceFirst('refs/heads/', '');
    return Pull(
      number: _i(j['number']),
      title: _s(j['title']),
      body: _s(j['body']),
      state: _s(j['state']).isEmpty ? 'open' : _s(j['state']),
      merged: _b(j['merged']) || _dt(j['merged_at']) != null,
      mergedAt: _dt(j['merged_at']),
      userLogin: _s(u['login']),
      userAvatar: _s(u['avatar_url']),
      headLabel: headLabel.isEmpty ? 'head' : headLabel,
      baseRef: _s(base['ref']).isEmpty ? 'main' : _s(base['ref']),
      comments: _i(j['comments']),
      additions: _i(j['additions']),
      deletions: _i(j['deletions']),
      changedFiles: _i(j['changed_files']),
      createdAt: _dt(j['created_at']),
      updatedAt: _dt(j['updated_at']),
      isDraft: _b(j['draft']),
      labels: (j['labels'] is List)
          ? (j['labels'] as List)
              .map((e) => IssueLabel.fromJson(asMap(e)))
              .toList()
          : const [],
      assignees: _logins(j),
      milestoneId: _i(ms['id']),
      milestoneTitle: _s(ms['title']),
      dueDate: _dt(j['due_date']),
      mergeable: j['mergeable'] == null ? true : _b(j['mergeable']),
      headSha: _s(head['sha']),
      baseSha: _s(base['sha']),
      requestedReviewers: _logins(j, key: 'requested_reviewers'),
    );
  }
}

class Commit {
  const Commit({
    required this.sha,
    required this.title,
    required this.body,
    required this.authorName,
    required this.authorLogin,
    required this.authorAvatar,
    required this.date,
    required this.additions,
    required this.deletions,
    required this.total,
    required this.fileCount,
  });
  final String sha;
  final String title;
  final String body;
  final String authorName;
  final String authorLogin;
  final String authorAvatar;
  final DateTime? date;
  final int additions;
  final int deletions;
  final int total;
  final int fileCount;

  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;
  String get authorDisplay =>
      authorLogin.isNotEmpty ? authorLogin : (authorName.isNotEmpty ? authorName : 'unknown');

  factory Commit.fromJson(Map<String, dynamic> j) {
    final commit = asMap(j['commit']);
    final author = asMap(commit['author']);
    final user = asMap(j['author']);
    final stats = asMap(j['stats']);
    final msg = _s(commit['message']).trimRight();
    final nl = msg.indexOf('\n');
    final title = nl < 0 ? msg : msg.substring(0, nl).trim();
    final body = nl < 0 ? '' : msg.substring(nl + 1).trim();
    return Commit(
      sha: _s(j['sha']),
      title: title,
      body: body,
      authorName: _s(author['name']).isNotEmpty ? _s(author['name']) : _s(author['email']),
      authorLogin: _s(user['login']),
      authorAvatar: _s(user['avatar_url']),
      date: _dt(author['date']) ?? _dt(j['created']),
      additions: _i(stats['additions']),
      deletions: _i(stats['deletions']),
      total: _i(stats['total']),
      fileCount: j['files'] is List ? (j['files'] as List).length : 0,
    );
  }
}

/// PR 评审（`/repos/{o}/{r}/pulls/{n}/reviews`）。
class PullReview {
  const PullReview({
    required this.id,
    required this.userLogin,
    required this.userAvatar,
    required this.body,
    required this.state,
    required this.commitId,
    required this.submittedAt,
    required this.stale,
  });
  final int id;
  final String userLogin;
  final String userAvatar;
  final String body;

  /// APPROVED / REQUEST_CHANGES / COMMENT / COMMENTED / PENDING / REQUEST_REVIEW
  final String state;
  final String commitId;
  final DateTime? submittedAt;
  final bool stale;

  String get normalizedState => state.toUpperCase();

  bool get isApproved => normalizedState == 'APPROVED';
  bool get isChangesRequested => normalizedState == 'REQUEST_CHANGES';
  bool get isCommented =>
      normalizedState == 'COMMENT' || normalizedState == 'COMMENTED';
  bool get isPending => normalizedState == 'PENDING';
  bool get isRequest => normalizedState == 'REQUEST_REVIEW';

  factory PullReview.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['user']);
    final body = _s(j['body']);
    var state = _s(j['state']).toUpperCase();
    if (state.isEmpty) state = body.trim().isEmpty ? 'COMMENT' : 'COMMENT';
    return PullReview(
      id: _i(j['id']),
      userLogin: _s(u['login']),
      userAvatar: _s(u['avatar_url']),
      body: body,
      state: state,
      commitId: _s(j['commit_id']),
      submittedAt: _dt(j['submitted_at']) ?? _dt(j['created_at']),
      stale: _b(j['stale']),
    );
  }
}

/// PR 行内评审评论。
class ReviewComment {
  const ReviewComment({
    required this.id,
    required this.reviewId,
    required this.userLogin,
    required this.userAvatar,
    required this.body,
    required this.path,
    required this.oldPosition,
    required this.newPosition,
    required this.commitId,
    required this.createdAt,
    required this.resolved,
  });
  final int id;
  final int reviewId;
  final String userLogin;
  final String userAvatar;
  final String body;
  final String path;
  final int oldPosition;
  final int newPosition;
  final String commitId;
  final DateTime? createdAt;
  final bool resolved;

  factory ReviewComment.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['user']);
    final oldPos = _i(j['old_position']);
    final newRaw = _i(j['new_position']);
    return ReviewComment(
      id: _i(j['id']),
      reviewId: _i(j['pull_request_review_id'] ?? j['review_id']),
      userLogin: _s(u['login']),
      userAvatar: _s(u['avatar_url']),
      body: _s(j['body']),
      path: _s(j['path']),
      oldPosition: oldPos,
      newPosition: newRaw > 0 ? newRaw : (oldPos == 0 ? _i(j['position']) : 0),
      commitId: _s(j['commit_id']),
      createdAt: _dt(j['created_at']),
      resolved: j['resolver'] != null || _b(j['resolved']),
    );
  }
}

/// 待提交的行内评论草稿（附带目标行号）。
class ReviewDraftComment {
  const ReviewDraftComment({
    required this.path,
    required this.body,
    this.oldPosition = 0,
    this.newPosition = 0,
  });
  final String path;
  final String body;
  final int oldPosition;
  final int newPosition;

  Map<String, dynamic> toJson() => {
        'path': path,
        'body': body,
        'old_position': oldPosition,
        'new_position': newPosition,
      };
}

/// 单个提交状态（`/commits/{ref}/status` 的 statuses 或 `/statuses`）。
class CommitStatus {
  const CommitStatus({
    required this.id,
    required this.context,
    required this.state,
    required this.description,
    required this.targetUrl,
    required this.createdAt,
    required this.creator,
  });
  final int id;
  final String context;
  final String state;
  final String description;
  final String targetUrl;
  final DateTime? createdAt;
  final String creator;

  bool get isSuccess => isStatusSuccess(state);
  bool get isFailure => isStatusFailure(state);

  static bool isStatusSuccess(String s) =>
      s == 'success' || s == 'passed' || s == 'passing';
  static bool isStatusFailure(String s) =>
      s == 'failure' || s == 'failed' || s == 'error' || s == 'failing';

  factory CommitStatus.fromJson(Map<String, dynamic> j) {
    final creator = asMap(j['creator']);
    final ctx = _s(j['context']);
    final desc = _s(j['description']);
    return CommitStatus(
      id: _i(j['id']),
      context: ctx.isNotEmpty ? ctx : (desc.isNotEmpty ? desc : 'status'),
      state: _s(j['status'] ?? j['state']).toLowerCase(),
      description: desc,
      targetUrl: _s(j['target_url']),
      createdAt: _dt(j['created_at']) ?? _dt(j['updated_at']),
      creator: _s(creator['login']),
    );
  }
}

/// 提交的合并状态（`GET /repos/{o}/{r}/commits/{ref}/status`）。
class CombinedStatus {
  const CombinedStatus({
    required this.state,
    required this.sha,
    required this.statuses,
  });
  final String state;
  final String sha;
  final List<CommitStatus> statuses;

  bool get hasAny => statuses.isNotEmpty;

  /// 合并状态；服务端未给出时按各状态推导：失败 > 进行中 > 成功。
  String get effectiveState {
    if (statuses.isEmpty) return '';
    if (state.isNotEmpty) return state.toLowerCase();
    if (statuses.any((s) => CommitStatus.isStatusFailure(s.state))) return 'failure';
    if (statuses.any((s) => s.state == 'pending' || s.state == 'expected')) {
      return 'pending';
    }
    if (statuses.every((s) => CommitStatus.isStatusSuccess(s.state))) return 'success';
    return statuses.first.state;
  }

  factory CombinedStatus.fromJson(Map<String, dynamic> j) {
    final raw = j['statuses'];
    final list = raw is List
        ? raw.map((e) => CommitStatus.fromJson(asMap(e))).toList()
        : <CommitStatus>[];
    var state = _s(j['state']).toLowerCase();
    if (state.isEmpty && list.isNotEmpty) {
      if (list.any((s) => CommitStatus.isStatusFailure(s.state))) {
        state = 'failure';
      } else if (list.any((s) => s.state == 'pending')) {
        state = 'pending';
      } else if (list.every((s) => CommitStatus.isStatusSuccess(s.state))) {
        state = 'success';
      }
    }
    return CombinedStatus(
      state: state,
      sha: _s(j['sha']),
      statuses: list,
    );
  }
}

/// Actions 运行记录（Gitea / Forgejo Actions API，版本差异较大）。
class ActionRun {
  const ActionRun({
    required this.id,
    required this.title,
    required this.event,
    required this.status,
    required this.conclusion,
    required this.headBranch,
    required this.headSha,
    required this.htmlUrl,
    required this.startedAt,
    required this.completedAt,
    required this.runNumber,
  });
  final int id;
  final String title;
  final String event;
  final String status;
  final String conclusion;
  final String headBranch;
  final String headSha;
  final String htmlUrl;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final int runNumber;

  bool get isDone {
    final s = status.toLowerCase();
    if (s == 'completed' || s == 'success' || s == 'failure' || s == 'cancelled' || s == 'skipped') {
      return true;
    }
    return conclusion.isNotEmpty;
  }

  bool get isActive {
    final s = status.toLowerCase();
    return s == 'in_progress' || s == 'queued' || s == 'waiting' || s == 'running' || s == 'pending';
  }

  /// 展示用状态：完成后优先 conclusion。
  String get displayState {
    final s = status.toLowerCase();
    final c = conclusion.toLowerCase();
    if (s == 'completed' || s == 'success' || s == 'failure' || s == 'cancelled' || s == 'skipped') {
      return c.isNotEmpty ? c : s;
    }
    return s;
  }

  factory ActionRun.fromJson(Map<String, dynamic> j) {
    final t = _s(j['display_title'] ?? j['title'] ?? j['name']);
    return ActionRun(
      id: _i(j['id']),
      title: t.isNotEmpty ? t : 'Run #${_i(j['id'])}',
      event: _s(j['event']),
      status: _s(j['status']).toLowerCase(),
      conclusion: _s(j['conclusion']).toLowerCase(),
      headBranch: _s(j['head_branch'] ?? asMap(j['head_branch'])['ref']),
      headSha: _s(j['head_sha']),
      htmlUrl: _s(j['html_url']),
      startedAt: _dt(j['started_at']) ?? _dt(j['run_started_at']) ?? _dt(j['created_at']),
      completedAt: _dt(j['completed_at']),
      runNumber: _i(j['index'] ?? j['run_number'] ?? j['run_attempt']),
    );
  }
}

/// 仓库工作流定义（`GET /repos/{o}/{r}/actions/workflows`）。
class ActionWorkflow {
  const ActionWorkflow({
    required this.id,
    required this.name,
    required this.path,
    required this.state,
    required this.htmlUrl,
  });

  final String id;
  final String name;
  final String path;
  final String state;
  final String htmlUrl;

  bool get isDisabled => state.toLowerCase() == 'disabled';

  /// 触发接口使用的标识；旧版本未返回 `id` 时退回工作流文件名。
  String get refId => id.isNotEmpty ? id : path.split('/').last;

  factory ActionWorkflow.fromJson(Map<String, dynamic> j) => ActionWorkflow(
        id: _s(j['id']),
        name: _s(j['name']),
        path: _s(j['path']),
        state: _s(j['state']).toLowerCase(),
        htmlUrl: _s(j['html_url']),
      );
}

class ActionJob {
  const ActionJob({
    required this.id,
    required this.runId,
    required this.name,
    required this.status,
    required this.conclusion,
    required this.startedAt,
    required this.completedAt,
    required this.runnerName,
  });
  final int id;
  final int runId;
  final String name;
  final String status;
  final String conclusion;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String runnerName;

  String get displayState {
    final s = status.toLowerCase();
    final c = conclusion.toLowerCase();
    if (s == 'completed' || s == 'success' || s == 'failure' || s == 'cancelled' || s == 'skipped') {
      return c.isNotEmpty ? c : s;
    }
    return s;
  }

  factory ActionJob.fromJson(Map<String, dynamic> j) => ActionJob(
        id: _i(j['id']),
        runId: _i(j['run_id']),
        name: _s(j['name']),
        status: _s(j['status']).toLowerCase(),
        conclusion: _s(j['conclusion']).toLowerCase(),
        startedAt: _dt(j['started_at']) ?? _dt(j['created_at']),
        completedAt: _dt(j['completed_at']),
        runnerName: _s(j['runner_name'] ?? asMap(j['runner'])['name']),
      );
}

/// Blame 的一行：归属提交 + 作者信息 + 行文本。
class BlameLine {
  const BlameLine({
    required this.sha,
    required this.authorName,
    required this.authorLogin,
    required this.authorAvatar,
    required this.date,
    required this.text,
  });
  final String sha;
  final String authorName;
  final String authorLogin;
  final String authorAvatar;
  final DateTime? date;
  final String text;

  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;
  String get authorDisplay => authorLogin.isNotEmpty
      ? authorLogin
      : (authorName.isNotEmpty ? authorName : 'unknown');
}

/// 解析服务端 blame 响应（兼容 `{lines: []}` / `{blame: []}` / 直接数组，
/// 以及 `author` / `commit.author` 等字段形态）。
List<BlameLine> parseBlame(dynamic d) {
  final raw = d is List
      ? d
      : (d is Map ? (d['lines'] ?? d['blame'] ?? d['data']) : null);
  if (raw is! List) return const [];
  final out = <BlameLine>[];
  for (final e in raw) {
    final m = asMap(e);
    final commit = asMap(m['commit']);
    final author = asMap(m['author']).isNotEmpty
        ? asMap(m['author'])
        : asMap(commit['author']);
    final user = asMap(m['user']);
    final text = _s(m['text'] ?? m['line'] ?? m['code'] ?? m['content']);
    out.add(BlameLine(
      sha: _s(m['sha'] ?? m['commit_id'] ?? commit['sha'] ?? commit['id'] ?? m['id']),
      authorName: _s(author['name'] ?? m['author_name'] ?? (m['author'] is String ? m['author'] : '')),
      authorLogin: _s(author['login'] ?? user['login'] ?? m['author_login']),
      authorAvatar: _s(author['avatar_url'] ?? user['avatar_url']),
      date: _dt(author['date'] ?? m['date'] ?? commit['created'] ?? m['created'] ?? m['created_at']),
      text: text,
    ));
  }
  return out;
}

class ReleaseAsset {
  const ReleaseAsset({
    required this.id,
    required this.name,
    required this.size,
    required this.downloadCount,
    required this.url,
  });
  final int id;
  final String name;
  final int size;
  final int downloadCount;
  final String url;

  factory ReleaseAsset.fromJson(Map<String, dynamic> j) => ReleaseAsset(
        id: _i(j['id']),
        name: _s(j['name']),
        size: _i(j['size']),
        downloadCount: _i(j['download_count']),
        url: _s(j['browser_download_url'] ?? j['url']),
      );
}

class Release {
  const Release({
    required this.id,
    required this.tagName,
    required this.name,
    required this.body,
    required this.draft,
    required this.prerelease,
    required this.createdAt,
    required this.publishedAt,
    required this.authorLogin,
    required this.authorAvatar,
    required this.assets,
    required this.htmlUrl,
  });
  final int id;
  final String tagName;
  final String name;
  final String body;
  final bool draft;
  final bool prerelease;
  final DateTime? createdAt;
  final DateTime? publishedAt;
  final String authorLogin;
  final String authorAvatar;
  final List<ReleaseAsset> assets;
  final String htmlUrl;

  String get displayTitle => name.isNotEmpty ? name : tagName;

  factory Release.fromJson(Map<String, dynamic> j) {
    final author = asMap(j['author']);
    final rawAssets = j['assets'];
    return Release(
      id: _i(j['id']),
      tagName: _s(j['tag_name']),
      name: _s(j['name']),
      body: _s(j['body']),
      draft: _b(j['draft']),
      prerelease: _b(j['prerelease']),
      createdAt: _dt(j['created_at']),
      publishedAt: _dt(j['published_at']),
      authorLogin: _s(author['login']),
      authorAvatar: _s(author['avatar_url']),
      assets: rawAssets is List
          ? rawAssets.map((e) => ReleaseAsset.fromJson(asMap(e))).toList()
          : const [],
      htmlUrl: _s(j['html_url']),
    );
  }
}

class TagEntry {
  const TagEntry({required this.name, required this.sha, required this.message});
  final String name;
  final String sha;
  final String message;

  factory TagEntry.fromJson(Map<String, dynamic> j) {
    final commit = asMap(j['commit']);
    return TagEntry(
      name: _s(j['name']),
      sha: _s(commit['sha'] ?? j['sha']),
      message: _s(commit['message']),
    );
  }
}

class WikiPage {
  const WikiPage({required this.title, required this.name, required this.htmlUrl});
  final String title;
  final String name;
  final String htmlUrl;

  factory WikiPage.fromJson(Map<String, dynamic> j) {
    final title = _s(j['title'] ?? j['page_name'] ?? j['name']);
    final name = _s(j['page_name'] ?? j['name'] ?? title);
    return WikiPage(title: title, name: name, htmlUrl: _s(j['html_url']));
  }
}

/// 首页「CI 失败」条目：仓库默认分支最新提交的检查失败。
class CiFailure {
  const CiFailure({
    required this.owner,
    required this.repo,
    required this.repoFullName,
    required this.sha,
    required this.title,
    required this.state,
    required this.date,
  });
  final String owner;
  final String repo;
  final String repoFullName;
  final String sha;
  final String title;
  final String state;
  final DateTime? date;

  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.unread,
    required this.updatedAt,
    required this.repoFullName,
    required this.repoOwner,
    required this.repoName,
    required this.subjectTitle,
    required this.subjectType,
    required this.subjectState,
    required this.kind,
    required this.number,
    required this.commitSha,
  });

  final int id;
  final bool unread;
  final DateTime? updatedAt;
  final String repoFullName;
  final String repoOwner;
  final String repoName;
  final String subjectTitle;
  final String subjectType;
  final String subjectState;

  /// issue / pull / commit / other
  final String kind;
  final int? number;
  final String? commitSha;

  AppNotification copyWith({bool? unread}) => AppNotification(
        id: id,
        unread: unread ?? this.unread,
        updatedAt: updatedAt,
        repoFullName: repoFullName,
        repoOwner: repoOwner,
        repoName: repoName,
        subjectTitle: subjectTitle,
        subjectType: subjectType,
        subjectState: subjectState,
        kind: kind,
        number: number,
        commitSha: commitSha,
      );

  factory AppNotification.fromJson(Map<String, dynamic> j) {
    final subject = asMap(j['subject']);
    final repo = asMap(j['repository']);
    final repoOwnerMap = asMap(repo['owner']);
    final repoFull = _s(repo['full_name']);
    final owner = _s(repoOwnerMap['login']);
    final name = _s(repo['name']);
    final url = _s(subject['url']);
    final type = _s(subject['type']);

    String kind = 'other';
    int? number;
    String? sha;

    final issueMatch =
        RegExp(r'/repos/([^/]+)/([^/]+)/(issues|pulls)/(\d+)').firstMatch(url);
    if (issueMatch != null) {
      kind = issueMatch.group(3) == 'pulls' ? 'pull' : 'issue';
      number = int.tryParse(issueMatch.group(4) ?? '');
    } else {
      final commitMatch = RegExp(r'/repos/[^/]+/[^/]+/commits/([0-9a-fA-F]+)').firstMatch(url);
      if (commitMatch != null) {
        kind = 'commit';
        sha = commitMatch.group(1);
      } else if (type.toLowerCase() == 'pull') {
        kind = 'pull';
      } else if (type.toLowerCase() == 'issue') {
        kind = 'issue';
      } else if (type.toLowerCase() == 'commit') {
        kind = 'commit';
      }
    }

    return AppNotification(
      id: _i(j['id']),
      unread: _b(j['unread']),
      updatedAt: _dt(j['updated_at']),
      repoFullName: repoFull.isNotEmpty ? repoFull : (owner.isNotEmpty ? '$owner/$name' : ''),
      repoOwner: owner.isNotEmpty ? owner : (repoFull.contains('/') ? repoFull.split('/').first : ''),
      repoName: name.isNotEmpty ? name : (repoFull.contains('/') ? repoFull.split('/').last : ''),
      subjectTitle: _s(subject['title']),
      subjectType: type,
      subjectState: _s(subject['state']),
      kind: kind,
      number: number,
      commitSha: sha,
    );
  }
}
