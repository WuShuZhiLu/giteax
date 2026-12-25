import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/capabilities.dart';
import '../core/filters.dart';
import '../core/l10n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/ci_status.dart';
import '../widgets/common.dart';
import '../widgets/issue_filter_sheet.dart';
import '../widgets/markdown_view.dart';
import '../widgets/paged_list.dart';
import '../widgets/readme_preview.dart';

Future<String?> pickBranch(
  BuildContext context,
  Session s,
  String owner,
  String name,
  String current, {
  String? defaultBranch,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _BranchSheet(
      session: s,
      owner: owner,
      name: name,
      current: current,
      defaultBranch: defaultBranch,
    ),
  );
}

class _BranchSheet extends StatefulWidget {
  const _BranchSheet({
    required this.session,
    required this.owner,
    required this.name,
    required this.current,
    this.defaultBranch,
  });

  final Session session;
  final String owner;
  final String name;
  final String current;
  final String? defaultBranch;

  @override
  State<_BranchSheet> createState() => _BranchSheetState();
}

class _BranchSheetState extends State<_BranchSheet> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<List<dynamic>> _fetch() => Future.wait<dynamic>([
        widget.session.api.branches(widget.owner, widget.name),
        // 标签是增强项：旧版或不支持时不影响分支列表
        widget.session.api.tags(widget.owner, widget.name).catchError((_) => <String>[]),
      ]);

  void _reload() {
    setState(() {
      _future = _fetch();
    });
  }

  Future<void> _createBranch() async {
    final sug = 'feature/';
    final ctl = TextEditingController(text: sug);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('branch.newTitle', {'ref': widget.current})),
        content: TextField(
          key: const ValueKey('new-branch-field'),
          controller: ctl,
          autofocus: true,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 13.5),
          decoration: InputDecoration(
            hintText: t('branch.nameHint'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('branch.new')),
          ),
        ],
      ),
    );
    final branchName = ctl.text.trim();
    if (ok != true || branchName.isEmpty) {
      if (ok == true && mounted) showToast(context, t('branch.nameRequired'));
      return;
    }
    try {
      await widget.session.api.createBranch(
        widget.owner,
        widget.name,
        branchName,
        from: widget.current,
      );
      widget.session.cache.clear();
      if (mounted) {
        showToast(context, t('branch.created'));
        Navigator.of(context).pop(branchName);
      }
    } on ApiException catch (e) {
      if (e.unsupported) {
        widget.session.capabilities.markUnsupported(Cap.branchCreate);
      }
      if (mounted) {
        setState(() {});
        showToast(context, t('detail.operationFailed', {'error': e.message}));
      }
    } catch (e) {
      if (mounted) {
        showToast(context, t('detail.operationFailed', {'error': '$e'}));
      }
    }
  }

  Future<void> _deleteBranch(String branch, String? defaultRef) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('branch.delete')),
        content: Text(t('branch.deleteConfirm', {'branch': branch})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.session.api.deleteBranch(widget.owner, widget.name, branch);
      widget.session.cache.clear();
      if (!mounted) return;
      showToast(context, t('branch.deleted'));
      if (branch == widget.current && defaultRef != null) {
        Navigator.of(context).pop(defaultRef);
        return;
      }
      _reload();
    } on ApiException catch (e) {
      if (e.unsupported) {
        widget.session.capabilities.markUnsupported(Cap.branchDelete);
      }
      if (mounted) {
        setState(() {});
        showToast(context, t('detail.operationFailed', {'error': e.message}));
      }
    } catch (e) {
      if (mounted) {
        showToast(context, t('detail.operationFailed', {'error': '$e'}));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final s = widget.session;
    final canCreate = s.capabilities.supports(Cap.branchCreate);
    final canDelete = s.capabilities.supports(Cap.branchDelete);
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 10, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t('repo.pickRefTitle'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.text),
                  ),
                ),
                if (canCreate)
                  TextButton.icon(
                    key: const ValueKey('branch-create'),
                    onPressed: _createBranch,
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(t('branch.new')),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: c.border),
          Expanded(
            child: FutureBuilder<List<dynamic>>(
              future: _future,
              builder: (ctx, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const LoadingView();
                }
                if (snap.hasError) {
                  final e = snap.error;
                  return ErrorView(
                    message: e is ApiException
                        ? e.message
                        : t('repo.branchesLoadFailed', {'error': e}),
                    onRetry: _reload,
                  );
                }
                final branches = snap.data![0] as List<Branch>;
                final tags = snap.data![1] as List<String>;
                if (branches.isEmpty && tags.isEmpty) {
                  return EmptyView(
                    icon: Icons.commit,
                    text: t('repo.noBranchesOrTags'),
                  );
                }
                final defaultRef = widget.defaultBranch ??
                    (branches.any((b) => b.name == 'main')
                        ? 'main'
                        : (branches.any((b) => b.name == 'master') ? 'master' : null));
                final rows = <Widget>[];
                for (final b in branches) {
                  final isDefault = b.name == defaultRef;
                  rows.add(_refTile(
                    ctx,
                    b.name,
                    b.name == widget.current,
                    trailing: canDelete && !isDefault
                        ? IconButton(
                            key: ValueKey('branch-delete-${b.name}'),
                            tooltip: t('branch.delete'),
                            visualDensity: VisualDensity.compact,
                            icon: Icon(Icons.delete_outline, size: 17, color: c.muted),
                            onPressed: () => _deleteBranch(b.name, defaultRef),
                          )
                        : null,
                  ));
                }
                if (tags.isNotEmpty) {
                  rows.add(Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                    child: Text(
                      t('repo.tags'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.muted,
                      ),
                    ),
                  ));
                  for (final tag in tags) {
                    rows.add(_refTile(ctx, tag, tag == widget.current, icon: Icons.sell_outlined));
                  }
                }
                return ListView(
                  children: withDividers(rows, c.border),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Widget _refTile(BuildContext ctx, String ref, bool selected,
    {IconData? icon, Widget? trailing}) {
  final c = ctx.gc;
  return ListTile(
    dense: true,
    leading: icon == null ? null : Icon(icon, size: 16, color: c.muted),
    title: Text(
      ref,
      style: TextStyle(
        fontFamily: 'monospace',
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
    trailing: trailing ?? (selected ? Icon(Icons.check, size: 18, color: c.accent) : null),
    onTap: () => Navigator.pop(ctx, ref),
  );
}

class RepoPage extends ConsumerStatefulWidget {
  const RepoPage({
    super.key,
    required this.owner,
    required this.name,
    this.initialTab = 'code',
  });

  final String owner;
  final String name;
  final String initialTab;

  @override
  ConsumerState<RepoPage> createState() => _RepoPageState();
}

class _RepoPageState extends ConsumerState<RepoPage> {
  Repo? _repo;
  bool _loading = true;
  String? _error;
  String? _ref;
  bool _recentSaved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ref.read(sessionProvider).api.repo(widget.owner, widget.name);
      if (!mounted) return;
      setState(() {
        _repo = r;
        _ref ??= r.defaultBranch;
        _loading = false;
      });
      final s = ref.read(sessionProvider);
      if (!_recentSaved) {
        _recentSaved = true;
        s.recordRecent(r);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  int _tabIndex(String t) {
    switch (t) {
      case 'commits':
        return 1;
      case 'issues':
        return 2;
      case 'prs':
        return 3;
      case 'about':
        return 4;
      default:
        return 0;
    }
  }

  Future<void> _pick(String current) async {
    final b = await pickBranch(
      context,
      ref.read(sessionProvider),
      widget.owner,
      widget.name,
      current,
      defaultBranch: _repo?.defaultBranch,
    );
    if (b != null && b != current && mounted) {
      setState(() => _ref = b);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final repo = _repo;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              repo?.name ?? widget.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
            Text(
              repo?.owner ?? widget.owner,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: c.muted,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('repo-more'),
            tooltip: t('common.more'),
            onSelected: (v) {
              final base = '/repo/${widget.owner}/${widget.name}';
              if (v == 'actions') context.push('$base/actions');
              if (v == 'releases') context.push('$base/releases');
              if (v == 'wiki') context.push('$base/wiki');
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'actions',
                child: Row(
                  children: [
                    Icon(Icons.play_circle_outline, size: 18, color: c.muted),
                    const SizedBox(width: 10),
                    Text(t('actions.title')),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'releases',
                child: Row(
                  children: [
                    Icon(Icons.new_releases_outlined, size: 18, color: c.muted),
                    const SizedBox(width: 10),
                    Text(t('releases.title')),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'wiki',
                child: Row(
                  children: [
                    Icon(Icons.menu_book_outlined, size: 18, color: c.muted),
                    const SizedBox(width: 10),
                    Text(t('wiki.title')),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: repo == null
          ? (_loading
              ? const LoadingView()
              : ErrorView(message: _error ?? t('repo.loadFailed'), onRetry: _load))
          : _body(context, c, repo),
    );
  }

  Widget _body(BuildContext context, GiteaxColors c, Repo repo) {
    final branch = _ref ?? repo.defaultBranch;
    final meta = TextStyle(fontSize: 11.5, color: c.muted);
    return DefaultTabController(
      length: 5,
      initialIndex: _tabIndex(widget.initialTab),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (repo.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      repo.description,
                      style: TextStyle(fontSize: 13, color: c.muted, height: 1.45),
                    ),
                  ),
                Row(
                  children: [
                    if (repo.language.isNotEmpty) ...[
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: langColor(repo.language),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(repo.language, style: meta),
                      const SizedBox(width: 12),
                    ],
                    Icon(Icons.star_border, size: 14, color: c.muted),
                    const SizedBox(width: 3),
                    Text('${repo.stars}', style: meta),
                    const SizedBox(width: 12),
                    Icon(Icons.call_split, size: 14, color: c.muted),
                    const SizedBox(width: 3),
                    Text('${repo.forks}', style: meta),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        t('repo.updatedAt', {'time': timeAgo(repo.updatedAt)}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: meta,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: c.text,
            unselectedLabelColor: c.muted,
            indicatorColor: c.orange,
            indicatorWeight: 2,
            dividerColor: c.border,
            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            labelPadding: const EdgeInsets.symmetric(horizontal: 8),
            tabs: [
              Tab(text: t('repo.tab.code')),
              Tab(text: t('repo.tab.commits')),
              const Tab(text: 'Issues'),
              const Tab(text: 'PR'),
              Tab(text: t('repo.tab.about')),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                CodeTab(
                  key: ValueKey('code-$branch'),
                  owner: widget.owner,
                  name: widget.name,
                  repo: repo,
                  branch: branch,
                  onPickBranch: () => _pick(branch),
                ),
                CommitsTab(
                  key: ValueKey('commits-$branch'),
                  owner: widget.owner,
                  name: widget.name,
                  branch: branch,
                  onPickBranch: () => _pick(branch),
                ),
                IssuesTab(owner: widget.owner, name: widget.name),
                PrsTab(owner: widget.owner, name: widget.name),
                AboutTab(
                  owner: widget.owner,
                  name: widget.name,
                  repo: repo,
                  branch: branch,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* ------------------------------- Code tab ------------------------------- */

class CodeTab extends ConsumerStatefulWidget {
  const CodeTab({
    super.key,
    required this.owner,
    required this.name,
    required this.repo,
    required this.branch,
    required this.onPickBranch,
  });

  final String owner;
  final String name;
  final Repo repo;
  final String branch;
  final VoidCallback onPickBranch;

  @override
  ConsumerState<CodeTab> createState() => _CodeTabState();
}

class _CodeTabState extends ConsumerState<CodeTab> {
  List<TreeEntry>? _entries;
  Commit? _last;
  FileData? _readme;
  String? _readmePath;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    final s = ref.read(sessionProvider);
    if (refresh) s.cache.clear();
    final api = s.api;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        api.contents(widget.owner, widget.name, '', ref: widget.branch),
        api.commits(widget.owner, widget.name, ref: widget.branch, page: 1, limit: 1),
        api.readme(widget.owner, widget.name, ref: widget.branch),
      ]);
      if (!mounted) return;
      final cs = results[1] as List<Commit>;
      final readme = results[2] as ReadmeFile?;
      setState(() {
        _entries = results[0] as List<TreeEntry>;
        _last = cs.isEmpty ? null : cs.first;
        _readme = readme?.file;
        _readmePath = readme?.path;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    if (_loading && _entries == null) return const SkeletonView(rows: 5);
    if (_error != null && _entries == null) {
      return ErrorView(message: _error!, onRetry: () => _load());
    }
    final entries = [...?_entries]
      ..sort((a, b) {
        if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: BranchChip(
                    name: widget.branch,
                    onTap: widget.onPickBranch,
                  ),
                ),
              ),
              IconButton(
                tooltip: t('repo.searchFiles'),
                visualDensity: VisualDensity.compact,
                iconSize: 19,
                color: c.muted,
                icon: const Icon(Icons.find_in_page_outlined),
                onPressed: () => context.push(
                  fileSearchRoute(widget.owner, widget.name, widget.branch),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_last != null) _commitCard(context, _last!),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            InfoNote(t('repo.emptyRepo'))
          else
            CardBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: withDividers(
                  entries.map((e) => _entryRow(context, e)).toList(),
                  c.border,
                ),
              ),
            ),
          if (_readme != null && _readmePath != null) ...[
            SectionHeader(
              _readmePath!,
              trailing: TextButton(
                onPressed: () => _openReadme(context),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(
                  t('repo.viewFull'),
                  style: TextStyle(color: c.accent),
                ),
              ),
            ),
            ReadmePreviewCard(
              text: _readme!.text,
              onOpen: () => _openReadme(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _commitCard(BuildContext context, Commit commit) {
    final c = context.gc;
    return CardBox(
      onTap: () => context.push(commitRoute(widget.owner, widget.name, commit.sha)),
      child: Row(
        children: [
          NetAvatar(login: commit.authorDisplay, url: commit.authorAvatar, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  commit.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${commit.authorDisplay} · ${timeAgo(commit.date)} · ${commit.shortSha}',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: c.faint),
        ],
      ),
    );
  }

  Widget _entryRow(BuildContext context, TreeEntry e) {
    final c = context.gc;
    return TappableRow(
      onTap: () {
        if (e.isDir) {
          context.push(treeRoute(widget.owner, widget.name, e.path, widget.branch));
        } else {
          context.push(fileRoute(widget.owner, widget.name, e.path, widget.branch));
        }
      },
      child: Row(
        children: [
          Icon(
            e.isDir ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
            size: 17,
            color: c.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: c.faint),
        ],
      ),
    );
  }

  void _openReadme(BuildContext context) {
    if (_readmePath == null) return;
    context.push(
      fileRoute(widget.owner, widget.name, _readmePath!, widget.branch),
    );
  }
}

/* ------------------------------ Commits tab ------------------------------ */

class CommitsTab extends ConsumerWidget {
  const CommitsTab({
    super.key,
    required this.owner,
    required this.name,
    required this.branch,
    required this.onPickBranch,
  });

  final String owner;
  final String name;
  final String branch;
  final VoidCallback onPickBranch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    return PagedListView<Commit>(
      loader: (page) =>
          s.api.commitsPage(owner, name, ref: branch, page: page, limit: Session.pageSize),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      header: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: BranchChip(name: branch, onTap: onPickBranch),
              ),
            ),
          ],
        ),
      ),
      emptyIcon: Icons.commit,
      emptyText: t('repo.noCommits'),
      itemBuilder: (context, commit) =>
          CommitRowWithStatus(commit: commit, owner: owner, name: name),
    );
  }
}

/* ------------------------------ Issues tab ------------------------------ */

class IssuesTab extends ConsumerStatefulWidget {
  const IssuesTab({super.key, required this.owner, required this.name});

  final String owner;
  final String name;

  @override
  ConsumerState<IssuesTab> createState() => _IssuesTabState();
}

class _IssuesTabState extends ConsumerState<IssuesTab> {
  List<Issue>? _all;
  bool _loading = true;
  String? _error;
  IssueFilter _filter = const IssueFilter();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final s = ref.read(sessionProvider);
    if (refresh) s.cache.clear();
    try {
      final list = await s.api.issuesAll(widget.owner, widget.name, state: 'all');
      if (!mounted) return;
      setState(() {
        _all = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  Future<void> _openFilter(FilterFacets facets) async {
    final res = await showIssueFilterSheet(
      context,
      initial: _filter,
      facets: facets,
    );
    if (res != null && mounted) setState(() => _filter = res);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final all = _all;
    if (_loading && all == null) return const SkeletonView(rows: 4);
    if (_error != null && all == null) {
      return ErrorView(message: _error!, onRetry: () => _load());
    }
    final list = all ?? const <Issue>[];
    final facets = FilterFacets.fromIssues(list);
    final shown = filterIssues(list, _filter);
    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Row(
            children: [
              _StateChips(
                current: _filter.state,
                onSelect: (v) =>
                    setState(() => _filter = _filter.copyWith(state: v)),
              ),
              const Spacer(),
              IconButton(
                tooltip: t('detail.newIssue'),
                visualDensity: VisualDensity.compact,
                onPressed: () async {
                  final created = await context.push<bool>(
                    newIssueRoute(widget.owner, widget.name),
                  );
                  if (created == true && mounted) _load(refresh: true);
                },
                icon: Icon(Icons.add_box_outlined, color: c.muted, size: 20),
              ),
              _FilterButton(
                count: _filter.extraCount,
                onTap: () => _openFilter(facets),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4, left: 2),
            child: Text(
              _filter.hasExtra
                  ? t('repo.filteredCount', {
                      'shown': shown.length,
                      'total': list.length,
                    })
                  : t('repo.itemCount', {'count': shown.length}),
              style: TextStyle(fontSize: 11, color: c.faint),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                t('repo.refreshFailed', {'error': _error}),
                style: TextStyle(fontSize: 12, color: c.red),
              ),
            ),
          if (shown.isEmpty)
            EmptyView(
              icon: Icons.adjust,
              text: _filter.hasExtra
                  ? t('repo.empty.filteredIssues')
                  : t('repo.empty.issues'),
            )
          else
            ...shown.map((issue) => _IssueRow(
                  owner: widget.owner,
                  name: widget.name,
                  issue: issue,
                )),
        ],
      ),
    );
  }
}

class _StateChips extends StatelessWidget {
  const _StateChips({required this.current, required this.onSelect});

  final String current;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final opts = [
      ['open', t('repo.state.open')],
      ['closed', t('repo.state.closed')],
      ['all', t('repo.state.all')],
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: opts.map((f) {
        final on = current == f[0];
        return Padding(
          padding: const EdgeInsets.only(right: 7),
          child: GestureDetector(
            onTap: () => onSelect(f[0]),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: on ? c.accent.withValues(alpha: 0.16) : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: on ? c.accent.withValues(alpha: 0.5) : c.border,
                ),
              ),
              child: Text(
                f[1],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                  color: on ? c.accent : c.muted,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final on = count > 0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: on ? c.accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? c.accent.withValues(alpha: 0.5) : c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.tune, size: 14, color: on ? c.accent : c.muted),
            const SizedBox(width: 4),
            Text(
              on ? t('repo.filterCount', {'count': count}) : t('repo.filter'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                color: on ? c.accent : c.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IssueRow extends StatelessWidget {
  const _IssueRow({required this.owner, required this.name, required this.issue});

  final String owner;
  final String name;
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return CardBox(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(issueRoute(owner, name, issue.number)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              issue.isOpen ? Icons.adjust : Icons.check_circle_outline,
              size: 16,
              color: issue.isOpen ? c.green : c.purple,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatePill(kind: 'issue', state: issue.state),
                    Text(
                      '#${issue.number} · ${issue.userLogin} · ${timeAgo(issue.createdAt)}',
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    ...issue.labels.map((l) => LabelChip(label: l)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* -------------------------------- PRs tab -------------------------------- */

class PrsTab extends ConsumerStatefulWidget {
  const PrsTab({super.key, required this.owner, required this.name});

  final String owner;
  final String name;

  @override
  ConsumerState<PrsTab> createState() => _PrsTabState();
}

class _PrsTabState extends ConsumerState<PrsTab> {
  List<Pull>? _all;
  bool _loading = true;
  String? _error;
  IssueFilter _filter = const IssueFilter();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final s = ref.read(sessionProvider);
    if (refresh) s.cache.clear();
    try {
      final list = await s.api.pullsAll(widget.owner, widget.name, state: 'all');
      if (!mounted) return;
      setState(() {
        _all = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  Future<void> _openFilter(FilterFacets facets) async {
    final res = await showIssueFilterSheet(
      context,
      initial: _filter,
      facets: facets,
    );
    if (res != null && mounted) setState(() => _filter = res);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final all = _all;
    if (_loading && all == null) return const SkeletonView(rows: 4);
    if (_error != null && all == null) {
      return ErrorView(message: _error!, onRetry: () => _load());
    }
    final list = all ?? const <Pull>[];
    final facets = FilterFacets.fromPulls(list);
    final shown = filterPulls(list, _filter);
    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Row(
            children: [
              _StateChips(
                current: _filter.state,
                onSelect: (v) =>
                    setState(() => _filter = _filter.copyWith(state: v)),
              ),
              const Spacer(),
              _FilterButton(
                count: _filter.extraCount,
                onTap: () => _openFilter(facets),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4, left: 2),
            child: Text(
              _filter.hasExtra
                  ? t('repo.filteredCount', {
                      'shown': shown.length,
                      'total': list.length,
                    })
                  : t('repo.itemCount', {'count': shown.length}),
              style: TextStyle(fontSize: 11, color: c.faint),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                t('repo.refreshFailed', {'error': _error}),
                style: TextStyle(fontSize: 12, color: c.red),
              ),
            ),
          if (shown.isEmpty)
            EmptyView(
              icon: Icons.call_merge,
              text: _filter.hasExtra
                  ? t('repo.empty.filteredPrs')
                  : t('repo.empty.prs'),
            )
          else
            ...shown.map((p) => _PrRow(owner: widget.owner, name: widget.name, pull: p)),
        ],
      ),
    );
  }
}

class _PrRow extends StatelessWidget {
  const _PrRow({required this.owner, required this.name, required this.pull});

  final String owner;
  final String name;
  final Pull pull;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final color = pull.merged
        ? c.purple
        : (pull.state == 'open' ? c.green : c.red);
    return CardBox(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(prRoute(owner, name, pull.number)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.call_merge, size: 16, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pull.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatePill(kind: 'pull', state: pull.state, merged: pull.merged),
                    Text(
                      '#${pull.number} · ${pull.userLogin} · ${timeAgo(pull.createdAt)}',
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    ...pull.labels.map((l) => LabelChip(label: l)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* ------------------------------- About tab ------------------------------- */

class AboutTab extends ConsumerStatefulWidget {
  const AboutTab({
    super.key,
    required this.owner,
    required this.name,
    required this.repo,
    required this.branch,
  });

  final String owner;
  final String name;
  final Repo repo;
  final String branch;

  @override
  ConsumerState<AboutTab> createState() => _AboutTabState();
}

class _AboutTabState extends ConsumerState<AboutTab> {
  FileData? _readme;
  String? _readmePath;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    final s = ref.read(sessionProvider);
    if (refresh) s.cache.clear();
    final api = s.api;
    setState(() => _loading = true);
    final readme = await api.readme(widget.owner, widget.name, ref: widget.branch);
    if (!mounted) return;
    setState(() {
      _readme = readme?.file;
      _readmePath = readme?.path;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final repo = widget.repo;
    final linkCtx = LinkContext(
      server: ref.read(sessionProvider).server,
      owner: widget.owner,
      repo: widget.name,
      ref: widget.branch,
      basePath: _readmePath ?? 'README.md',
    );
    final rows = <Widget>[
      _infoRow(context, t('repo.about.description'), repo.description.isEmpty ? '—' : repo.description, c),
      _infoRow(context, t('repo.about.defaultBranch'), repo.defaultBranch, c),
      _infoRow(context, t('repo.about.language'), repo.language.isEmpty ? '—' : repo.language, c),
      _infoRow(context, t('repo.about.visibility'), repo.isPrivate ? t('repo.about.private') : t('repo.about.public'), c),
      _infoRow(context, t('repo.about.starsForks'), '${repo.stars} / ${repo.forks}', c),
      _infoRow(context, 'Issues / PR', '${repo.openIssues} / ${repo.openPulls}', c),
      _infoRow(context, t('repo.about.createdAt'), formatDateTime(repo.createdAt), c),
      _infoRow(context, t('repo.about.updatedAt'), formatDateTime(repo.updatedAt), c),
      if (repo.topics.isNotEmpty)
        _infoRow(context, t('repo.about.topics'), repo.topics.join(', '), c),
    ];
    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          CardBox(
            padding: EdgeInsets.zero,
            child: Column(children: withDividers(rows, c.border)),
          ),
          const SectionHeader('README'),
          if (_loading)
            const SkeletonView(rows: 2)
          else if (_readme == null)
            InfoNote(t('repo.about.noReadme'))
          else ...[
            if (_readmePath != null)
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 6),
                child: Text(
                  _readmePath!,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: c.muted,
                  ),
                ),
              ),
            CardBox(
              padding: const EdgeInsets.all(12),
              child: MarkdownView(data: _readme!.text, linkContext: linkCtx),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(BuildContext context, String k, String v, GiteaxColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(k, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
          Expanded(
            child: Text(v, style: const TextStyle(fontSize: 12.5, height: 1.45)),
          ),
        ],
      ),
    );
  }
}
