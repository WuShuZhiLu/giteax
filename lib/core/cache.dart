/// 进程内只读响应缓存：有 TTL 与条目上限，按最近使用淘汰。
/// 仅用于变化不频繁的只读接口，通知 / Issue / PR / 用户列表等不缓存。
class ResponseCache {
  ResponseCache({this.maxEntries = 160, this.ttl = const Duration(seconds: 90)});

  final int maxEntries;
  final Duration ttl;

  final Map<String, _Entry> _entries = <String, _Entry>{};

  int get length => _entries.length;

  Object? get(String key) {
    final e = _entries[key];
    if (e == null) return null;
    if (!DateTime.now().isBefore(e.expiresAt)) {
      _entries.remove(key);
      return null;
    }
    // 最近使用移到末尾，便于淘汰最久未用条目。
    _touch(key);
    return e.data;
  }

  void _touch(String key) {
    final e = _entries.remove(key);
    if (e != null) _entries[key] = e;
  }

  void set(String key, Object data) {
    _entries.remove(key);
    _entries[key] = _Entry(data, DateTime.now().add(ttl));
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  void clear() => _entries.clear();
}

class _Entry {
  const _Entry(this.data, this.expiresAt);
  final Object data;
  final DateTime expiresAt;
}
