// 实时用量/时延统计的纯逻辑测试（`usage_metrics.dart`）。
//
// 覆盖需求截图自带的两个算术恒等式（可独立验算）：
//   ① 总量 = 未缓存输入 + 缓存读取 + 输出：1,296,748 + 401,350,400 + 688,483 = 403,335,631
//   ② 缓存命中 = 缓存读取 / (未缓存输入 + 缓存读取)：401,350,400 / 402,647,148 = 99.7%
//
// 运行：dart run app/test/logic/usage_metrics_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/usage_metrics.dart';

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
  // ── 1. 需求截图的真实数字（口径对齐验证）────────────────────────────
  {
    final t = UsageTotals();
    addUsage(t, {'input': 1296748, 'cacheRead': 401350400, 'output': 688483});
    check(t.cacheableInput == 402647148, '分母 = 未缓存输入 + 缓存读取',
        '${t.cacheableInput}');
    check(t.total == 403335631, '总量 = 未缓存输入 + 缓存读取 + 输出',
        '${t.total}');
    final rate = t.cacheHitRate!;
    check((rate - 99.678).abs() < 0.01, '缓存命中率 ≈ 99.7%（截图值）', '$rate');
    check(t.cacheHitRate!.toStringAsFixed(1) == '99.7', '面板显示 99.7%');
  }

  // ── 2. 累加与缺字段容错 ─────────────────────────────────────────────
  {
    final t = UsageTotals();
    addUsage(t, {'input': 10, 'output': 5, 'cacheRead': 90, 'cacheWrite': 0,
      'cost': {'total': 0.0123}});
    addUsage(t, {'input': 1, 'output': 2}); // 缺 cache 字段
    addUsage(t, null);                      // null 不抛
    addUsage(t, {'cost': 0.5});             // cost 直接给数（非对象）
    check(t.input == 11 && t.output == 7 && t.cacheRead == 90, '累加正确',
        '${t.input}/${t.output}/${t.cacheRead}');
    check((t.cost - 0.5123).abs() < 1e-9, '费用同时支持 cost.total 与 cost 数值',
        '${t.cost}');
    final empty = UsageTotals();
    check(empty.cacheHitRate == null, '无输入口径 ⇒ 命中率 null（UI 显 —，不猜）');
  }

  // ── 3. 计时：TTFT 取平均、TPS = 输出 ÷ 模型用时、工具用时独立 ─────────
  {
    final a = LiveStatsAccumulator();
    a.addMessageUsage({'input': 100, 'output': 1000, 'cacheRead': 0});
    a.addModelDuration(const Duration(milliseconds: 4000)); // 4.0s
    a.addModelDuration(const Duration(milliseconds: 1000)); // 合计 5.0s
    a.addTtft(const Duration(milliseconds: 2000));
    a.addTtft(const Duration(milliseconds: 3000));
    a.addToolDuration(const Duration(milliseconds: 1500));
    a.addToolDuration(const Duration(milliseconds: 500));
    final s = a.snapshot(rounds: 12, steps: 938, toolCalls: 7);
    check(s.rounds == 12 && s.steps == 938 && s.toolCalls == 7, '轮/步/工具数来自调用方');
    check((s.modelSeconds! - 5.0).abs() < 1e-9, '模型用时 = 各次消息耗时之和', '${s.modelSeconds}');
    check((s.ttftMs! - 2500).abs() < 1e-9, 'TTFT = 样本平均（2.5s）', '${s.ttftMs}');
    check((s.tps! - 200).abs() < 1e-9, 'TPS = 输出 1000 ÷ 5.0s = 200', '${s.tps}');
    check((s.toolSeconds! - 2.0).abs() < 1e-9, '工具用时 = 2.0s', '${s.toolSeconds}');
    check(s.stripPrimary == '12 轮 · 938 步 · 200 tok/s', '底栏主串（截图格式）',
        s.stripPrimary);
    check(s.stripSecondary == '1.1k tok · 缓存命中 0.0%', '底栏副串（截图格式）',
        s.stripSecondary);
    check(s.stripSecondaryShort == '1.1k tok · 0.0%', '窄屏短副串（省标签不省数值）',
        s.stripSecondaryShort);
  }

  // ── 4. 缺实测样本 ⇒ 一律 null/`—`，绝不猜 ────────────────────────────
  {
    final a = LiveStatsAccumulator();
    a.addMessageUsage({'output': 5}); // 只有输出 ⇒ 命中率无口径，应为 null
    final s = a.snapshot(rounds: 1, steps: 1, toolCalls: 0);
    check(s.modelSeconds == null && s.ttftMs == null && s.toolSeconds == null,
        '无实测样本 ⇒ 三个时长均为 null');
    check(s.tps == null, '无模型用时 ⇒ TPS null');
    check(s.stripPrimary == '1 轮 · 1 步 · —', '底栏对缺失显示 —', s.stripPrimary);
    check(s.stripSecondary.endsWith('缓存命中 —'), '命中率缺失也显 —', s.stripSecondary);
    check(fmtDuration(null) == '—' && fmtTtft(null) == '—' && fmtTps(null) == '—',
        '三个格式化函数对 null 都返回 —');
  }

  // ── 5. 格式化（对齐需求截图）─────────────────────────────────────────
  {
    check(fmtTokensCompact(403335631) == '403M', '紧凑：403,335,631 → 403M',
        fmtTokensCompact(403335631));
    check(fmtTokensCompact(372000000) == '372M', '紧凑：372M', fmtTokensCompact(372000000));
    check(fmtTokensCompact(1296748) == '1.3M', '紧凑：1.3M', fmtTokensCompact(1296748));
    check(fmtTokensCompact(12500) == '12.5k', '紧凑：12.5k', fmtTokensCompact(12500));
    check(fmtTokensCompact(999) == '999', '紧凑：不足千原样', fmtTokensCompact(999));
    check(fmtTokensCompact(2500000000) == '2.50B', '紧凑：B 级两位小数',
        fmtTokensCompact(2500000000));
    check(fmtTokensFull(403335631) == '403,335,631', '完整：千分位（截图值）',
        fmtTokensFull(403335631));
    check(fmtTokensFull(1296748) == '1,296,748', '完整：截图值', fmtTokensFull(1296748));
    check(fmtTokensFull(401350400) == '401,350,400', '完整：截图值',
        fmtTokensFull(401350400));
    check(fmtTokensFull(999) == '999' && fmtTokensFull(1000) == '1,000', '完整：边界');
    check(fmtDuration(80 * 60 + 21) == '80 分 21 秒', '时长：80 分 21 秒（截图值）',
        fmtDuration(80 * 60 + 21));
    check(fmtDuration(179 * 60 + 24) == '179 分 24 秒', '时长：179 分 24 秒（截图值）');
    check(fmtDuration(21) == '21 秒', '时长：不足一分');
    check(fmtDuration(3725) == '62 分 5 秒', '时长：超一小时仍用分（对齐截图口径）');
    check(fmtTtft(2500) == '2.5 秒', 'TTFT：2.5 秒（截图值）', fmtTtft(2500));
    check(fmtTtft(420) == '420 毫秒', 'TTFT：不足一秒用毫秒', fmtTtft(420));
    check(fmtTps(292.4) == '292 tok/s', 'TPS 取整（截图值）', fmtTps(292.4));
  }

  // ── 6. reset ────────────────────────────────────────────────────────
  {
    final a = LiveStatsAccumulator();
    a.addMessageUsage({'input': 10, 'output': 10});
    a.addModelDuration(const Duration(seconds: 2));
    a.reset();
    final s = a.snapshot(rounds: 0, steps: 0, toolCalls: 0);
    check(s.totals.total == 0 && s.modelSeconds == null, 'reset 清空用量与计时');
    check(s.stripPrimary == '0 轮 · 0 步 · —', 'reset 后底栏为 0/—', s.stripPrimary);
  }

  if (failures > 0) {
    print('\nusage_metrics_test: $failures 项失败');
    exit(1);
  }
  print('\nusage_metrics_test: 全部通过');
}
