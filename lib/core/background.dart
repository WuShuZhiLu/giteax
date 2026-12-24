import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'models.dart';
import 'notification_poller.dart';
import 'session.dart';

/// WorkManager 任务与唯一名称。
const String bgTaskName = 'giteax.notif.poll';
const String bgUniqueName = 'giteax.notif.poll.periodic';

/// 系统通知（flutter_local_notifications 封装）：初始化、权限、展示与点击回调。
/// 所有平台调用都捕获异常，测试 / 非 Android 环境不会崩溃。
class SystemNotifications {
  SystemNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _inited = false;

  /// 点击系统通知后待处理的应用内路由（由 GiteaxApp 消费）。
  static final ValueNotifier<String?> pendingPayload = ValueNotifier<String?>(null);

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'giteax_notifications',
    'Giteax notifications',
    description: 'Unread notifications and review requests',
    importance: Importance.defaultImportance,
  );

  static Future<void> init() async {
    if (_inited) return;
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const settings = InitializationSettings(android: android);
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (resp) {
          final payload = resp.payload;
          if (payload != null && payload.isNotEmpty) {
            pendingPayload.value = payload;
          }
        },
      );
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_channel);
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        final payload = launch?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          pendingPayload.value = payload;
        }
      }
      _inited = true;
    } catch (e) {
      debugPrint('SystemNotifications init failed: $e');
    }
  }

  static Future<bool> requestPermission() async {
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidPlugin?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> show(AppNotification n, String payload) async {
    try {
      await init();
      final title = n.subjectTitle.isNotEmpty
          ? n.subjectTitle
          : (n.repoFullName.isNotEmpty ? n.repoFullName : 'Giteax');
      final body = n.repoFullName.isNotEmpty ? n.repoFullName : 'Giteax';
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'giteax_notifications',
          'Giteax notifications',
          channelDescription: 'Unread notifications and review requests',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      );
      await _plugin.show(
        n.id & 0x7fffffff,
        title,
        body,
        details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('SystemNotifications show failed: $e');
    }
  }
}

/// 后台轮询的调度：开启时注册周期任务（间隔变化用 update 更新），关闭 / 登出时取消。
class NotificationScheduler {
  NotificationScheduler._();

  static Future<void> sync(Session s) async {
    try {
      await Workmanager().initialize(notificationCallbackDispatcher);
      if (s.loggedIn && s.notifEnabled && s.token.isNotEmpty) {
        await Workmanager().registerPeriodicTask(
          bgUniqueName,
          bgTaskName,
          frequency: Duration(minutes: s.notifInterval),
          constraints: Constraints(networkType: NetworkType.connected),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
          backoffPolicy: BackoffPolicy.linear,
          backoffPolicyDelay: const Duration(minutes: 5),
        );
      } else {
        await Workmanager().cancelByUniqueName(bgUniqueName);
      }
    } catch (e) {
      debugPrint('NotificationScheduler sync failed: $e');
    }
  }
}

/// WorkManager 后台入口（独立 isolate）：初始化插件后执行一次轮询。
@pragma('vm:entry-point')
void notificationCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await runBackgroundPoll();
    } catch (e) {
      debugPrint('background poll failed: $e');
    }
    return true;
  });
}

/// 后台执行一次通知轮询；[now] / [show] / [loadSession] 便于测试注入。
Future<void> processBackgroundPoll({
  required SharedPreferences prefs,
  required List<AppNotification> fetched,
  required DateTime now,
  required Future<void> Function(AppNotification n, String payload) show,
  bool? enabledOverride,
}) async {
  final enabled = enabledOverride ?? (prefs.getBool('notifEnabled') ?? false);
  if (!enabled) return;
  final seen = parseIntSet(prefs.getString('notifSeenIds'));
  final localRead = parseIntSet(prefs.getString('localRead'));
  final initialized = prefs.getBool('notifSeenInitialized') ?? false;
  final outcome = computePollOutcome(
    fetched: fetched,
    seenIds: seen,
    localReadIds: localRead,
    initialized: initialized,
  );
  final quietOn = prefs.getBool('notifQuietEnabled') ?? false;
  final quiet = quietOn &&
      inQuietHours(
        now.hour * 60 + now.minute,
        prefs.getInt('notifQuietStart') ?? 22 * 60,
        prefs.getInt('notifQuietEnd') ?? 7 * 60,
      );
  if (!quiet) {
    for (final n in outcome.fresh) {
      try {
        await show(n, notificationPayload(n));
      } catch (e) {
        debugPrint('notify failed: $e');
      }
    }
  }
  await prefs.setString('notifSeenIds', jsonEncode(outcome.nextSeen.toList()));
  await prefs.setBool('notifSeenInitialized', true);
}

/// 读取本地偏好与安全存储里的 Token，拉取通知并发送系统通知。
Future<void> runBackgroundPoll() async {
  final prefs = await SharedPreferences.getInstance();
  if (!(prefs.getBool('notifEnabled') ?? false)) return;
  final session = await Session.loadForBackground();
  if (session == null) return;
  final fetched = await session.api.notifications();
  await processBackgroundPoll(
    prefs: prefs,
    fetched: fetched,
    now: DateTime.now(),
    show: SystemNotifications.show,
  );
}
