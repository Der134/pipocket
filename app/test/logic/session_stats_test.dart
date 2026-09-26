// v2 UI 重构 P4：会话 JSONL 统计扫描纯逻辑测试（费用/条数/容错）。
//
// 运行：dart run app/test/logic/session_stats_test.dart

import '../../lib/session_stats.dart';

int failures = 0;
void check(bool ok, String label) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label');
  }
}

const _assistant = '{"type":"message","message":{"role":"assistant","content":[],'
    '"usage":{"input":100,"output":50,"cacheRead":10,"cacheWrite":0,'
    '"cost":{"input":0.1,"output":0.2,"cacheRead":0.001,"cacheWrite":0,"total":0.301}}}}';
const _user = '{"type":"message","message":{"role":"user","content":"hi"}}';
const _warm = '{"type":"usage","kind":"cache_warm","provider":"p","model":"m",'
    '"usage":{"cost":{"total":0.02}}}';
const _compact = '{"type":"compaction","summary":"s","usage":{"cost":{"total":0.05}}}';
const _toolResult =
    '{"type":"message","message":{"role":"toolResult","content":[],"usage":{"cost":{"total":0.004}}}}';
const _header = '{"type":"session","id":"s1","timestamp":"t","cwd":"/a"}';

void main() {
  final s = scanSessionLines([_header, _user, _assistant, _warm, _compact, _toolResult, 'not-json', '']);
  check(s.userMessages == 1, '用户消息计数');
  check(s.assistantMessages == 1, '助手消息计数');
  check(s.toolResults == 1, 'toolResult 计数（对齐 pi）');
  check(s.totalMessages == 3, '总条数=message entry 数（与 get_session_stats 同口径）');

  // 非 user/assistant/toolResult 的 message 也计入总条数（pi 口径）
  final withSystem = scanSessionLines([
    '{"type":"message","message":{"role":"system","content":[]}}',
    _user,
  ]);
  check(withSystem.totalMessages == 2, 'system 消息也计入条数');
  check((s.cost - 0.375).abs() < 1e-9, '费用汇总（assistant+toolResult+usage+compaction）');
  check(s.hasCost, 'hasCost=true');

  final noCost = scanSessionLines([_user, '{"type":"message","message":{"role":"assistant","content":[]}}']);
  check(!noCost.hasCost, '无 usage 时 hasCost=false');
  check(formatCost(noCost) == '—', '无费用显示占位 —');

  check(formatCost(s) == r'$0.38', '费用格式化两位小数');
  final tiny = scanSessionLines([
    '{"type":"message","message":{"role":"assistant","usage":{"cost":{"total":0.001}}}}'
  ]);
  check(formatCost(tiny) == r'<$0.01', '不足一分显示 <\$0.01');
  final zero = scanSessionLines([
    '{"type":"message","message":{"role":"assistant","usage":{"cost":{"total":0}}}}'
  ]);
  check(formatCost(zero) == r'$0.00', '零费用显示 \$0.00');

  final brokenUsage = scanSessionLines([
    '{"type":"message","message":{"role":"assistant","usage":"oops"}}',
    '{"type":"message","message":{"role":"assistant","usage":{"cost":{"total":"NaN"}}}}',
  ]);
  check(brokenUsage.assistantMessages == 2, '脏 usage 不影响计数');
  check(!brokenUsage.hasCost, '脏 usage 不计费');

  final empty = scanSessionLines(const <String>[]);
  check(empty.totalMessages == 0 && !empty.hasCost, '空会话 → empty 统计');

  if (failures > 0) {
    print('session_stats: $failures 项失败');
    throw StateError('session_stats failed');
  }
  print('session_stats: 全部通过');
}
