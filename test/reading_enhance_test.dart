import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/links.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/file_page.dart';
import 'package:giteax/widgets/code_view.dart';
import 'package:giteax/widgets/image_viewer.dart';
import 'package:giteax/widgets/markdown_view.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Widget _wrapCode(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildGiteaxTheme(Brightness.dark),
      home: Scaffold(
        body: Center(child: SizedBox(height: 400, width: 400, child: child)),
      ),
    );

bool _hasHighlightBg(InlineSpan span) {
  if (span is TextSpan) {
    if (span.style?.backgroundColor != null) return true;
    return (span.children ?? const <InlineSpan>[]).any(_hasHighlightBg);
  }
  return false;
}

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
  testWidgets('代码视图文件内搜索：大小写不敏感、高亮、上下跳转与计数', (tester) async {
    final lines = List.generate(
      100,
      (i) => i == 24 || i == 49 || i == 79
          ? 'int x = TargetNeedle; // line ${i + 1}'
          : 'final v$i = $i;',
    );
    final code = lines.join('\n');
    await tester.pumpWidget(
      _wrapCode(CodeView(code: code, ext: 'dart', title: 'demo.dart', maxLines: 4000)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('搜索'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'targetneedle');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('1/3'), findsOneWidget);
    final pos = tester.state<ScrollableState>(find.byType(Scrollable).last).position;
    expect(pos.pixels, greaterThan(0), reason: '应自动滚动到首个匹配行');

    // 匹配行文字带黄底高亮
    final matchLine = find.byWidgetPredicate(
      (w) => w is Text && w.textSpan?.toPlainText() == lines[24],
    );
    expect(matchLine, findsOneWidget);
    final span = tester.widget<Text>(matchLine).textSpan!;
    expect(_hasHighlightBg(span), isTrue);

    final before = pos.pixels;
    await tester.tap(find.byTooltip('下一个'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('2/3'), findsOneWidget);
    expect(pos.pixels, greaterThan(before));

    await tester.tap(find.byTooltip('下一个'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('3/3'), findsOneWidget);

    await tester.tap(find.byTooltip('上一个'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('2/3'), findsOneWidget);

    // 无匹配时显示 0/0 且上下按钮禁用
    await tester.enterText(find.byType(TextField), 'no-such-token-xyz');
    await tester.pump();
    expect(find.text('0/0'), findsOneWidget);

    await tester.tap(find.byTooltip('关闭搜索'));
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('代码视图一键复制当前代码', (tester) async {
    String? copied;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    const code = 'int a = 1;\nint b = 2;';
    await tester.pumpWidget(
      _wrapCode(const CodeView(code: code, ext: 'dart', title: 'demo.dart')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('复制代码'));
    await tester.pumpAndSettle();
    expect(copied, code);
    expect(find.text('已复制 2 行代码'), findsOneWidget);
  });

  testWidgets('Markdown 图片点击打开全屏预览并可关闭', (tester) async {
    final s = Session()..token = 'secret-token';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: MarkdownView(
                data: '![示意图](img/a.png)\n',
                linkContext: _ctx,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byType(Image).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ImagePreviewDialog), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    final dialogImg = tester.widget<Image>(
      find.descendant(
        of: find.byType(ImagePreviewDialog),
        matching: find.byType(Image),
      ),
    );
    final net = dialogImg.image as NetworkImage;
    expect(
      net.url,
      'https://gitea.example.com/api/v1/repos/o/r/raw/docs/img/a.png?ref=main',
    );
    expect(net.headers?['Authorization'], 'token secret-token');

    await tester.tap(find.byTooltip('关闭'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ImagePreviewDialog), findsNothing);
  });

  testWidgets('文件页图片预览点击可打开全屏查看', (tester) async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.path.endsWith('/contents/logo.png')) {
        return const FakeResponse({
          'name': 'logo.png',
          'path': 'logo.png',
          'size': 123,
          'content': '',
        });
      }
      return const FakeResponse({'message': 'not found'}, status: 404);
    });
    final s = Session()
      ..server = 'https://gitea.example.com'
      ..token = 'tok'
      ..loggedIn = true;
    s.debugSetDio(
      fakeDio(adapter, baseUrl: 'https://gitea.example.com/api/v1')
        ..options.headers['Authorization'] = 'token tok',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          home: const FilePage(owner: 'o', name: 'r', path: 'logo.png', ref: 'main'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PNG · 123 B'), findsOneWidget);

    await tester.tap(find.byType(Image).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ImagePreviewDialog), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    final dialogImg = tester.widget<Image>(
      find.descendant(
        of: find.byType(ImagePreviewDialog),
        matching: find.byType(Image),
      ),
    );
    final net = dialogImg.image as NetworkImage;
    expect(net.url, contains('/repos/o/r/raw/logo.png'));
    expect(net.headers?['Authorization'], 'token tok');
  });
}
