import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'common.dart';
import 'markdown_view.dart';

/// 仓库代码页里的 README 预览卡片：固定高度裁切 + 底部渐隐，整卡可点开全文。
///
/// 预览内容包在 [IgnorePointer] 里：Markdown 内部的文字选择手势不能再吞掉
/// 点击（之前选择手势抢走了外层 InkWell 的 tap，导致点 README 没反应）。
class ReadmePreviewCard extends StatelessWidget {
  const ReadmePreviewCard({
    super.key,
    required this.text,
    required this.onOpen,
    this.height = 240,
  });

  final String text;
  final VoidCallback onOpen;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return CardBox(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: 0,
                maxHeight: 6000,
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: MarkdownView(data: text),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.panel.withValues(alpha: 0), c.panel],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Semantics(
              button: true,
              label: t('widgets.readme.openFull'),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onOpen),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
