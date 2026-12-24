import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/repo_page.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Session _session(FakeGiteaAdapter adapter) =>
    Session()..debugSetDio(fakeDio(adapter));

Map<String, dynamic> _refsRoutes( {bool tagsFail = false} ) => {
      '/repos/o/r/branches': [
        {
          'name': 'main',
          'commit': {'id': 'aaa'},
        },
        {
          'name': 'dev',
          'commit': {'id': 'bbb'},
        },
      ],
      '/repos/o/r/tags': tagsFail
          ? {'__status': 404}
          : [
              {'name': 'v1.0.0'},
              {'name': 'v0.9.0'},
            ],
    };

FakeGiteaAdapter _adapter({bool tagsFail = false}) {
  final routes = _refsRoutes(tagsFail: tagsFail);
  return FakeGiteaAdapter((o) {
    if (tagsFail && o.path == '/repos/o/r/tags') {
      return const FakeResponse({'message': 'not found'}, status: 404);
    }
    final data = routes[o.path];
    if (data == null) {
      return const FakeResponse({'message': 'not found'}, status: 404);
    }
    return FakeResponse(data, headers: {'x-total-count': '${(data as List).length}'});
  });
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  test('api.tags 返回标签名列表', () async {
    final s = _session(_adapter());
    final tags = await s.api.tags('o', 'r');
    expect(tags, ['v1.0.0', 'v0.9.0']);
  });

  testWidgets('切换面板同时列出分支与标签，选中标签返回其名称', (tester) async {
    final s = _session(_adapter());
    String? picked;
    await tester.pumpWidget(MaterialApp(
      theme: buildGiteaxTheme(Brightness.dark),
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                picked = await pickBranch(ctx, s, 'o', 'r', 'main');
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('切换分支 / 标签'), findsOneWidget);
    expect(find.text('main'), findsOneWidget);
    expect(find.text('dev'), findsOneWidget);
    expect(find.text('标签'), findsOneWidget);
    expect(find.text('v1.0.0'), findsOneWidget);
    expect(find.text('v0.9.0'), findsOneWidget);

    await tester.tap(find.text('v1.0.0'));
    await tester.pumpAndSettle();
    expect(picked, 'v1.0.0');
  });

  testWidgets('标签接口失败时仍可正常选择分支', (tester) async {
    final s = _session(_adapter(tagsFail: true));
    String? picked;
    await tester.pumpWidget(MaterialApp(
      theme: buildGiteaxTheme(Brightness.dark),
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                picked = await pickBranch(ctx, s, 'o', 'r', 'main');
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('dev'), findsOneWidget);
    expect(find.text('标签'), findsNothing);

    await tester.tap(find.text('dev'));
    await tester.pumpAndSettle();
    expect(picked, 'dev');
  });
}
