import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/widgets/readme_preview.dart';
import 'package:giteax/core/l10n.dart';

Widget _wrap(Widget child) {
  return ProviderScope(
    overrides: [sessionProvider.overrideWithValue(Session())],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildGiteaxTheme(Brightness.dark),
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [child],
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('README 预览高度固定，正文在内部裁切', (tester) async {
    await tester.pumpWidget(_wrap(ReadmePreviewCard(
      text: '# giteax\n\n${List.generate(40, (i) => '第 ${i + 1} 行正文内容').join('\n\n')}',
      onOpen: () {},
    )));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    final size = tester.getSize(find.byType(ReadmePreviewCard));
    expect(size.height, 240);
  });

  testWidgets('点击 README 正文也能触发打开全文（选择手势不再吞掉点击）', (tester) async {
    var opened = 0;
    await tester.pumpWidget(_wrap(ReadmePreviewCard(
      text: '# 标题\n\n可点击的正文段落\n\n- 列表项\n',
      onOpen: () => opened++,
    )));
    await tester.pump(const Duration(milliseconds: 100));

    // 正文文字本身在 IgnorePointer 里，点击会落到上层 InkWell 上
    await tester.tap(
      find.textContaining('可点击的正文段落'),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(opened, 1, reason: '点击 Markdown 正文应触发 onOpen');

    await tester.tap(find.textContaining('标题'), warnIfMissed: false);
    await tester.pump();
    expect(opened, 2);

    // 卡片内空白区域也可点
    await tester.tapAt(tester.getBottomRight(find.byType(ReadmePreviewCard)) -
        const Offset(8, 8));
    await tester.pump();
    expect(opened, 3);
  });

  testWidgets('可访问性：预览卡片暴露为按钮', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_wrap(ReadmePreviewCard(
      text: '# 标题\n',
      onOpen: () {},
    )));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.bySemanticsLabel('查看 README 全文'), findsOneWidget);
    handle.dispose();
  });
}
