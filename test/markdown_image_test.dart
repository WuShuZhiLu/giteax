import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/links.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/widgets/markdown_view.dart';
import 'package:giteax/core/l10n.dart';

Widget _wrap(Widget child, Session s) => ProviderScope(
      overrides: [sessionProvider.overrideWithValue(s)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildGiteaxTheme(Brightness.dark),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

const _ctx = LinkContext(
  server: 'https://gitea.example.com',
  owner: 'o',
  repo: 'r',
  ref: 'main',
  basePath: 'docs/README.md',
);

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('相对图片改写为 raw 地址并带同源 Token', (tester) async {
    final s = Session()..token = 'secret-token';
    await tester.pumpWidget(_wrap(
      const MarkdownView(data: '![示意图](img/a.png)\n', linkContext: _ctx),
      s,
    ));
    await tester.pump();

    final img = tester.widget<Image>(find.byType(Image));
    final net = img.image as NetworkImage;
    expect(
      net.url,
      'https://gitea.example.com/api/v1/repos/o/r/raw/docs/img/a.png?ref=main',
    );
    expect(net.headers?['Authorization'], 'token secret-token');

    // 测试环境无网络，由 errorBuilder 兜底，不应抛异常
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('外域图片不携带 Token', (tester) async {
    final s = Session()..token = 'secret-token';
    await tester.pumpWidget(_wrap(
      const MarkdownView(
        data: '![外图](https://cdn.example.org/x.png)\n',
        linkContext: _ctx,
      ),
      s,
    ));
    await tester.pump();

    final img = tester.widget<Image>(find.byType(Image));
    final net = img.image as NetworkImage;
    expect(net.url, 'https://cdn.example.org/x.png');
    expect(net.headers, isNull);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });
}
