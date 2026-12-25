import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/diff.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/providers.dart';
import 'package:giteax/core/session.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/pages/login_page.dart';
import 'package:giteax/widgets/diff_view.dart';

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });

  test('zh / en 资源表 key 与占位符完全一致', () {
    expect(L10n.en.keys.toSet(), L10n.zh.keys.toSet());
    final ph = RegExp(r'\{([a-zA-Z0-9_]+)\}');
    for (final key in L10n.zh.keys) {
      final zh = L10n.zh[key]!;
      final en = L10n.en[key]!;
      expect(zh.trim(), isNotEmpty, reason: '$key 中文不能为空');
      expect(en.trim(), isNotEmpty, reason: '$key 英文不能为空');
      expect(
        ph.allMatches(en).map((m) => m[1]).toSet(),
        ph.allMatches(zh).map((m) => m[1]).toSet(),
        reason: '$key 中英文占位符不一致',
      );
    }
  });

  test('L10n.t 按当前语言与占位符返回文案', () {
    expect(t('nav.home'), '首页');
    expect(t('detail.filesChanged', {'count': 3}), '3 个文件变更 · ');
    L10n.lang = 'en';
    expect(t('nav.home'), 'Home');
    expect(t('detail.filesChanged', {'count': 3}), '3 files changed · ');
    expect(t('missing.key'), 'missing.key');
  });

  test('L10nDelegate.load 切换全局语言', () async {
    const delegate = L10nDelegate();
    expect(delegate.isSupported(const Locale('zh')), isTrue);
    expect(delegate.isSupported(const Locale('en')), isTrue);
    await delegate.load(const Locale('en'));
    expect(L10n.lang, 'en');
    await delegate.load(const Locale('zh'));
    expect(L10n.lang, 'zh');
  });

  testWidgets('登录页英文文案与错误提示', (tester) async {
    L10n.lang = 'en';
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
    expect(find.text('Connect and sign in'), findsOneWidget);
    expect(find.text('Server address'), findsOneWidget);
    expect(find.text('Trust self-signed certificate'), findsOneWidget);
    expect(find.text('连接并登录'), findsNothing);

    await tester.enterText(
      find.byType(TextField).first,
      'https://gitea.example.com',
    );
    await tester.tap(find.text('Connect and sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Enter an access token'), findsOneWidget);
  });

  testWidgets('英文 DiffView 空差异与文件标签', (tester) async {
    L10n.lang = 'en';
    final doc = parseUnifiedDiff(
      'diff --git a/a.txt b/a.txt\n'
      '--- /dev/null\n'
      '+++ b/a.txt\n'
      '@@ -0,0 +1 @@\n'
      '+hello\n',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGiteaxTheme(Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                DiffView(doc: doc),
                DiffView(doc: parseUnifiedDiff('')),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Added'), findsOneWidget);
    expect(find.text('No file differences (possibly an empty or merge commit)'), findsOneWidget);
  });
}
