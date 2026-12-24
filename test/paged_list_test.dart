import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/api.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/widgets/paged_list.dart';
import 'package:giteax/core/l10n.dart';

Widget _wrap(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildGiteaxTheme(Brightness.dark),
      home: Scaffold(body: child),
    );

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('客户端过滤（rawCount < pageSize 但未到 total）不会提前结束', (tester) async {
    // 第 1 页服务端返回 3 条（含 2 条被过滤掉的 PR），只显示 1 条；total=4
    final pages = <int, PageResult<String>>{
      1: const PageResult(['issue-1'], rawCount: 3, total: 4),
      2: const PageResult(['issue-3'], rawCount: 1, total: 4),
    };
    await tester.pumpWidget(_wrap(PagedListView<String>(
      loader: (page) async => pages[page]!,
      itemBuilder: (c, it) => Text(it),
    )));
    await tester.pumpAndSettle();

    expect(find.text('issue-1'), findsOneWidget);
    expect(find.text('加载更多'), findsOneWidget);

    await tester.tap(find.text('加载更多'));
    await tester.pumpAndSettle();

    expect(find.text('issue-3'), findsOneWidget);
    expect(find.text('加载更多'), findsNothing, reason: 'rawSeen=4 达到 total');
  });

  testWidgets('无 X-Total-Count 时按本页原始条数判定结束', (tester) async {
    await tester.pumpWidget(_wrap(PagedListView<String>(
      loader: (page) async =>
          const PageResult(['only'], rawCount: 1),
      itemBuilder: (c, it) => Text(it),
    )));
    await tester.pumpAndSettle();

    expect(find.text('only'), findsOneWidget);
    expect(find.text('加载更多'), findsNothing);
  });

  testWidgets('有 X-Total-Count 时直到底部不再出现加载更多', (tester) async {
    await tester.pumpWidget(_wrap(PagedListView<String>(
      loader: (page) async => PageResult(
        List.generate(page == 1 ? 2 : 1, (i) => 'item-$page-$i'),
        rawCount: page == 1 ? 2 : 1,
        total: 3,
      ),
      itemBuilder: (c, it) => Text(it),
      pageSize: 2,
    )));
    await tester.pumpAndSettle();
    expect(find.text('加载更多'), findsOneWidget);
    await tester.tap(find.text('加载更多'));
    await tester.pumpAndSettle();
    expect(find.text('item-2-0'), findsOneWidget);
    expect(find.text('加载更多'), findsNothing);
  });
}
