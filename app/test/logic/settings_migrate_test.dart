// ISSUE-074/A2 正式逻辑测试：旧出厂默认模型识别（一次性迁移的判据）。
//
// 背景：出厂 settings.json 曾写死 `deepseek/deepseek-v4-flash`（该 id 不存在）；
// 用户拍板 2026-10-06「不设默认模型，留空」⇒ 老设备上的旧出厂对要清掉，
// 但用户改过的值一律不动。此文件锁「命中/不命中」判据。
//
// 运行：dart run app/test/logic/settings_migrate_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:convert';
import 'dart:io' show exit;

import '../../lib/settings_merge.dart';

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
  // ── 命中：出厂原样（用户从未改过） ─────────────────────────────────
  final legacy = <String, dynamic>{
    'defaultProvider': 'deepseek',
    'defaultModel': 'deepseek-v4-flash',
    'defaultThinkingLevel': 'off',
  };
  check(isLegacyFactoryDefault(legacy), '旧出厂对（deepseek/deepseek-v4-flash）命中');

  // 旁键（shellPath/npmCommand 等由 App 注入）不影响命中
  final legacy2 = Map<String, dynamic>.from(legacy)
    ..['shellPath'] = '/data/app/xx/lib/arm64/libbash.so';
  check(isLegacyFactoryDefault(legacy2), '旁键不影响命中');

  // 落盘再读的真实路径：JSON 往返后仍命中
  check(
      isLegacyFactoryDefault(
          jsonDecode(jsonEncode(legacy)) as Map<String, dynamic>),
      'JSON 往返后仍命中');

  // ── 不命中：新出厂形状（只有 thinking off） ───────────────────────
  check(!isLegacyFactoryDefault({'defaultThinkingLevel': 'off'}),
      '新出厂形状（无默认模型）不命中');

  // ── 不命中：用户改过任一键 ────────────────────────────────────────
  check(!isLegacyFactoryDefault({...legacy, 'defaultModel': 'deepseek-v4.1-flash'}),
      '模型被改过 → 不命中');
  check(
      !isLegacyFactoryDefault({
        ...legacy,
        'defaultProvider': 'opencode-go',
        'defaultModel': 'deepseek-v4.1-flash',
      }),
      '供应商被改过（设备真实值）→ 不命中');

  // ── 不命中：残缺/类型不对/空表 ────────────────────────────────────
  check(!isLegacyFactoryDefault({'defaultModel': 'deepseek-v4-flash'}),
      '只有模型键 → 不命中');
  check(!isLegacyFactoryDefault({'defaultProvider': 'deepseek'}),
      '只有供应商键 → 不命中');
  check(!isLegacyFactoryDefault({}), '空表 → 不命中');
  check(
      !isLegacyFactoryDefault(
          {'defaultProvider': null, 'defaultModel': null}),
      'null 值 → 不命中');

  if (failures > 0) {
    print('\nsettings_migrate_test: $failures 项失败');
    exit(1);
  }
  print('\nsettings_migrate_test: 全部通过');
}
