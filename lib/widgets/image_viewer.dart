import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/l10n.dart';
import '../core/theme.dart';

/// 全屏图片查看器：支持双指缩放与拖动，顶部显示说明与关闭按钮。
bool _looksLikeSvg(String head) {
  final s = head.trimLeft().toLowerCase();
  return s.startsWith('<svg') ||
      (s.startsWith('<?xml') && s.contains('<svg'));
}

class ImagePreviewDialog extends StatelessWidget {
  const ImagePreviewDialog({
    super.key,
    this.url,
    this.bytes,
    this.headers,
    this.alt = '',
  });

  final String? url;
  final Uint8List? bytes;
  final Map<String, String>? headers;
  final String alt;

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    Widget fallback(BuildContext _, Object error, StackTrace? stack) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, size: 36, color: c.faint),
            const SizedBox(height: 8),
            Text(
              alt.isEmpty
                  ? t('widgets.image.loadFailed')
                  : t('widgets.image.loadFailedAlt', {'alt': alt}),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
          ],
        );
    final Widget image;
    final spinner = const Center(
      child: SizedBox(
        width: 26,
        height: 26,
        child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white70),
      ),
    );
    final bytesAreSvg = bytes != null &&
        _looksLikeSvg(String.fromCharCodes(bytes!.take(512)));
    final urlIsSvg = url != null &&
        (Uri.tryParse(url!)?.path.toLowerCase().endsWith('.svg') ?? false);
    if (bytes != null) {
      image = bytesAreSvg
          ? SvgPicture.memory(
              bytes!,
              fit: BoxFit.contain,
              placeholderBuilder: (_) => spinner,
              errorBuilder: fallback,
            )
          : Image.memory(
              bytes!,
              fit: BoxFit.contain,
              errorBuilder: fallback,
            );
    } else if (url != null && url!.isNotEmpty) {
      image = urlIsSvg
          ? SvgPicture.network(
              url!,
              headers: headers,
              fit: BoxFit.contain,
              placeholderBuilder: (_) => spinner,
              errorBuilder: fallback,
            )
          : Image.network(
              url!,
              headers: headers,
              fit: BoxFit.contain,
              loadingBuilder: (ctx, child, progress) =>
                  progress == null ? child : spinner,
              errorBuilder: fallback,
            );
    } else {
      image = const SizedBox.shrink();
    }
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(child: image),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                color: Colors.black.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 16),
                        child: Text(
                          alt.isEmpty ? t('widgets.image.preview') : alt,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: t('common.close'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showImagePreview(
  BuildContext context, {
  String? url,
  Uint8List? bytes,
  Map<String, String>? headers,
  String alt = '',
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => ImagePreviewDialog(
      url: url,
      bytes: bytes,
      headers: headers,
      alt: alt,
    ),
  );
}
