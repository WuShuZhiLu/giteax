import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers.dart';
import 'core/session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final session = Session();
  // 立即进入首帧：未登录直接进登录页；有已保存 Token 时登录页显示自动登录进度，
  // 成功自动跳转主页，失败留在登录页显示错误并可重试。
  runApp(
    ProviderScope(
      overrides: [sessionProvider.overrideWithValue(session)],
      child: const GiteaxApp(),
    ),
  );
}
