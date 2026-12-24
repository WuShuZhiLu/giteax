import 'package:url_launcher/url_launcher.dart';

/// 用系统浏览器打开外部链接；失败返回 false，由调用方决定是否复制链接。
Future<bool> openInBrowser(String url) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !uri.hasScheme) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
