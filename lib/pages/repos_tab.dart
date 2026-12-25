import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';

class ReposTab extends ConsumerStatefulWidget {
  const ReposTab({super.key});

  @override
  ConsumerState<ReposTab> createState() => _ReposTabState();
}

class _ReposTabState extends ConsumerState<ReposTab> {
  final TextEditingController _query = TextEditingController();
  Timer? _debounce;
  String _filter = 'all';
  String _scope = 'repos'; // repos | issues | pulls
  List<Repo>? _repoResults;
  List<Issue>? _issueResults;
  bool _searching = false;
  String? _searchError;
  String _lastSearch = '';
  // 搜索范围 / 列表筛选默认折叠，只保留一个筛选按钮，避免长期占用屏幕。
  bool _filtersExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(sessionProvider);
      if (s.orgs == null && !s.orgsLoading) s.refreshOrgs();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 320), () => _search(v.trim()));
    setState(() {});
  }

  void _setScope(String scope) {
    if (_scope == scope) return;
    setState(() {
      _scope = scope;
      _repoResults = null;
      _issueResults = null;
      _searchError = null;
      _searching = false;
    });
    final q = _query.text.trim();
    if (q.isNotEmpty) _search(q);
  }

  Future<void> _search(String q, {bool record = false}) async {
    final key = '$_scope|$q';
    _lastSearch = key;
    if (q.isEmpty) {
      setState(() {
        _repoResults = null;
        _issueResults = null;
        _searchError = null;
        _searching = false;
      });
      return;
    }
    if (record) {
      unawaited(ref.read(sessionProvider).recordSearch(q));
    }
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final api = ref.read(sessionProvider).api;
      if (_scope == 'repos') {
        final res = await api.searchRepos(q);
        if (!mounted || _lastSearch != key) return;
        setState(() {
          _repoResults = res;
          _searching = false;
        });
      } else {
        final res = await api.issueSearch(
          q: q,
          state: 'all',
          type: _scope == 'issues' ? 'issues' : 'pulls',
          limit: 50,
        );
        if (!mounted || _lastSearch != key) return;
        setState(() {
          _issueResults = res;
          _searching = false;
        });
      }
    } catch (e) {
      if (!mounted || _lastSearch != key) return;
      setState(() {
        _searchError = e is ApiException ? e.message : '$e';
        _searching = false;
      });
    }
  }

  void _submit(String v) {
    _debounce?.cancel();
    _search(v.trim(), record: true);
  }

  void _openResult(Session s, String query, VoidCallback open) {
    unawaited(s.recordSearch(query));
    open();
  }

  void _applyHistory(String h) {
    _debounce?.cancel();
    _query.value = TextEditingValue(
      text: h,
      selection: TextSelection.collapsed(offset: h.length),
    );
    _search(h, record: true);
  }

  InputDecoration _searchDec(BuildContext context) {
    final c = context.gc;
    return InputDecoration(
      hintText: t('repos.hint.searchRepo'),
      hintStyle: TextStyle(fontSize: 13, color: c.faint),
      prefixIcon: Icon(Icons.search, size: 18, color: c.muted),
      prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
      filled: true,
      fillColor: c.inset,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 11),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.accent, width: 1.4),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.border),
      ),
    );
  }

  Widget _chip(BuildContext context, String key, String label) =>
      _pillChip(context, on: _filter == key, label: label, onTap: () => setState(() => _filter = key));

  Widget _scopeChip(BuildContext context, String key, String label) =>
      _pillChip(context, on: _scope == key, label: label, onTap: () => _setScope(key));

  Widget _pillChip(
    BuildContext context, {
    required bool on,
    required String label,
    required VoidCallback onTap,
  }) {
    final c = context.gc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: on ? c.accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? c.accent.withValues(alpha: 0.5) : c.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
            color: on ? c.accent : c.muted,
          ),
        ),
      ),
    );
  }

  List<Widget> _grouped(List<Repo> repos) {
    final out = <Widget>[];
    final map = <String, List<Repo>>{};
    for (final r in repos) {
      map.putIfAbsent(r.owner, () => []).add(r);
    }
    map.forEach((owner, list) {
      out.add(OwnerHeader(name: owner, count: list.length));
      out.addAll(list.map((r) => RepoRow(repo: r)));
    });
    return out;
  }

  Widget _scrollBody(BuildContext context, List<Widget> children, Future<void> Function() onRefresh) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: children,
      ),
    );
  }

  Widget _body(BuildContext context, Session s, String query) {
    if (query.isNotEmpty) {
      if (_searching && _repoResults == null && _issueResults == null) {
        return const SkeletonView(rows: 4);
      }
      if (_searchError != null) {
        return ErrorView(message: _searchError!, onRetry: () => _search(query));
      }
      if (_scope != 'repos') {
        final res = _issueResults ?? const <Issue>[];
        final label = _scope == 'issues' ? 'Issue' : 'PR';
        if (res.isEmpty) {
          return _scrollBody(context, [
            EmptyView(
              icon: Icons.search_off,
              text: t('repos.empty.searchNoMatch', {'query': query, 'label': label}),
            ),
          ], () async => _search(query));
        }
        return _scrollBody(context, [
          SectionHeader(
            t('repos.searchResults'),
            trailing: Text(t('repos.count', {'count': res.length}),
                style: TextStyle(fontSize: 11, color: context.gc.faint)),
          ),
          ...res.map((i) => _IssueResultRow(
                issue: i,
                onTap: () => _openResult(s, query, () {
                  final parts = i.repoFullName.split('/');
                  if (parts.length != 2 ||
                      parts[0].isEmpty ||
                      parts[1].isEmpty) {
                    return;
                  }
                  context.push(
                    i.isPull
                        ? prRoute(parts[0], parts[1], i.number)
                        : issueRoute(parts[0], parts[1], i.number),
                  );
                }),
              )),
        ], () async => _search(query));
      }
      final res = _repoResults ?? const <Repo>[];
      if (res.isEmpty) {
        return _scrollBody(context, [
          EmptyView(
            icon: Icons.search_off,
            text: t('repos.empty.searchNoRepoMatch', {'query': query}),
          ),
        ], () async => _search(query));
      }
      return _scrollBody(context, [
        SectionHeader(t('repos.searchResults'), trailing: Text(t('repos.count', {'count': res.length}), style: TextStyle(fontSize: 11, color: context.gc.faint))),
        ...res.map((r) => RepoRow(
              repo: r,
              onTap: () => _openResult(
                s,
                query,
                () => context.push(repoRoute(r.owner, r.name)),
              ),
            )),
      ], () async => _search(query));
    }

    Future<void> refresh() => _filter == 'recent'
        ? s.refreshRepos(silent: true)
        : Future.wait([s.refreshRepos(), s.refreshOrgs()]);

    if (_filter == 'recent') {
      final recents = s.recentRepos;
      if (recents.isEmpty) {
        return _scrollBody(context, [
          EmptyView(icon: Icons.history, text: t('repos.empty.noRecent')),
        ], refresh);
      }
      return _scrollBody(context, [
        SectionHeader(t('repos.section.recent'), trailing: Text(t('repos.count', {'count': recents.length}), style: TextStyle(fontSize: 11, color: context.gc.faint))),
        ...recents.map((r) => RepoRow(repo: r)),
      ], refresh);
    }

    final repos = s.repos;
    if (repos == null && s.reposError != null && !s.reposLoading) {
      return _scrollBody(context, [
        ..._orgSection(context, s),
        ErrorView(message: s.reposError!, onRetry: () => s.refreshRepos()),
      ], refresh);
    }
    if (repos == null) {
      if (s.reposLoading) return const LoadingView();
      return _scrollBody(context, [
        ..._orgSection(context, s),
        EmptyView(text: t('repos.empty.pullToRefresh')),
      ], refresh);
    }
    if (repos.isEmpty) {
      return _scrollBody(context, [
        ..._orgSection(context, s),
        EmptyView(text: t('repos.empty.noRepos')),
      ], refresh);
    }
    return _scrollBody(context, [
      ..._orgSection(context, s),
      if (s.reposError != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            t('repos.refreshFailed', {'error': s.reposError}),
            style: TextStyle(fontSize: 12, color: context.gc.red),
          ),
        ),
      ..._grouped(repos),
    ], refresh);
  }

  List<Widget> _orgSection(BuildContext context, Session s) {
    final c = context.gc;
    final orgs = s.orgs;
    if (orgs == null && !s.orgsLoading && s.orgsError == null) {
      return const [];
    }
    final out = <Widget>[
      SectionHeader(
        t('repos.section.orgs'),
        trailing: orgs == null
            ? null
            : Text(
                t('repos.count', {'count': orgs.length}),
                style: TextStyle(fontSize: 11, color: c.faint),
              ),
      ),
    ];
    if (orgs == null && s.orgsLoading) {
      out.add(const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: SkeletonView(rows: 1),
      ));
      return out;
    }
    if (orgs == null && s.orgsError != null) {
      out.add(Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                t('repos.orgsLoadFailed', {'error': s.orgsError}),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ),
            TextButton(
              onPressed: s.refreshOrgs,
              child: Text(t('common.retry')),
            ),
          ],
        ),
      ));
      return out;
    }
    if (orgs == null || orgs.isEmpty) {
      return const [];
    }
    out.add(Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SizedBox(
        height: 46,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: orgs.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final o = orgs[i];
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => context.push(orgRoute(o.login)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: c.panel,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NetAvatar(login: o.login, url: o.avatarUrl, size: 24),
                    const SizedBox(width: 7),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Text(
                        o.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionProvider);
    final c = context.gc;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final query = _query.text.trim();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: Row(
                children: [
                  Text(
                    t('repos.title'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: t('common.refresh'),
                    onPressed: () {
                      _query.clear();
                      _search('');
                      s.refreshRepos();
                    },
                    icon: Icon(Icons.refresh, size: 20, color: c.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _query,
                      onChanged: _onChanged,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _submit,
                      style: const TextStyle(fontSize: 13),
                      decoration: _searchDec(context).copyWith(
                        hintText: _scope == 'repos'
                            ? t('repos.hint.searchRepo')
                            : (_scope == 'issues'
                                ? t('repos.hint.searchIssue')
                                : t('repos.hint.searchPr')),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                icon: Icon(Icons.cancel, size: 17, color: c.faint),
                                onPressed: () {
                                  _query.clear();
                                  _search('');
                                },
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: t('repos.filter'),
                    onPressed: () => setState(
                      () => _filtersExpanded = !_filtersExpanded,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: _filtersExpanded ||
                              _scope != 'repos' ||
                              _filter != 'all'
                          ? c.accent.withValues(alpha: 0.14)
                          : c.inset,
                      side: BorderSide(
                        color: _filtersExpanded ||
                                _scope != 'repos' ||
                                _filter != 'all'
                            ? c.accent.withValues(alpha: 0.5)
                            : c.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      _filtersExpanded
                          ? Icons.filter_list_off
                          : Icons.filter_list,
                      size: 20,
                      color: _scope != 'repos' || _filter != 'all'
                          ? c.accent
                          : c.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (_filtersExpanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _scopeChip(context, 'repos', t('repos.scope.repos')),
                        const SizedBox(width: 7),
                        _scopeChip(context, 'issues', 'Issue'),
                        const SizedBox(width: 7),
                        _scopeChip(context, 'pulls', 'PR'),
                      ],
                    ),
                    if (_scope == 'repos' && query.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            _chip(context, 'all', t('repos.filter.all')),
                            const SizedBox(width: 7),
                            _chip(context, 'recent', t('repos.filter.recent')),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            if (query.isEmpty && s.searchHistory.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.history, size: 13, color: c.faint),
                        const SizedBox(width: 4),
                        Text(
                          t('repos.searchHistory'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.muted,
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => unawaited(s.clearSearchHistory()),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              t('common.clear'),
                              style: TextStyle(fontSize: 11.5, color: c.accent),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        for (final h in s.searchHistory)
                          _pillChip(
                            context,
                            on: false,
                            label: h,
                            onTap: () => _applyHistory(h),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            Expanded(child: _body(context, s, query)),
          ],
        );
      },
    );
  }
}

class _IssueResultRow extends StatelessWidget {
  const _IssueResultRow({required this.issue, this.onTap});

  final Issue issue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final parts = issue.repoFullName.split('/');
    final canOpen = parts.length == 2 && parts[0].isNotEmpty && parts[1].isNotEmpty;
    final open = onTap;
    return CardBox(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: canOpen
          ? () {
              if (open != null) {
                open();
                return;
              }
              context.push(
                issue.isPull
                    ? prRoute(parts[0], parts[1], issue.number)
                    : issueRoute(parts[0], parts[1], issue.number),
              );
            }
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  issue.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              StatePill(
                kind: issue.isPull ? 'pull' : 'issue',
                state: issue.state,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${issue.repoFullName.isEmpty ? t('repos.unknownRepo') : issue.repoFullName} · #${issue.number} · ${timeAgo(issue.updatedAt)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: c.muted),
          ),
        ],
      ),
    );
  }
}
