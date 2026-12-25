import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/links.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/file_page.dart';
import 'package:giteax/pages/tree_page.dart';
import 'package:giteax/widgets/markdown_view.dart';
import 'package:go_router/go_router.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('点 Markdown 里的同实例链接直接跳应用内页面', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (c, st) => Scaffold(
            body: MarkdownView(
              data: '先看 [issue 五](https://gitea.example.com/o/r/issues/5) 吧。',
              linkContext: const LinkContext(
                server: 'https://gitea.example.com',
                owner: 'o',
                repo: 'r',
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/repo/:owner/:name/issue/:num',
          builder: (c, st) => Scaffold(
            body: Text('ISSUE ${st.pathParameters['num']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(Session())],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 链接在 SelectableText 里，用 RenderEditable 按文本位置算点击点
    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    final plain = editable.widget.controller.text;
    final idx = plain.indexOf('issue 五');
    expect(idx, greaterThanOrEqualTo(0));
    final rect = editable.renderEditable.getLocalRectForCaret(
      TextPosition(offset: idx + 2),
    );
    await tester
        .tapAt(editable.renderEditable.localToGlobal(rect.center));
    await tester.pumpAndSettle();

    expect(find.text('ISSUE 5'), findsOneWidget);
  });

  testWidgets('目录页发现目标是文件时自动转到文件页', (tester) async {
    final md = '# 标题\n\nhello markdown\n';
    final bytes = utf8.encode(md);
    final adapter = FakeGiteaAdapter((o) {
      if (o.path == '/repos/o/r/contents/docs/a.md') {
        return FakeResponse({
          'name': 'a.md',
          'path': 'docs/a.md',
          'type': 'file',
          'size': bytes.length,
          'encoding': 'base64',
          'content': base64Encode(bytes),
        });
      }
      return const FakeResponse({'message': 'not found'}, status: 404);
    });
    final s = Session()..debugSetDio(fakeDio(adapter));
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (c, st) => TreePage(
            owner: 'o',
            name: 'r',
            path: 'docs/a.md',
            ref: 'main',
          ),
        ),
        GoRoute(
          path: '/repo/:owner/:name/blob',
          builder: (c, st) => FilePage(
            owner: st.pathParameters['owner']!,
            name: st.pathParameters['name']!,
            path: st.uri.queryParameters['path'] ?? '',
            ref: st.uri.queryParameters['ref'],
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FilePage), findsOneWidget);
    expect(find.textContaining('hello markdown'), findsOneWidget);
  });

  testWidgets('点 Markdown 里的百分号编码相对链接按解码路径跳转', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (c, st) => Scaffold(
            body: MarkdownView(
              data: '打开 [中文文档](00-AI%E4%B8%8E%E7%AB%AF%E4%BA%A7%E7%89%A9.md)。',
              linkContext: const LinkContext(
                server: 'https://gitea.example.com',
                owner: 'o',
                repo: 'r',
                ref: 'main',
                basePath: 'docs/common/index.md',
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/repo/:owner/:name/tree',
          builder: (c, st) => Scaffold(
            body: Text('TREE:${st.uri.queryParameters['path']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(Session())],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    final plain = editable.widget.controller.text;
    final idx = plain.indexOf('中文文档');
    expect(idx, greaterThanOrEqualTo(0));
    final rect = editable.renderEditable.getLocalRectForCaret(
      TextPosition(offset: idx + 1),
    );
    await tester.tapAt(editable.renderEditable.localToGlobal(rect.center));
    await tester.pumpAndSettle();

    expect(find.text('TREE:docs/common/00-AI与端产物.md'), findsOneWidget);
  });
}
