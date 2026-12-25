import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/diff.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/widgets/diff_view.dart';
import 'package:giteax/core/l10n.dart';

const _diff = 'diff --git a/a.txt b/a.txt\n'
    '--- a/a.txt\n'
    '+++ b/a.txt\n'
    '@@ -1 +1 @@\n'
    '-old-a\n'
    '+new-a\n'
    'diff --git a/b.txt b/b.txt\n'
    '--- a/b.txt\n'
    '+++ b/b.txt\n'
    '@@ -1 +1 @@\n'
    '-old-b\n'
    '+new-b\n';

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildGiteaxTheme(Brightness.dark),
      home: Scaffold(
        body: SingleChildScrollView(child: DiffView(doc: parseUnifiedDiff(_diff))),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('Diff 文件块可折叠/展开，互不影响', (tester) async {
    await _pump(tester);

    expect(find.text('a.txt'), findsOneWidget);
    expect(find.text('new-a'), findsOneWidget);
    expect(find.text('new-b'), findsOneWidget);

    // 折叠 a.txt
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    expect(find.text('a.txt'), findsOneWidget, reason: '标题行保留');
    expect(find.text('new-a'), findsNothing);
    expect(find.text('old-a'), findsNothing);
    expect(find.text('new-b'), findsOneWidget, reason: '另一个文件块不受影响');

    // 再展开
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    expect(find.text('new-a'), findsOneWidget);
  });

  testWidgets('超大 diff 只构建可视行，折叠后释放行构建', (tester) async {
    final buf = StringBuffer('diff --git a/huge.txt b/huge.txt\n'
        '--- a/huge.txt\n'
        '+++ b/huge.txt\n'
        '@@ -1,500 +1,500 @@\n');
    for (var i = 1; i <= 500; i++) {
      buf.writeln('+added-line-$i');
    }
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(child: DiffView(doc: parseUnifiedDiff(buf.toString()))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('added-line-1'), findsOneWidget);
    expect(find.byType(Text).evaluate().length, lessThan(120));

    await tester.drag(find.byType(ListView).first, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('added-line-500'), findsOneWidget);

    await tester.tap(find.text('huge.txt'));
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsNothing);
  });
}
