/// 会话 JSONL 统计扫描（纯逻辑，无 Flutter 依赖，可 `dart run` 单测）。
///
/// 数据源：pi 会话文件每行一个 JSON entry（session-manager.js 实测）：
/// - `{"type":"message","message":{role, content, usage:{input,output,cacheRead,
///    cacheWrite,cost:{...total}}}}` —— assistant 消息带 usage/cost；
/// - `{"type":"usage",...,"kind":"cache_warm","provider","model","usage":{...}}`
///   —— 缓存保温等旁路用量；
/// - `{"type":"compaction",...,"usage":{...}}` —— 压缩摘要调用用量。
///
/// 口径：费用 = sum(usage.cost.total)（含 message/usage/compaction），
/// 条数 = user + assistant 消息条数。与 get_session_stats 对齐（真机复核项）。
library;

import 'dart:convert';

class SessionStats {
  const SessionStats({
    required this.userMessages,
    required this.assistantMessages,
    this.toolResults = 0,
    required this.messageEntries,
    required this.cost,
    required this.hasCost,
  });

  final int userMessages;
  final int assistantMessages;
  final int toolResults;

  /// `type=="message"` 的 entry 总数（与 pi `get_session_stats.totalMessages` 同口径：
  /// 不分 role 全计入，含 toolResult 等）。
  final int messageEntries;

  /// 汇总费用（美元）。
  final double cost;

  /// 会话中是否出现过带 cost 的 usage（false 时费用显示占位）。
  final bool hasCost;

  int get totalMessages => messageEntries;

  static const empty = SessionStats(
    userMessages: 0,
    assistantMessages: 0,
    messageEntries: 0,
    cost: 0,
    hasCost: false,
  );
}

double? _usageCost(Map<String, dynamic> usage) {
  final cost = usage['cost'];
  if (cost is Map) {
    final total = cost['total'];
    if (total is num) return total.toDouble();
  }
  return null;
}

/// 增量累加器（sync 行序列与 async 流共用同一套规则）。
class SessionStatsAccumulator {
  int user = 0;
  int assistant = 0;
  int toolResults = 0;
  int messageEntries = 0;
  double cost = 0;
  bool hasCost = false;

  void _addUsage(Object? usage) {
    if (usage is! Map) return;
    final c = _usageCost(usage.cast<String, dynamic>());
    if (c != null) {
      cost += c;
      hasCost = true;
    }
  }

  void add(String line) {
    // 快速过滤：只有 3 类 entry 有统计价值，避免对每行做完整 jsonDecode。
    if (!line.contains('"type"')) return;
    Object? decoded;
    try {
      decoded = jsonDecode(line);
    } catch (_) {
      return;
    }
    if (decoded is! Map) return;
    final type = decoded['type'];
    if (type == 'message') {
      // 与 pi getSessionStats 同口径：所有 message entry 全计入条数（不分 role），
      // assistant 与 toolResult 的 usage 计入费用。
      final msg = decoded['message'];
      if (msg is! Map) return;
      messageEntries++;
      final role = msg['role'];
      if (role == 'user') {
        user++;
      } else if (role == 'assistant') {
        assistant++;
      } else if (role == 'toolResult') {
        toolResults++;
      }
      _addUsage(msg['usage']);
    } else if (type == 'usage' || type == 'compaction' || type == 'branch_summary') {
      _addUsage(decoded['usage']);
    }
  }

  SessionStats get result => SessionStats(
        userMessages: user,
        assistantMessages: assistant,
        toolResults: toolResults,
        messageEntries: messageEntries,
        cost: cost,
        hasCost: hasCost,
      );
}

/// 扫描若干 JSONL 行 → 统计（纯函数，供单测）。
SessionStats scanSessionLines(Iterable<String> lines) {
  final acc = SessionStatsAccumulator();
  for (final line in lines) {
    acc.add(line);
  }
  return acc.result;
}

/// 流式扫描（大文件不整段载入内存；应用侧在 Isolate 内调用）。
Future<SessionStats> scanSessionStream(Stream<String> lines) async {
  final acc = SessionStatsAccumulator();
  await for (final line in lines) {
    acc.add(line);
  }
  return acc.result;
}

/// 格式化费用（设计口径：$0.42 两位小数；不足一分显示 <$0.01）。
String formatCost(SessionStats s) {
  if (!s.hasCost) return '—';
  if (s.cost <= 0) return '\$0.00';
  if (s.cost < 0.01) return '<\$0.01';
  return '\$${s.cost.toStringAsFixed(2)}';
}
