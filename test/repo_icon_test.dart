import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/l10n.dart';
import 'package:giteax/core/models.dart';
import 'package:giteax/core/theme.dart';
import 'package:giteax/widgets/common.dart';
import 'package:giteax/widgets/repo_icon.dart';

Repo _repo() => Repo.fromJson({
      'id': 1,
      'name': 'giteax',
      'full_name': 'acme/giteax',
      'owner': {'login': 'acme', 'avatar_url': ''},
      'description': 'demo',
      'default_branch': 'main',
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => L10n.lang = 'zh');

  test('仓库图标沿用原型 SVG 路径', () {
    final proto = File('giteax-prototype.html').readAsStringSync();
    final repoLine = proto.split('\n').firstWhere((l) => l.contains("repo:'"));
    for (final d in [
      'M5 4.5A2.5 2.5 0 0 1 7.5 2H19a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1H7.5A2.5 2.5 0 0 1 5 17.5z',
      'M5 17.5A2.5 2.5 0 0 1 7.5 15H20',
      'M9 7h6',
    ]) {
      expect(repoIconSvg, contains(d));
      expect(repoLine, contains(d));
    }
    expect(repoIconSvg, contains('stroke-width="1.8"'));
    expect(proto, contains('stroke-width="1.8"'));
  });

  testWidgets('仓库卡片使用与原型一致的仓库图标', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildGiteaxTheme(Brightness.light),
      home: Scaffold(body: RepoRow(repo: _repo())),
    ));
    await tester.pump();
    expect(find.byType(RepoIcon), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_outlined), findsNothing);
  });
}
