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
  // F2b：pi 的**缺凭证**文案是 `No API key for <provider>/<model>`（小写 k）；
  // 上面 401 分支只认 'API Key 无效'/'invalid api key'（大小写敏感）→ 这类文本会
  // 一路落到兜底（title=原文、route=none），用户只看到「请求失败。」且没有任何动作。
  // 单独成案：标题不谎报 401（真机这条文案并没有 HTTP 状态码）。
  if (lower.contains('no api key') || lower.contains('missing api key')) {
    return PiErrorInfo(
      title: '未配置 API Key',
      detail: '请到「设置 · 供应商凭证」为对应供应商录入 Key。',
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
  // F2c：模型/端点被供应商下架或停用（ISSUE-068 真机 `410: {"type":"ModelDeprecated"…}`）。
  // 410/Gone/下架/下线/模型名措辞直接命中；`unavailable`/`not available` 太泛
  // （`503 Service Unavailable` 也是），而本文件**没有 5xx 分支**，故这两个词要求
  // 同句出现 "model"，免得把服务端故障误指到「设置 · 模型」。
  if (lower.contains('410') ||
      lower.contains('gone') ||
      lower.contains('delisted') ||
      lower.contains('decommission') ||
      lower.contains('model not found') ||
      lower.contains('no such model') ||
      // F2d-2：与 friendlyError 同步的预防性措辞（task-10 真机复核后可调），
      // 免得同一个 "unknown model" 在 hero 归模型、在气泡却落兜底。
      lower.contains('unknown model') ||
      lower.contains('unsupported model') ||
      lower.contains('invalid model') ||
      (lower.contains('model') &&
          (lower.contains('unavailable') || lower.contains('not available'))) ||
      s.contains('已下架') ||
      s.contains('已下线')) {
    return PiErrorInfo(
      title: '模型不可用 · 可能已被供应商下架',
      detail: '该模型已不可用：请到「设置 · 模型」改选一个可用模型；'
          '若它是默认模型，请同时改「设置 · 默认供应商/模型」并重启引擎。',
      route: ErrorRoute.provider,
      actionLabel: '前往模型设置 →',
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
