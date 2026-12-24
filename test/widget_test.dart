import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/diff.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/login_page.dart';
import 'package:giteax/widgets/code_view.dart';
import 'package:giteax/widgets/diff_view.dart';
import 'package:giteax/widgets/markdown_view.dart';
import 'package:giteax/core/l10n.dart';

Widget _wrap(Widget child, {Session? session}) {
  return ProviderScope(
    overrides: [sessionProvider.overrideWithValue(session ?? Session())],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildGiteaxTheme(Brightness.dark),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  testWidgets('login page renders and rejects empty token', (tester) async {
    final s = Session();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(s)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildGiteaxTheme(Brightness.dark),
          home: const LoginPage(),
        ),
      ),
    );
    expect(find.text('连接并登录'), findsOneWidget);
    expect(find.text('服务器地址'), findsOneWidget);
    expect(find.text('信任自签证书'), findsOneWidget);
    expect(find.text('HTTPS'), findsOneWidget);
    expect(find.text('HTTP'), findsOneWidget);

    // 显式 HTTPS 地址应正确拼接协议
    await tester.enterText(find.byType(TextField).first, 'https://gitea.example.com');
    await tester.tap(find.text('连接并登录'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('请填写访问令牌'), findsOneWidget);
  });

  testWidgets('code view renders highlighted lines without overflow', (tester) async {
    const code = '#include "device.h"\n\n'
        'static const int x = 0x1F; // comment\n'
        'const char *name = "CH585";\n'
        'void main(void) {\n'
        '    return;\n'
        '}\n';
    await tester.pumpWidget(
      _wrap(
        const SingleChildScrollView(
          child: CodeView(code: code, ext: 'c', title: 'drivers/ch585/device.c'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('device.c'), findsOneWidget);
  });

  testWidgets('markdown and diff views render', (tester) async {
    final doc = parseUnifiedDiff(
      'diff --git a/a.txt b/a.txt\n'
      '--- a/a.txt\n'
      '+++ b/a.txt\n'
      '@@ -1,2 +1,3 @@\n'
      ' line1\n'
      '-old\n'
      '+new\n'
      '+added\n',
    );
    expect(doc.files.length, 1);
    expect(doc.files.first.additions, 2);
    expect(doc.files.first.deletions, 1);
    await tester.pumpWidget(
      _wrap(
        SingleChildScrollView(
          child: Column(
            children: [
              const MarkdownView(data: '# Title\n\nHello **world**\n\n- a\n- b\n\n`code`\n'),
              DiffView(doc: doc),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Title'), findsOneWidget);
  });

  testWidgets('empty diff renders note', (tester) async {
    final doc = parseUnifiedDiff('');
    await tester.pumpWidget(_wrap(DiffView(doc: doc)));
    expect(find.textContaining('没有文件差异'), findsOneWidget);
  });
}
