import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/ci_status.dart';
import '../widgets/paged_list.dart';

/// 单文件提交历史：按路径过滤的提交列表，点击进入提交详情。
class FileHistoryPage extends ConsumerWidget {
  const FileHistoryPage({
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
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.gc;
    final s = ref.read(sessionProvider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('history.title'),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text),
            ),
            Text(
              path,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: c.muted),
            ),
          ],
        ),
      ),
      body: PagedListView<Commit>(
        loader: (page) =>
            s.api.commitsPage(owner, name, ref: this.ref, path: path, page: page),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        emptyIcon: Icons.history,
        emptyText: t('history.empty'),
        itemBuilder: (context, commit) => CommitRowWithStatus(
          commit: commit,
          owner: owner,
          name: name,
        ),
      ),
    );
  }
}
