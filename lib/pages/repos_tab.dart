import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/session.dart';
import '../core/theme.dart';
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
  List<Repo>? _results;
  bool _searching = false;
  String? _searchError;
  String _lastQuery = '';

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

  Future<void> _search(String q) async {
    _lastQuery = q;
    if (q.isEmpty) {
      setState(() {
        _results = null;
        _searchError = null;
        _searching = false;
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final res = await ref.read(sessionProvider).api.searchRepos(q);
      if (!mounted || _lastQuery != q) return;
      setState(() {
        _results = res;
        _searching = false;
      });
    } catch (e) {
      if (!mounted || _lastQuery != q) return;
      setState(() {
        _searchError = e is ApiException ? e.message : '$e';
        _searching = false;
      });
    }
  }

  InputDecoration _searchDec(BuildContext context) {
    final c = context.gc;
    return InputDecoration(
      hintText: '搜索仓库…',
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

  Widget _chip(BuildContext context, String key, String label) {
    final c = context.gc;
    final on = _filter == key;
    return GestureDetector(
      onTap: () => setState(() => _filter = key),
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
      if (_searching && _results == null) return const LoadingView();
      if (_searchError != null) {
        return ErrorView(message: _searchError!, onRetry: () => _search(query));
      }
      final res = _results ?? const <Repo>[];
      if (res.isEmpty) {
        return _scrollBody(context, [
          EmptyView(icon: Icons.search_off, text: '没有找到匹配“$query”的仓库'),
        ], () async => _search(query));
      }
      return _scrollBody(context, [
        SectionHeader('搜索结果', trailing: Text('${res.length} 个', style: TextStyle(fontSize: 11, color: context.gc.faint))),
        ...res.map((r) => RepoRow(repo: r)),
      ], () async => _search(query));
    }

    Future<void> refresh() => _filter == 'recent'
        ? s.refreshRepos(silent: true)
        : s.refreshRepos();

    if (_filter == 'recent') {
      final recents = s.recentRepos;
      if (recents.isEmpty) {
        return _scrollBody(context, const [
          EmptyView(icon: Icons.history, text: '还没有最近访问记录'),
        ], refresh);
      }
      return _scrollBody(context, [
        SectionHeader('最近访问', trailing: Text('${recents.length} 个', style: TextStyle(fontSize: 11, color: context.gc.faint))),
        ...recents.map((r) => RepoRow(repo: r)),
      ], refresh);
    }

    final repos = s.repos;
    if (repos == null) {
      if (s.reposLoading) return const LoadingView();
      if (s.reposError != null) {
        return ErrorView(message: s.reposError!, onRetry: () => s.refreshRepos());
      }
      return _scrollBody(context, const [EmptyView(text: '下拉刷新仓库列表')], refresh);
    }
    if (repos.isEmpty) {
      return _scrollBody(context, const [EmptyView(text: '这个账号下还没有仓库')], refresh);
    }
    return _scrollBody(context, [
      if (s.reposError != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '刷新失败：${s.reposError}',
            style: TextStyle(fontSize: 12, color: context.gc.red),
          ),
        ),
      ..._grouped(repos),
    ], refresh);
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
                  const Text(
                    '仓库',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: '刷新',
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
              child: TextField(
                controller: _query,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                onSubmitted: (v) => _search(v.trim()),
                style: const TextStyle(fontSize: 13),
                decoration: _searchDec(context).copyWith(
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
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Row(
                children: [
                  _chip(context, 'all', '全部'),
                  const SizedBox(width: 7),
                  _chip(context, 'recent', '最近访问'),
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
