/// **实时**会话用量/时延统计（与 pi TUI 同口径，全部客户端现算，零 token、零额外 RPC）。
///
/// 与既有 [SessionStats]（`session_stats.dart`，**扫描会话文件**得条数/费用）职责不同：
/// 本模块处理**已解析的 `usage` 与实时事件时间**，供聊天页底栏与统计面板使用。
///
/// 口径来源（回源随包资产 `dist/modes/interactive/components/footer.js`）：
/// - 用量累加：assistant 消息的 `message.usage`、toolResult 的 `usage`、
///   `usage`/`compaction`/`branch_summary` 条目的 `usage` 全部并入同一组 totals；
/// - 缓存命中率 = `cacheRead / (input + cacheRead + cacheWrite)`。
///   TUI 的底栏逐条取**最新一条**；本模块面板用**会话总计** —— 与需求截图自带算术一致：
///   `401,350,400 / (1,296,748 + 401,350,400) = 99.7%`，且 `1,296,748 + 401,350,400 + 688,483 = 403,335,631`（总量）。
///
/// 为什么必须是纯 Dart：公式要能离线单测（`tools/run-logic-tests.ps1`），而 UI 层依赖 flutter 起不来。
library;

/// 用量总计（字段名与 pi `usage` 一致）。
class UsageTotals {
  int input = 0;
  int output = 0;
  int cacheRead = 0;
  int cacheWrite = 0;
  double cost = 0;

  /// 缓存命中率的分母（= 这一轮真正送进模型的输入口径）。
  int get cacheableInput => input + cacheRead + cacheWrite;

  /// 总量 = 未缓存输入 + 缓存读取 + 缓存写入 + 输出。
  int get total => input + cacheRead + cacheWrite + output;

  /// 缓存命中率（%）；无输入口径 ⇒ null（UI 显示 `—`，不猜）。
  double? get cacheHitRate =>
      cacheableInput > 0 ? cacheRead / cacheableInput * 100 : null;
}

/// 把一条 pi `usage` 并入总计；缺字段按 0 计（不抛）。
void addUsage(UsageTotals t, Map<String, dynamic>? u) {
  if (u == null) return;
  int i(String k) => (u[k] as num?)?.toInt() ?? 0;
  t.input += i('input');
  t.output += i('output');
  t.cacheRead += i('cacheRead');
  t.cacheWrite += i('cacheWrite');
  final c = u['cost'];
  if (c is num) {
    t.cost += c.toDouble();
  } else if (c is Map) {
    t.cost += (c['total'] as num?)?.toDouble() ?? 0;
  }
}

/// 实时统计快照。
///
/// **哪些字段会缺失（如实标注，UI 一律显示 `—`，绝不猜）**：
/// - `rounds` / `steps` / `toolCalls`：由**当前渲染的消息**数出（历史会话同样可得）；
/// - `modelSeconds` / `ttftMs` / `tps`：只统计 App **实时观测过**的消息（历史/导入会话无时长数据 ⇒ null）；
/// - `toolSeconds`：App 实时观测的 `tool_execution_start → tool_execution_end` 之和（历史同样缺）。
class LiveStats {
  const LiveStats({
    required this.rounds,
    required this.steps,
    required this.toolCalls,
    required this.totals,
    this.modelSeconds,
    this.toolSeconds,
    this.ttftMs,
  });

  final int rounds;
  final int steps;
  final int toolCalls;
  final UsageTotals totals;
  final double? modelSeconds;
  final double? toolSeconds;
  final double? ttftMs;

  /// 输出速度（tok/s）= 输出 tokens ÷ 模型用时；任一缺失 ⇒ null。
  double? get tps {
    final s = modelSeconds;
    if (s == null || s <= 0 || totals.output <= 0) return null;
    return totals.output / s;
  }

  /// 底栏主串（需求截图左侧）：`12 轮 · 938 步 · 291 tok/s`。
  String get stripPrimary {
    final t = tps;
    return '$rounds 轮 · $steps 步 · ${t == null ? '—' : '${t.round()} tok/s'}';
  }

  /// 底栏副串（需求截图右侧）：`403M tok · 缓存命中 99.7%`。
  String get stripSecondary {
    final r = totals.cacheHitRate;
    return '${fmtTokensCompact(totals.total)} tok · 缓存命中 '
        '${r == null ? '—' : '${r.toStringAsFixed(1)}%'}';
  }

  /// 窄屏（手机）用的短副串：省掉「缓存命中」四字，语义不变 —— `1.6M tok · 95.2%`。
  ///
  /// 为什么手机不直接隐藏副串：缓存命中率是这条状态条最有信息量的数值之一，
  /// 而窄屏放不下的是**标签**而不是数值。
  String get stripSecondaryShort {
    final r = totals.cacheHitRate;
    return '${fmtTokensCompact(totals.total)} tok · '
        '${r == null ? '—' : '${r.toStringAsFixed(1)}%'}';
  }
}

/// 事件驱动累加器。**时间一律由调用方传入**（不读系统时钟）⇒ 纯函数式、可离线单测。
class LiveStatsAccumulator {
  final UsageTotals totals = UsageTotals();
  double _modelMs = 0;
  double _toolMs = 0;
  double _ttftMs = 0;
  int _ttftSamples = 0;

  /// 从一条消息的 `usage` 累加（assistant / toolResult / compaction 都走这里）。
  void addMessageUsage(Map<String, dynamic>? usage) => addUsage(totals, usage);

  /// 一次完整模型调用（消息）耗时。
  void addModelDuration(Duration d) => _modelMs += d.inMilliseconds;

  /// 首 token 延迟样本（TTFT）。
  void addTtft(Duration d) {
    _ttftMs += d.inMilliseconds;
    _ttftSamples++;
  }

  /// 一次工具调用耗时（`tool_execution_start → end`）。
  void addToolDuration(Duration d) => _toolMs += d.inMilliseconds;

  /// 组装快照；轮/步/工具数由调用方从**渲染层消息**数出 —— 单一事实源，避免双计。
  LiveStats snapshot({
    required int rounds,
    required int steps,
    required int toolCalls,
  }) =>
      LiveStats(
        rounds: rounds,
        steps: steps,
        toolCalls: toolCalls,
        totals: totals,
        modelSeconds: _modelMs > 0 ? _modelMs / 1000 : null,
        toolSeconds: _toolMs > 0 ? _toolMs / 1000 : null,
        ttftMs: _ttftSamples > 0 ? _ttftMs / _ttftSamples : null,
      );

  void reset() {
    totals
      ..input = 0
      ..output = 0
      ..cacheRead = 0
      ..cacheWrite = 0
      ..cost = 0;
    _modelMs = 0;
    _toolMs = 0;
    _ttftMs = 0;
    _ttftSamples = 0;
  }
}

/// 紧凑 token 数（底栏用；对齐需求截图 `403M tok` / `372M tok`）。
///
/// 分级（与截图可见值一致）：`<1k` 原样 → `<1M` 一位小数 `12.5k` → `<10M` 一位小数 `1.3M`
/// → 更大取整 `403M` → `B` 级两位小数 `2.50B`。
String fmtTokensCompact(int n) {
  if (n < 1000) return '$n';
  if (n < 1000000) return '${(n / 1000).toStringAsFixed(1)}k';
  if (n < 10000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n < 1000000000) return '${(n / 1000000).round()}M';
  return '${(n / 1000000000).toStringAsFixed(2)}B';
}

/// 千分位完整 token 数（面板用；对齐需求截图 `403,335,631 tok`）。
String fmtTokensFull(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// 时长（面板用；对齐需求截图 `80 分 21 秒` / `179 分 24 秒` —— **不折算成「时」**）。
String fmtDuration(double? seconds) {
  if (seconds == null) return '—';
  final s = seconds.round();
  if (s < 60) return '$s 秒';
  return '${s ~/ 60} 分 ${s % 60} 秒';
}

/// 毫秒时长（TTFT；需求截图写 `2.5秒` ⇒ 秒为单位保留一位小数）。
String fmtTtft(double? ms) {
  if (ms == null) return '—';
  if (ms < 1000) return '${ms.round()} 毫秒';
  return '${(ms / 1000).toStringAsFixed(1)} 秒';
}

/// 输出速度（面板用；需求截图 `292 tok/s`）。
String fmtTps(double? tps) => tps == null ? '—' : '${tps.round()} tok/s';
