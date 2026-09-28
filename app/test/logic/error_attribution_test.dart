// v2 UI 重构 P3：错误归因纯逻辑测试（设计 §3.6.4 映射表）。
//
// 运行：dart run app/test/logic/error_attribution_test.dart

import '../../lib/error_attribution.dart';

int failures = 0;
void check(bool ok, String label) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label');
  }
}

void main() {
  final e401 = piErrorInfo('HTTP 401 Unauthorized: invalid api key');
  check(e401.title.contains('401'), '401 标题归因');
  check(e401.route == ErrorRoute.provider, '401 → 供应商设置');

  final e402 = piErrorInfo('402 insufficient balance');
  check(e402.title.contains('402'), '402 标题归因');
  check(e402.route == ErrorRoute.provider, '402 → 供应商设置');

  final e429 = piErrorInfo('429 rate limit exceeded', maxRetries: 1);
  check(e429.title.contains('429'), '429 标题归因');
  check(e429.route == ErrorRoute.network, '429 → 网络与重试设置');
  check(e429.detail!.contains('1 次'), '429 带重试次数解释');

  final eTimeout = piErrorInfo('request timeout after 300s');
  check(eTimeout.route == ErrorRoute.network, 'timeout → 网络设置');
  final eConn = piErrorInfo('连接失败：socket closed');
  check(eConn.route == ErrorRoute.network, '中文连接失败 → 网络设置');

  final eAbort = piErrorInfo('aborted');
  check(eAbort.title == '已中止', 'abort 单独归因');
  check(eAbort.route == ErrorRoute.none, 'abort 无动作');

  final eOther = piErrorInfo('something odd happened');
  check(eOther.title == 'something odd happened', '未知错误保留原文');
  check(eOther.route == ErrorRoute.none, '未知错误无路由');

  final eEmpty = piErrorInfo('   ');
  check(eEmpty.title == '出错了', '空错误兜底文案');

  // ── F2b：pi 真实缺凭证文案是**小写 k** 的 `No API key for <provider>/<model>` ──
  // 修前：三例都落到兜底（title=原文、route=none）→ 用户只看到「请求失败。」，
  // 且拿不到"去供应商设置"的动作。修后：全部 ErrorRoute.provider。
  final eNoKey = piErrorInfo('No API key for deepseek/deepseek-v4-flash');
  check(eNoKey.route == ErrorRoute.provider, 'No API key for … → 供应商设置');
  check(eNoKey.title.contains('API Key'), '缺凭证标题点名 API Key');

  final eNoKeyLower = piErrorInfo('no api key for x');
  check(eNoKeyLower.route == ErrorRoute.provider, '全小写 no api key → 供应商设置');

  final eMissingKey = piErrorInfo('missing API key (provider 未配置)');
  check(eMissingKey.route == ErrorRoute.provider, 'missing api key → 供应商设置');

  final eMissingKeyUpper = piErrorInfo('MISSING API KEY');
  check(eMissingKeyUpper.route == ErrorRoute.provider, '全大写 MISSING API KEY → 供应商设置');

  // ── F2c：模型/端点被供应商下架或停用（ISSUE-068 真机 410 Gone）──────
  // 修前：410/delisted/已下架 都不在已知模式里 → title=原文、route=none（兜底）。
  final eGone = piErrorInfo('410 Gone: model kimi-k2.6 is delisted');
  check(eGone.route == ErrorRoute.provider, '410 + delisted → 供应商/模型设置');
  check(eGone.title.contains('模型'), '410 标题点名模型不可用');

  final eGoneZh = piErrorInfo('该模型已下架，请更换模型');
  check(eGoneZh.route == ErrorRoute.provider, '中文「已下架」→ 供应商/模型设置');

  final eGoneZh2 = piErrorInfo('此端点已下线');
  check(eGoneZh2.route == ErrorRoute.provider, '中文「已下线」→ 供应商/模型设置');

  const issue68Raw =
      '410: {"type":"ModelDeprecated","message":"Model kimi-k2.6 has been deprecated. Use kimi-k2.7-code instead."}';
  final eIssue68 = piErrorInfo(issue68Raw);
  check(eIssue68.route == ErrorRoute.provider, 'ISSUE-068 真机 410 原文 → 供应商/模型设置');
  check(eIssue68.title.contains('模型不可用'), 'ISSUE-068 原文标题 = 模型不可用');

  // 不让本支抢走既有语义：503 Service Unavailable 不属于「模型下架」。
  final e503 = piErrorInfo('503 Service Unavailable');
  check(!e503.title.contains('模型不可用'), '503 不被 F2c 抢走（无 model 上下文）');

  // ── F2d：网络/连接类大小写无关（与 friendlyError 对齐；tb-dev task-6 真机原文）──
  final eConnEn = piErrorInfo('Connection error.');
  check(eConnEn.route == ErrorRoute.network, 'Connection error. → 网络设置');
  check(eConnEn.title.contains('网络'), 'Connection error. 标题归网络');

  final eNetUpper = piErrorInfo('Network Unreachable');
  check(eNetUpper.route == ErrorRoute.network, 'Network Unreachable → 网络设置');

  // F2d-2：模型不可用措辞预补，保证气泡与 hero 同归一处（措辞待 task-10 复核）。
  check(piErrorInfo('unknown model: deepseek/deepseek-v4-flash').route == ErrorRoute.provider,
      'unknown model → 供应商/模型设置');
  check(piErrorInfo('unsupported model: foo').route == ErrorRoute.provider,
      'unsupported model → 供应商/模型设置');
  check(piErrorInfo('Invalid Model').route == ErrorRoute.provider, 'Invalid Model → 供应商/模型设置');

  if (failures > 0) {
    print('error_attribution: $failures 项失败');
    throw StateError('error_attribution failed');
  }
  print('error_attribution: 全部通过');
}
