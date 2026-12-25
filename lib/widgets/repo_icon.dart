import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 仓库图标，路径与 `giteax-prototype.html` 的 `IC.repo` 一致。
const String repoIconSvg = '''<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" fill="none" stroke="#000000" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
  <path d="M5 4.5A2.5 2.5 0 0 1 7.5 2H19a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1H7.5A2.5 2.5 0 0 1 5 17.5z"/>
  <path d="M5 17.5A2.5 2.5 0 0 1 7.5 15H20"/>
  <path d="M9 7h6"/>
</svg>''';

class RepoIcon extends StatelessWidget {
  const RepoIcon({super.key, this.size = 18, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(
      repoIconSvg,
      width: size,
      height: size,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color!, BlendMode.srcIn),
    );
  }
}
