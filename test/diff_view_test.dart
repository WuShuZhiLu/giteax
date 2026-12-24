import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/diff.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/widgets/diff_view.dart';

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
}
