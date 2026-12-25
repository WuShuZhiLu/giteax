import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/widgets/app_icon.dart';

void main() {
  test('应用图标主体在原型、工具页与 Flutter 中保持一致并整体上移', () {
    final proto = File('giteax-prototype.html').readAsStringSync();
    final iconHtml = File('tool/icon.html').readAsStringSync();
    for (final src in [giteaxLogoSvg, proto, iconHtml]) {
      expect(src, contains('translate(-275.911 -266.489) scale(1.422222)'));
    }
  });
}
