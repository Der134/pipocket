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
