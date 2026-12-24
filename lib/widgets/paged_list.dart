import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/l10n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'common.dart';

class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.loader,
    required this.itemBuilder,
    this.header,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyText,
    this.padding = const EdgeInsets.fromLTRB(14, 10, 14, 24),
    this.pageSize = Session.pageSize,
  });

  final Future<PageResult<T>> Function(int page) loader;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget? header;
  final IconData emptyIcon;
  final String? emptyText;
  final EdgeInsets padding;
  final int pageSize;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final List<T> _items = [];
  int _page = 0;
  int _rawSeen = 0;
  bool _loading = false;
  bool _done = false;
  bool _started = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    if (!refresh && _done) return;
    final target = refresh ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _error = null;
      _started = true;
    });
    try {
      final res = await widget.loader(target);
      if (!mounted) return;
      setState(() {
        if (refresh) {
          _items.clear();
          _rawSeen = 0;
        }
        _items.addAll(res.items);
        final raw = res.rawCount ?? res.items.length;
        _rawSeen += raw;
        _page = target;
        final total = res.total;
        // 有 X-Total-Count 时按累计原始条数判定：客户端过滤（如去掉 PR）或
        // 服务端压缩 limit 都不会让列表提前结束；没有该响应头时退回按本页
        // 原始条数判定。
        _done = total != null ? _rawSeen >= total : raw < widget.pageSize;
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
    if (_items.isEmpty) {
      if (_loading || !_started) return const LoadingView();
      if (_error != null) {
        return ErrorView(
          message: _error!,
          onRetry: () => _load(refresh: true),
        );
      }
      return RefreshIndicator(
        onRefresh: () => _load(refresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: widget.padding,
          children: [
            if (widget.header != null) widget.header!,
            EmptyView(
              icon: widget.emptyIcon,
              text: widget.emptyText ?? t('widgets.paged.empty'),
            ),
          ],
        ),
      );
    }

    final children = <Widget>[];
    if (widget.header != null) children.add(widget.header!);
    for (final it in _items) {
      children.add(widget.itemBuilder(context, it));
    }
    if (_error != null) {
      children.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.red, height: 1.5),
            ),
            TextButton(
              onPressed: () => _load(),
              child: Text(t('common.retry')),
            ),
          ],
        ),
      ));
    }
    if (_loading) {
      children.add(const Padding(
        padding: EdgeInsets.all(14),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
        ),
      ));
    } else if (!_done) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Center(
          child: OutlinedButton(
            onPressed: () => _load(),
            child: Text(t('widgets.paged.loadMore')),
          ),
        ),
      ));
    }
    children.add(const SizedBox(height: 12));

    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView(
        padding: widget.padding,
        physics: const AlwaysScrollableScrollPhysics(),
        children: children,
      ),
    );
  }
}
