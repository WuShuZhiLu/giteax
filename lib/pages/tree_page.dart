import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class TreePage extends ConsumerStatefulWidget {
  const TreePage({
    super.key,
    required this.owner,
    required this.name,
    required this.path,
    this.ref,
  });

  final String owner;
  final String name;
  final String path;
  final String? ref;

  @override
  ConsumerState<TreePage> createState() => _TreePageState();
}

class _TreePageState extends ConsumerState<TreePage> {
  List<TreeEntry>? _entries;
  bool _loading = true;
  String? _error;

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
      final list = await s.api.contents(
        widget.owner,
        widget.name,
        widget.path,
        ref: widget.ref,
      );
      if (!mounted) return;
      if (list.length == 1 &&
          list.first.path == widget.path &&
          !list.first.isDir) {
        // 链接解析无法预知目标是不是文件：进入目录页后若发现是文件则转到文件页
        context.pushReplacement(
          fileRoute(widget.owner, widget.name, list.first.path, widget.ref),
        );
        return;
      }
      setState(() {
        _entries = list;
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
    final base = widget.path.split('/').last;
    final entries = [...?_entries]
      ..sort((a, b) {
        if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              base,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text),
            ),
            Text(
              '${widget.name} / ${widget.path}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: c.muted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: t('detail.searchFiles'),
            icon: Icon(Icons.find_in_page_outlined, size: 20, color: c.muted),
            onPressed: () => context.push(
              fileSearchRoute(widget.owner, widget.name, widget.ref),
            ),
          ),
        ],
      ),
      body: _loading
          ? const SkeletonView()
          : (_error != null
              ? ErrorView(message: _error!, onRetry: () => _load())
              : RefreshIndicator(
                  onRefresh: () => _load(refresh: true),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 2, bottom: 8),
                        child: Text(
                          '${widget.path}/',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            color: c.muted,
                          ),
                        ),
                      ),
                      if (entries.isEmpty)
                        InfoNote(t('detail.emptyDir'))
                      else
                        CardBox(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: withDividers(
                              entries.map((e) => _row(context, e)).toList(),
                              c.border,
                            ),
                          ),
                        ),
                    ],
                  ),
                )),
    );
  }

  Widget _row(BuildContext context, TreeEntry e) {
    final c = context.gc;
    return TappableRow(
      onTap: () {
        if (e.isDir) {
          context.push(treeRoute(widget.owner, widget.name, e.path, widget.ref));
        } else {
          context.push(fileRoute(widget.owner, widget.name, e.path, widget.ref));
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
}
