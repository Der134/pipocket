/// 错误归因纯逻辑（phase-19 行为：永不静默）。
/// 401/402/429/网络 → 标题 + 解释 + 动作路由（UI 侧渲染 ErrorBubble）。
library;

/// 错误动作路由目标。
enum ErrorRoute {
  /// 供应商设置（Key/余额）
  provider,

  /// 网络与重试设置
  network,

  /// 无动作
  none,
}

class PiErrorInfo {
  const PiErrorInfo({
    required this.title,
    this.detail,
    this.route = ErrorRoute.none,
    this.actionLabel,
    this.raw,
  });

  final String title;
  final String? detail;
  final ErrorRoute route;
  final String? actionLabel;
  final String? raw;
}

/// 从错误文本归因。输入为 reducer/引擎给出的原始或已翻译文案。
PiErrorInfo piErrorInfo(String raw, {int? maxRetries}) {
  final s = raw.trim();
  final lower = s.toLowerCase();
  final retryHint = maxRetries == null ? null : '已按 retry.maxRetries 自动重试 $maxRetries 次后仍失败。';

  if (s.contains('401') || lower.contains('unauthorized') || s.contains('API Key 无效') || s.contains('invalid api key')) {
    return PiErrorInfo(
      title: '401 · API Key 无效或已过期',
      detail: '请到「设置 · 供应商凭证」重新录入或更换 Key。',
      route: ErrorRoute.provider,
      actionLabel: '前往供应商设置 →',
      raw: s,
    );
  }
  if (s.contains('402') || lower.contains('insufficient') || lower.contains('balance') || s.contains('余额')) {
    return PiErrorInfo(
      title: '402 · 余额不足',
      detail: '对应供应商账户余额不足，请充值或更换供应商。',
      route: ErrorRoute.provider,
      actionLabel: '前往供应商设置 →',
      raw: s,
    );
  }
  if (s.contains('429') || lower.contains('rate limit') || s.contains('限流')) {
    return PiErrorInfo(
      title: '429 · 供应商限流',
      detail: retryHint ?? '请求被供应商限流，稍后重试或调整重试策略。',
      route: ErrorRoute.network,
      actionLabel: '查看网络与重试设置 →',
      raw: s,
    );
  }
  if (lower.contains('timeout') ||
      lower.contains('timed out') ||
      lower.contains('connection') ||
      lower.contains('socket') ||
      lower.contains('network') ||
      s.contains('超时') ||
      s.contains('连接失败') ||
      s.contains('网络')) {
    return PiErrorInfo(
      title: '网络连接失败或超时',
      detail: '检查网络、代理（httpProxy）与空闲超时（httpIdleTimeoutMs）。',
      route: ErrorRoute.network,
      actionLabel: '查看网络设置 →',
      raw: s,
    );
  }
  if (s.contains('aborted') || s.contains('已中止')) {
    return PiErrorInfo(title: '已中止', detail: s.isEmpty ? null : s, raw: s);
  }
  return PiErrorInfo(title: s.isEmpty ? '出错了' : s, raw: s);
}
