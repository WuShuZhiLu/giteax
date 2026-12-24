import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/file_page.dart';
import 'package:giteax/pages/repo_page.dart';
import 'package:go_router/go_router.dart';
import 'package:giteax/core/l10n.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.routes);

  final Map<String, dynamic> routes;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = routes[options.path];
    if (data == null) {
      return ResponseBody.fromString(
        jsonEncode({'message': 'not found'}),
        404,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _fakeDio(Map<String, dynamic> routes) {
  final d = Dio(BaseOptions(baseUrl: 'https://gitea.example.com/api/v1'));
  d.httpClientAdapter = _FakeAdapter(routes);
  return d;
}

String _readme() {
  final body = List.generate(
    24,
    (i) => '这是第 ${i + 1} 段正文，用来把 README 撑得比 240px 预览更高。',
  ).join('\n\n');
  return '# 项目说明\n\n预览开头标记\n\n$body\n\n结尾标记\n';
}

Map<String, dynamic> _routes(String md) {
  final bytes = utf8.encode(md);
  return {
    '/repos/o/r/contents/': [
      {
        'name': 'README.md',
        'path': 'README.md',
        'type': 'file',
        'size': bytes.length,
        'sha': 'abc123',
      },
    ],
    '/repos/o/r/contents/README.md': {
      'name': 'README.md',
      'path': 'README.md',
      'type': 'file',
      'size': bytes.length,
      'encoding': 'base64',
      'content': base64Encode(bytes),
    },
    '/repos/o/r/commits': [
      {
        'sha': '1234567890abcdef',
        'commit': {
          'message': 'init',
          'author': {'name': 'wushuzhilu', 'date': '2026-12-24T00:00:00Z'},
        },
        'stats': {'additions': 1, 'deletions': 0, 'total': 1},
        'files': [
          {'filename': 'README.md'},
        ],
      },
    ],
  };
}

Repo _repo() => Repo.fromJson({
      'id': 1,
      'name': 'r',
      'full_name': 'o/r',
      'owner': {'login': 'o'},
      'default_branch': 'main',
      'description': 'demo',
    });

Future<void> _pumpCodeTab(WidgetTester tester, Session s, Repo repo) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, st) => Scaffold(
          body: CodeTab(
            owner: 'o',
            name: 'r',
            repo: repo,
            branch: 'main',
            onPickBranch: () {},
          ),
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
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('代码页：点「查看全文」进入文件页并显示完整 README', (tester) async {
    final md = _readme();
    final s = Session()..debugSetDio(_fakeDio(_routes(md)));
    await _pumpCodeTab(tester, s, _repo());

    expect(find.text('查看全文'), findsOneWidget);
    await tester.tap(find.text('查看全文'));
    await tester.pumpAndSettle();

    expect(find.byType(FilePage), findsOneWidget);
    expect(find.textContaining('结尾标记'), findsOneWidget);
  });

  testWidgets('代码页：直接点 README 预览正文也能进入文件页', (tester) async {
    final md = _readme();
    final s = Session()..debugSetDio(_fakeDio(_routes(md)));
    await _pumpCodeTab(tester, s, _repo());

    expect(find.textContaining('预览开头标记'), findsOneWidget);
    await tester.tap(
      find.textContaining('预览开头标记'),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(find.byType(FilePage), findsOneWidget);
    expect(find.textContaining('结尾标记'), findsOneWidget);
  });
}
