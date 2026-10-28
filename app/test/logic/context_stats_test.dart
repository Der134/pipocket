// `contextStats` 纯逻辑测试（pi 1.3.0 的 contextUsage 语义）。
//
// 关键回归：_contextUsage 键存在但 tokens/percent 都为 null（压缩后尚无新回复）时，
// 不得回落到累计 tokens.total，否则上下文百分比与压缩回执会虚高。

import 'dart:io' show exit;

import '../../lib/context_stats.dart';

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
  // ── 1. contextUsage 存在：权威值 ───────────────────────────────────
  {
    final s = <String, dynamic>{
      'contextUsage': {'tokens': 1000, 'contextWindow': 10000, 'percent': 12.5},
      'tokens': {'total': 999999},
    };
    final cs = parseContextStats(s);
    check(cs.present, 'present = true');
    check(cs.tokens == 1000, 'tokens 取 contextUsage.tokens');
    check(cs.percent == 12.5, 'percent 取 contextUsage.percent');
    check(contextTokensFromStats(s) == 1000, 'token 数不取累计 tokens.total');
  }

  // ── 2. percent 缺失但 tokens/contextWindow 可用：自行折算 ───────────
  {
    final s = <String, dynamic>{
      'contextUsage': {'tokens': 1000, 'contextWindow': 10000, 'percent': null},
    };
    check(contextPercentFromStats(s) == 10.0, 'tokens/contextWindow 折算 10%');
  }

  // ── 3. 压缩后：键存在但值全 null ⇒ 必须返回 null，不得回落 ──────────
  {
    final s = <String, dynamic>{
      'contextUsage': {'tokens': null, 'contextWindow': 10000, 'percent': null},
      'tokens': {'total': 5000000},
    };
    final cs = parseContextStats(s);
    check(cs.present, 'present = true');
    check(cs.tokens == null, 'tokens = null');
    check(contextTokensFromStats(s) == null, '压缩回执 token = null（不取累计值）');
    check(contextPercentFromStats(s) == null, 'percent = null（不取累计值）');
  }

  // ── 4. 旧引擎：无 contextUsage ⇒ 才允许 tokens.total 回落 ───────────
  {
    final s = <String, dynamic>{
      'tokens': {'total': 5000},
    };
    final cs = parseContextStats(s);
    check(!cs.present, 'present = false');
    check(cs.tokens == 5000, '旧引擎 token = tokens.total');
    check(contextPercentFromStats(s, legacyContextWindow: 10000) == 50.0,
        '旧引擎按 5000/10000 折算 50%');
    check(contextPercentFromStats(s) == null, '旧引擎无 contextWindow ⇒ null');
  }

  // ── 5. 空 map / 非法类型 / 0 contextWindow ──────────────────────────
  {
    final empty = <String, dynamic>{'contextUsage': <String, dynamic>{}};
    check(parseContextStats(empty).present, '空 contextUsage 仍按存在处理');
    check(contextPercentFromStats(empty) == null, '空 contextUsage ⇒ percent null');

    final zero = <String, dynamic>{
      'contextUsage': {'tokens': 100, 'contextWindow': 0, 'percent': null},
    };
    check(contextPercentFromStats(zero) == null, 'contextWindow=0 ⇒ null');

    final malformed = <String, dynamic>{
      'contextUsage': {'tokens': 'bad', 'contextWindow': 'bad', 'percent': 'bad'},
    };
    check(contextTokensFromStats(malformed) == null, '非法类型 token ⇒ null');
    check(contextPercentFromStats(malformed) == null, '非法类型 percent ⇒ null');
  }

  if (failures > 0) {
    print('\ncontext_stats_test: $failures 个失败');
    exit(1);
  }
  print('\ncontext_stats_test: 全部通过');
}
