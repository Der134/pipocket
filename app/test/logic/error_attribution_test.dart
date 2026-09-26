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

  if (failures > 0) {
    print('error_attribution: $failures 项失败');
    throw StateError('error_attribution failed');
  }
  print('error_attribution: 全部通过');
}
