/// `get_session_stats` 的上下文用量解析（pi 1.3.0 起重新返回 `contextUsage`）。
///
/// 关键语义：
/// - `contextUsage` **键不存在** = 旧引擎（≤1.1.0）⇒ 调用方可回落到 `tokens.total / contextWindow`；
/// - `contextUsage` **键存在** = 权威值，即使 `{tokens:null, percent:null}`（压缩后尚无新回复）
///   也必须返回 null，**不得**回落累计 `tokens.total`（否则百分比/压缩回执会虚高）。
library;

/// 解析后的上下文用量。`present` = 原始 stats 里是否有 `contextUsage` 键。
typedef ContextStats = ({
  bool present,
  int? tokens,
  double? percent,
  int? contextWindow,
});

int? _asInt(Object? v) => v is num ? v.toInt() : null;
double? _asDouble(Object? v) => v is num ? v.toDouble() : null;

ContextStats parseContextStats(Map<String, dynamic> stats) {
  final raw = stats['contextUsage'];
  if (raw is Map) {
    final cu = raw.cast<String, dynamic>();
    final cw = _asInt(cu['contextWindow']);
    final tokens = _asInt(cu['tokens']);
    var percent = _asDouble(cu['percent']);
    if (percent == null && tokens != null && cw != null && cw > 0) {
      percent = tokens / cw * 100;
    }
    return (present: true, tokens: tokens, percent: percent, contextWindow: cw);
  }
  final tok = stats['tokens'];
  final total = tok is Map ? _asInt(tok['total']) : null;
  return (present: false, tokens: total, percent: null, contextWindow: null);
}

/// 压缩回执用的上下文 token 数：`contextUsage` 存在时只信它（可为 null）。
int? contextTokensFromStats(Map<String, dynamic> stats) =>
    parseContextStats(stats).tokens;

/// 上下文百分比（0~100）。旧引擎（无 `contextUsage`）才使用 [legacyContextWindow] 折算。
double? contextPercentFromStats(
  Map<String, dynamic> stats, {
  int? legacyContextWindow,
}) {
  final cs = parseContextStats(stats);
  if (cs.present) return cs.percent;
  final tokens = cs.tokens;
  final cw = legacyContextWindow ?? 0;
  if (tokens == null || cw <= 0) return null;
  return tokens / cw * 100;
}
