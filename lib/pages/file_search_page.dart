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

/// 仓库内文件搜索：读取当前 ref 的递归文件树，按路径/文件名多关键字过滤。
class FileSearchPage extends ConsumerStatefulWidget {
  const FileSearchPage({
    super.key,
    required this.owner,
    required this.name,
    this.ref,
  });

  final String owner;
  final String name;
  final String? ref;

  @override
  ConsumerState<FileSearchPage> createState() => _FileSearchPageState();
}

class _FileSearchPageState extends ConsumerState<FileSearchPage> {
  final TextEditingController _query = TextEditingController();
  List<TreeEntry>? _files;
  bool _loading = true;
  bool _unsupported = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _unsupported = false;
    });
    final s = ref.read(sessionProvider);
    try {
      final all = await s.api.treeRecursive(
            widget.owner,
            widget.name,
            ref: widget.ref,
          );
      all.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _files = all;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _unsupported = e.unsupported;
        _error = e.unsupported
            ? t('detail.searchUnsupported')
            : e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = t('detail.treeLoadFailed', {'error': '$e'});
        _loading = false;
      });
    }
  }

  List<TreeEntry> _filtered(String q) {
    final keywords = q
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (keywords.isEmpty) return const [];
    final all = _files ?? const <TreeEntry>[];
    return all.where((e) {
      final target = '${e.path} ${e.name}'.toLowerCase();
      return keywords.every(target.contains);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final query = _query.text.trim();
    final refLabel = (widget.ref == null || widget.ref!.isEmpty)
        ? ''
        : ' · ${widget.ref}';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('detail.fileSearch'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
            Text(
              '${widget.owner}/${widget.name}$refLabel',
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
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            child: TextField(
              controller: _query,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: t('detail.searchHint'),
                hintStyle: TextStyle(fontSize: 13, color: c.faint),
                prefixIcon: Icon(Icons.search, size: 18, color: c.muted),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 38, minHeight: 38),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: t('detail.clear'),
                        icon: Icon(Icons.cancel, size: 17, color: c.faint),
                        onPressed: () {
                          _query.clear();
                          setState(() {});
                        },
                      ),
                filled: true,
                fillColor: c.inset,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: c.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: c.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: c.accent, width: 1.4),
                ),
              ),
            ),
          ),
          Expanded(child: _body(context, query)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, String query) {
    final c = context.gc;
    if (_loading) return const SkeletonView(rows: 5);
    if (_error != null) {
      return ErrorView(
        message: _error!,
        onRetry: _unsupported ? null : _load,
      );
    }
    final files = _files ?? const <TreeEntry>[];
    if (query.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          InfoNote(
            t('detail.searchTip', {'count': files.length}),
          ),
        ],
      );
    }
    final res = _filtered(query);
    if (res.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
        children: [
          EmptyView(icon: Icons.search_off, text: t('detail.noSearchResults', {'query': query})),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      itemCount: res.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              t('detail.searchResultCount', {'count': res.length}),
              style: TextStyle(fontSize: 11.5, color: c.faint),
            ),
          );
        }
        final e = res[i - 1];
        return TappableRow(
          onTap: () => context.push(
            fileRoute(widget.owner, widget.name, e.path, widget.ref),
          ),
          child: Row(
            children: [
              Icon(Icons.insert_drive_file_outlined, size: 16, color: c.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  e.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    color: c.text,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, size: 16, color: c.faint),
            ],
          ),
        );
      },
    );
  }
}
