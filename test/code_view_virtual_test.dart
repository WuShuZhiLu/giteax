import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/widgets/code_view.dart';
import 'package:giteax/core/l10n.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildGiteaxTheme(Brightness.dark),
    home: Scaffold(body: Center(child: SizedBox(height: 400, width: 400, child: child))),
  );
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('大文件仅构建可视行，滚动到底部仍能读到末行', (tester) async {
    final code = List.generate(5000, (i) => 'line-${i + 1} = value;').join('\n');
    await tester.pumpWidget(
      _wrap(CodeView(code: code, ext: 'dart', title: 'big.dart', maxLines: 6000)),
    );
    await tester.pumpAndSettle();

    expect(find.text('5000 行'), findsOneWidget);
    expect(find.text('line-1 = value;'), findsOneWidget);
    // 只构建可见窗口内的行，而不是 5000 个 Text
    expect(find.byType(Text).evaluate().length, lessThan(150));

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable).last);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(0), reason: '手势应能垂直滚动代码');

    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('line-5000 = value;'), findsOneWidget);
  });

  testWidgets('超过 maxLines 时显示截断提示', (tester) async {
    final code = List.generate(200, (i) => 'line-${i + 1}').join('\n');
    await tester.pumpWidget(
      _wrap(CodeView(code: code, ext: 'txt', title: 'small.txt', maxLines: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('50 行'), findsOneWidget);
    expect(find.text('文件过大，仅显示前 50 行'), findsOneWidget);
  });
}
