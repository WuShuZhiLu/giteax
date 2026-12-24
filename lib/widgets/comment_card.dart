import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'common.dart';
import 'markdown_view.dart';

class CommentCard extends StatelessWidget {
  const CommentCard({super.key, required this.comment, this.linkContext});

  final Comment comment;
  final LinkContext? linkContext;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return CardBox(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NetAvatar(
                login: comment.userLogin,
                url: comment.userAvatar,
                size: 22,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  comment.userLogin,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                timeAgo(comment.createdAt),
                style: TextStyle(fontSize: 11.5, color: c.muted),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: c.border),
          ),
          if (comment.body.trim().isEmpty)
            Text(t('widgets.comment.empty'), style: TextStyle(fontSize: 12, color: c.faint))
          else
            MarkdownView(data: comment.body, linkContext: linkContext),
        ],
      ),
    );
  }
}
