import 'dart:convert';

import 'models.dart';
import 'nav.dart';

/// 一次后台轮询的结果：[fresh] 为需要发系统通知的新未读通知，
/// [nextSeen] 为写回本地用于去重的未读 id 集合。
class PollOutcome {
  const PollOutcome({required this.fresh, required this.nextSeen});
  final List<AppNotification> fresh;
  final Set<int> nextSeen;
}

/// 计算本轮需要提醒的通知。
///
/// - 首次轮询（[initialized] 为 false）只建立基线，不补发历史未读；
/// - 只提醒服务端未读且本地未标已读、且此前未提醒过的通知；
/// - 已读 / 不再未读的历史 id 从已见集合中淘汰，避免无限增长（上限 500）。
PollOutcome computePollOutcome({
  required List<AppNotification> fetched,
  required Set<int> seenIds,
  required Set<int> localReadIds,
  required bool initialized,
}) {
  final unread = fetched
      .where((n) => n.unread && n.id > 0 && !localReadIds.contains(n.id))
      .toList();
  final unreadIds = unread.map((n) => n.id).toSet();
  if (!initialized) {
    return PollOutcome(fresh: const [], nextSeen: unreadIds);
  }
  final fresh = unread.where((n) => !seenIds.contains(n.id)).toList();
  final next = <int>{
    ...seenIds.where(unreadIds.contains),
    ...unreadIds,
  };
  while (next.length > 500) {
    next.remove(next.first);
  }
  return PollOutcome(fresh: fresh, nextSeen: next);
}

/// 当前时间（当天分钟数）是否落在免打扰时段内；支持跨午夜（如 22:00–07:00）。
bool inQuietHours(int nowMinutes, int startMinutes, int endMinutes) {
  if (startMinutes < 0 || endMinutes < 0 || startMinutes == endMinutes) {
    return false;
  }
  if (startMinutes < endMinutes) {
    return nowMinutes >= startMinutes && nowMinutes < endMinutes;
  }
  return nowMinutes >= startMinutes || nowMinutes < endMinutes;
}

/// 通知点击后的应用内路由（与通知页跳转规则保持一致）。
String notificationPayload(AppNotification n) {
  if (n.kind == 'pull' && n.number != null) {
    return prRoute(n.repoOwner, n.repoName, n.number!);
  }
  if (n.kind == 'issue' && n.number != null) {
    return issueRoute(n.repoOwner, n.repoName, n.number!);
  }
  if (n.kind == 'commit' && n.commitSha != null) {
    return commitRoute(n.repoOwner, n.repoName, n.commitSha!);
  }
  if (n.repoOwner.isNotEmpty && n.repoName.isNotEmpty) {
    return repoRoute(n.repoOwner, n.repoName);
  }
  return '/';
}

Set<int> parseIntSet(String? raw) {
  if (raw == null || raw.isEmpty) return <int>{};
  try {
    final list = jsonDecode(raw);
    if (list is List) {
      return list
          .map((e) => e is int ? e : int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toSet();
    }
  } catch (_) {}
  return <int>{};
}
