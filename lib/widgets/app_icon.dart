import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// GiteaX 图标：绿色圆角底 + 白色茶包标签与分支标识（茶包串 + 分支节点）。
/// 与原型、启动图标共用同一份矢量图形。
const String giteaxLogoSvg = '''<svg viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="GiteaX">
  <defs>
    <clipPath id="gxclip"><rect width="512" height="512" rx="112"/></clipPath>
  </defs>
  <g clip-path="url(#gxclip)">
    <rect width="512" height="512" fill="#609926"/>
    <g transform="translate(-275.911 -266.489) scale(1.422222)">
      <path d="m395.9 484.2-126.9-61c-12.5-6-17.9-21.2-11.8-33.8l61-126.9c6-12.5 21.2-17.9 33.8-11.8 17.2 8.3 27.1 13 27.1 13l-.1-109.2 16.7-.1.1 117.1s57.4 24.2 83.1 40.1c3.7 2.3 10.2 6.8 12.9 14.4 2.1 6.1 2 13.1-1 19.3l-61 126.9c-6.2 12.7-21.4 18.1-33.9 12" fill="#ffffff"/>
      <path d="M326.8 380.1c-8.2.1-15.4 5.8-17.3 13.8s2 16.3 9.1 20c7.7 4 17.5 1.8 22.7-5.4 5.1-7.1 4.3-16.9-1.8-23.1l24-49.1c1.5.1 3.7.2 6.2-.5 4.1-.9 7.1-3.6 7.1-3.6 4.2 1.8 8.6 3.8 13.2 6.1 4.8 2.4 9.3 4.9 13.4 7.3.9.5 1.8 1.1 2.8 1.9 1.6 1.3 3.4 3.1 4.7 5.5 1.9 5.5-1.9 14.9-1.9 14.9-2.3 7.6-18.4 40.6-18.4 40.6-8.1-.2-15.3 5-17.7 12.5-2.6 8.1 1.1 17.3 8.9 21.3s17.4 1.7 22.5-5.3c5-6.8 4.6-16.3-1.1-22.6 1.9-3.7 3.7-7.4 5.6-11.3 5-10.4 13.5-30.4 13.5-30.4.9-1.7 5.7-10.3 2.7-21.3-2.5-11.4-12.6-16.7-12.6-16.7-12.2-7.9-29.2-15.2-29.2-15.2s0-4.1-1.1-7.1c-1.1-3.1-2.8-5.1-3.9-6.3 4.7-9.7 9.4-19.3 14.1-29-4.1-2-8.1-4-12.2-6.1-4.8 9.8-9.7 19.7-14.5 29.5-6.7-.1-12.9 3.5-16.1 9.4-3.4 6.3-2.7 14.1 1.9 19.8z" fill="#609926"/>
    </g>
  </g>
</svg>''';

/// 应用图标（绿色圆角底 + 白色茶包标签）。
class AppIcon extends StatelessWidget {
  const AppIcon({super.key, this.size = 54});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'GiteaX',
      image: true,
      child: SvgPicture.string(
        giteaxLogoSvg,
        width: size,
        height: size,
      ),
    );
  }
}
