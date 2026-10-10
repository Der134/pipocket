// 错误文案纯逻辑测试：friendlyError（chat_reducer.dart，ISSUE-033 可测边界内）。
//
// 背景（F2b）：pi 的缺凭证文案是 `No API key for <provider>/<model>`（**小写 k**），
// 而 friendlyError 用大小写敏感的 'API Key' 匹配 → 落到兜底「请求失败。」，
// 用户既看不到原因也拿不到动作。本文件锁死"缺凭证家族大小写无关"。
//
// 运行：dart run app/test/logic/friendly_error_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/chat_reducer.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

void main() {
  // ── F2b：缺凭证家族（大小写无关）必须走 Key 分支 ────────────────────
  final noKey = friendlyError('No API key for deepseek/deepseek-v4-flash');
  check(noKey.startsWith('API Key'), 'No API key for … 走 Key 分支（不落兜底）', noKey);
  check(noKey.contains('原始错误：No API key for deepseek/deepseek-v4-flash'),
      '原始错误不吞掉', noKey);

  check(friendlyError('no api key for x').startsWith('API Key'), '全小写 no api key');
  check(friendlyError('missing api key').startsWith('API Key'), 'missing api key');
  check(friendlyError('MISSING API KEY').startsWith('API Key'), '全大写 MISSING API KEY');
  check(friendlyError('invalid api key').startsWith('API Key'), 'invalid api key（既有语义）');
  check(friendlyError('HTTP 401 Unauthorized').startsWith('API Key'), '401（既有语义）');

  // ── 其余分支不被顺手改动（回归闸）──────────────────────────────────
  check(friendlyError('402 insufficient balance').startsWith('账户余额不足'), '402 余额分支');
  check(friendlyError('429 rate limit').startsWith('请求过于频繁'), '429 限流分支');
  check(friendlyError('503 overloaded').startsWith('供应商服务端异常'), '5xx 分支');
  check(friendlyError('ECONNREFUSED').startsWith('网络不可达或超时'), '网络分支');
  check(friendlyError('something odd').startsWith('请求失败。'), '未知错误仍落兜底');
  check(friendlyError('').contains('未给出具体原因'), '空错误文案不变');

  // ── F2a：自检失败回执必须保留原始错误，且仍是单行 ────────────────────
  // 修前引擎页用的是 friendlyError(...).split('\n').first —— 见下面 `old` 对照：
  // 它把 `原始错误：<raw>` 整段丢掉，设备上（诊断包/logcat 都拿不到）根因不可见。
  const noKeyRaw = 'No API key for deepseek/deepseek-v4-flash';
  final oldReceipt = friendlyError(noKeyRaw).split('\n').first; // 修前的表达式
  check(!oldReceipt.contains('原始错误'), '修前表达式确实丢 raw（对照基线）');

  final receipt = selfTestFailureReceipt(noKeyRaw);
  check(receipt.startsWith('API Key'), '回执首段仍是动作行', receipt);
  check(receipt.contains('原始错误：$noKeyRaw'), '回执保留原始错误（F2a 取证闸）', receipt);
  check(!receipt.contains('\n'), '回执是单行（hero 副标题用中点拼接，不被撑断）', receipt);
  check(receipt.length > oldReceipt.length, '回执比修前表达式多出 raw', receipt);

  final multiline = selfTestFailureReceipt('boom\nline2\tend');
  check(!multiline.contains('\n') && multiline.contains('boom line2 end'),
      'raw 里的换行/制表折算成空格', multiline);

  final longRaw = 'x' * 400;
  final capped = selfTestFailureReceipt(longRaw);
  check(capped.contains('…') && capped.length < 320, '超长 raw 截断带上限', '${capped.length}');

  final empty = selfTestFailureReceipt('');
  check(empty == friendlyError('') && !empty.contains('原始错误'),
      'raw 为空时只留动作行（不凭空造原文）', empty);

  // ── F2c：模型/端点被供应商下架或停用（ISSUE-068 真机 410 Gone）──────
  // 修前：410/Gone/delisted/已下架 全不在已知模式里 → 兜底「请求失败。」
  // （ISSUE-068 错误卡原文就是 `请求失败。\n\n原始错误：410: {...}`）。
  const modelGone = '该模型已被供应商下架或不可用';
  final gone = friendlyError('410 Gone: model kimi-k2.6 is delisted');
  check(gone.startsWith(modelGone), '410 Gone/delisted → 模型下架动作', gone);
  check(gone.contains('原始错误：410 Gone: model kimi-k2.6 is delisted'),
      'F2c 也保留原始错误', gone);
  check(gone.contains('设置 · 模型'), 'F2c 动作指向「设置 · 模型」', gone);

  check(friendlyError('该模型已下线').startsWith(modelGone), '中文「已下线」');
  check(friendlyError('该模型已下架').startsWith(modelGone), '中文「已下架」');
  check(friendlyError('no such model: foo/bar').startsWith(modelGone), 'no such model');
  check(friendlyError('model not found').startsWith(modelGone), 'model not found');
  check(friendlyError('model x is unavailable').startsWith(modelGone), 'model unavailable');

  const issue68Raw =
      '410: {"type":"ModelDeprecated","message":"Model kimi-k2.6 has been deprecated. Use kimi-k2.7-code instead."}';
  check(friendlyError(issue68Raw).startsWith(modelGone), 'ISSUE-068 真机 410 原文');

  // Lead 点名要覆盖的关键词逐个过一遍（大小写无关）。
  for (final kw in const [
    '410',
    'gone',
    'GONE',
    'delisted',
    'Decommissioned',
    'model not found',
    'no such model',
    'not available',
    'unavailable',
    '已下架',
    '已下线',
  ]) {
    check(friendlyError('供应商返回：model $kw').startsWith(modelGone), 'F2c 关键词：$kw');
  }

  // 不让本支抢走既有语义：503 Service Unavailable 必须仍走 5xx 分支。
  check(friendlyError('503 Service Unavailable').startsWith('供应商服务端异常'),
      '503 Service Unavailable 仍走 5xx');
  check(friendlyError('502 Bad Gateway').startsWith('供应商服务端异常'), '502 仍走 5xx');

  // ── F2d：网络/连接类与 piErrorInfo 对齐（tb-dev task-6 真机原文）────────
  // 修前：friendlyError 的网络分支只认 timeout/ETIMEDOUT/ECONNREFUSED/ENOTFOUND
  // → `Connection error.` 落到兜底「请求失败。」，而聊天页气泡走
  // error_attribution 的 `connection` 分支给的是网络文案 —— 同一错误两处不一致。
  const netAction = '网络不可达或超时';
  final conn = friendlyError('Connection error.');
  check(conn.startsWith(netAction), 'Connection error. → 网络动作（不落兜底）', conn);
  check(conn.contains('原始错误：Connection error.'), 'F2d 保留原始错误', conn);
  check(friendlyError('socket closed').startsWith(netAction), 'socket closed → 网络动作');
  check(friendlyError('network unreachable').startsWith(netAction), 'network unreachable → 网络动作');
  check(friendlyError('连接失败：socket closed').startsWith(netAction),
      '连接失败：socket closed → 网络动作');
  check(friendlyError('Network Unreachable').startsWith(netAction), '大小写无关 Network');
  check(friendlyError('request timed out').startsWith(netAction), 'timed out → 网络动作');

  for (final kw in const [
    'connection',
    'socket',
    'network',
    'timed out',
    'timeout',
    'ETIMEDOUT',
    'ECONNREFUSED',
    'ENOTFOUND',
    '超时',
    '连接失败',
    '网络',
  ]) {
    check(friendlyError('请求失败：$kw').startsWith(netAction), 'F2d 网络关键词：$kw');
  }

  // F2d-2：模型不可用措辞预补（task-10 真机复核后可再调这一处）。
  check(friendlyError('unknown model: deepseek/deepseek-v4-flash').startsWith(modelGone),
      'unknown model → 模型不可用动作');
  check(friendlyError('unsupported model: foo').startsWith(modelGone),
      'unsupported model → 模型不可用动作');
  check(friendlyError('Invalid Model').startsWith(modelGone), 'invalid model（大小写无关）');
  check(friendlyError('model not found').startsWith(modelGone), 'model not found（F2c 回归）');

  // 分支顺序回归：网络分支不得抢走缺凭证/余额/限流/5xx。
  check(friendlyError('402 insufficient balance').startsWith('账户余额不足'), '402 仍归余额');
  check(friendlyError('429 rate limit').startsWith('请求过于频繁'), '429 仍归限流');
  check(friendlyError('No API key for x/y').startsWith('API Key'), '缺凭证优先于网络');
  check(friendlyError('503 Service Unavailable').startsWith('供应商服务端异常'),
      '503 仍归服务端异常（顺序回归）');

  // ── B4（2026-10-10 真机样本）：中止/取消类不落兜底 ───────────────────
  // 修前：用户点「停止」后 pi 回 `Request was aborted` ⇒ 正文兜底「请求失败。」，
  // 错误卡标题虽是「已中止」，但正文没有可执行说明（真机截图 shots/pb5_02_after.png）。
  const abortAction = '已按你的要求中止';
  check(friendlyError('Request was aborted').startsWith(abortAction),
      'Request was aborted → 中止动作（不落兜底）', friendlyError('Request was aborted'));
  check(friendlyError('Request was aborted').contains('原始错误：Request was aborted'),
      '中止类保留原始错误');
  for (final kw in const ['aborted', 'Aborted', 'cancelled', 'canceled', 'terminated', '已中止', '已取消']) {
    check(friendlyError('x: $kw').startsWith(abortAction), 'B4 中止关键词：$kw');
  }
  // 顺序回归：中止分支不得抢走网络/余额/限流/缺凭证/模型不可用。
  check(friendlyError('Connection error.').startsWith(netAction), '中止分支不抢网络（顺序回归）');
  check(friendlyError('402 insufficient balance').startsWith('账户余额不足'), '中止分支不抢余额');
  check(friendlyError('429 rate limit').startsWith('请求过于频繁'), '中止分支不抢限流');
  check(friendlyError('No API key for x/y').startsWith('API Key'), '中止分支不抢缺凭证');
  check(friendlyError('unknown model: x/y').startsWith(modelGone), '中止分支不抢模型不可用');
  check(friendlyError('something odd').startsWith('请求失败。'), '未知错误仍落兜底（B4 回归）');

  if (failures > 0) {
    print('\nfriendly_error: $failures 项失败');
    exit(1);
  }
  print('\nfriendly_error: 全部通过');
}
