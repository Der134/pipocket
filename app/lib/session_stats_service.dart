/// 会话统计服务：Isolate 扫描 JSONL + 按 (mtime,size) 缓存。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'session_stats.dart';

class _CacheEntry {
  const _CacheEntry(this.mtimeMs, this.size, this.stats);
  final int mtimeMs;
  final int size;
  final SessionStats stats;
}

/// 扫描单个会话文件的统计（顶层函数：必须可传入 Isolate.run）。
Future<SessionStats> _scanFile(String path) {
  return scanSessionStream(File(path)
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter()));
}

/// 会话统计服务（内存缓存；应用生命周期内有效）。
class SessionStatsService {
  SessionStatsService._();
  static final instance = SessionStatsService._();

  final Map<String, _CacheEntry> _cache = {};

  /// 取某会话文件统计。文件不存在/读失败 → [SessionStats.empty]。
  Future<SessionStats> statsFor(String path) async {
    FileStat st;
    try {
      st = await File(path).stat();
    } catch (_) {
      return SessionStats.empty;
    }
    final cached = _cache[path];
    if (cached != null &&
        cached.mtimeMs == st.modified.millisecondsSinceEpoch &&
        cached.size == st.size) {
      return cached.stats;
    }
    SessionStats stats;
    try {
      stats = await Isolate.run(() => _scanFile(path));
    } catch (_) {
      stats = SessionStats.empty;
    }
    _cache[path] = _CacheEntry(
      st.modified.millisecondsSinceEpoch,
      st.size,
      stats,
    );
    return stats;
  }

  /// 清空缓存（引擎重启/切换工作区后调用）。
  void clear() => _cache.clear();
}
