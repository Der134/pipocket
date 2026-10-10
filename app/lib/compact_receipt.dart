/// compact（立即压缩上下文）回执文案（从 chat_page 的 compact 分支抽出）。
///
/// 背景（ISSUE-060）：pi 0.87.1 的 compact 响应**不返** `tokensBefore` /
/// `estimatedTokensAfter`（真机抓包确认），App 原来直接读这两个字段 →
/// 永远只弹兜底文案「压缩完成」，用户付了一次模型调用却看不到收益。
/// 现在改为压缩前后各取一次 `get_session_stats` 的 `contextUsage.tokens`
/// 自己算差值 —— 数据源与用量条完全一致，零新增 RPC、零额外 token。
///
/// 无 flutter 依赖，纯 dart 可测（背景：真机回执是瞬时 SnackBar，截图容易错过，
/// 文案分支必须用测试锁住）。
library;

/// compact 失败的文案（A3 残余：压缩期间可停止，中止后不再显示裸错误）。
///
/// 判据（纯函数）：pi 在中止压缩时回 `success:false` + `error` 含 `Compaction cancelled`
/// （`dist/core/agent-session.js:2199,2229` 抛错；RPC `abort` → `session.abort()` →
/// `abortCompaction()` 会让它提前返回）⇒ 单独给「已取消压缩」；其余按原回显。
String compactFailureText(String err) {
  if (err.contains('Nothing to compact')) {
    return '会话太小，无需压缩（未调用模型）';
  }
  final low = err.toLowerCase();
  if (low.contains('compaction cancelled') ||
      low.contains('cancelled') ||
      low.contains('canceled') ||
      low.contains('aborted') ||
      err.contains('已取消') ||
      err.contains('已中止')) {
    return '已取消压缩（上下文未改动）';
  }
  return '压缩失败: $err';
}

/// 拼「立即压缩上下文」的回执：
/// - 前后都拿到（正常路径）：`压缩完成：~3800 → ~900 tokens`；
/// - 只有压缩前（压缩后那一刻统计暂不可用）：说明压缩前规模并如实标注；
/// - 都拿不到（引擎停止/统计失败）：退回「压缩完成」。
String compactReceipt({int? before, int? after}) {
  if (before != null && after != null) {
    return '压缩完成：~$before → ~$after tokens';
  }
  if (before != null) {
    return '压缩完成（压缩前 ~$before tokens，压缩后统计暂不可用）';
  }
  return '压缩完成';
}
