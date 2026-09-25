// ISSUE-062 正式逻辑测试：settings.json 嵌套键合并纯函数。
//
// 背景：真机 v1.0.6 上设置页数值行（keepRecentTokens/reserveTokens）4 次保存
// 不落盘；此处先锁"合并 + 删除 + 脏数据不抛错"的行为，再回填真机验证。
//
// 运行：dart run app/test/logic/settings_nested_test.dart（或 tools/run-logic-tests.ps1）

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
  // 设备上真实的 settings.json 形状（脱敏版）
  Map<String, dynamic> deviceLike() => {
        'defaultThinkingLevel': 'off',
        'shellPath': '/data/app/xx/lib/arm64/libbash.so',
        'defaultProvider': 'opencode-go',
        'defaultModel': 'deepseek-v4.1-flash',
      };

  // ── 新增嵌套键 ─────────────────────────────────────────────────────
  final a = applyNested(deviceLike(), 'compaction', 'keepRecentTokens', 8000);
  check(a['compaction'] is Map, 'compaction 建成了对象');
  check((a['compaction'] as Map)['keepRecentTokens'] == 8000, 'keepRecentTokens=8000 写入');
  check(a['defaultModel'] == 'deepseek-v4.1-flash', '顶层兄弟键保留');
  check(a['shellPath'] == '/data/app/xx/lib/arm64/libbash.so', '无关键不动');
  check(jsonDecode(jsonEncode(a))['compaction']['keepRecentTokens'] == 8000,
      'JSON 往返后数值不变（模拟落盘再读）');

  // ── 同父对象第二个键 ───────────────────────────────────────────────
  final b = applyNested(a, 'compaction', 'reserveTokens', 16000);
  final comp = b['compaction'] as Map;
  check(comp['keepRecentTokens'] == 8000 && comp['reserveTokens'] == 16000,
      '同父对象累加两个键');
  check(comp.length == 2, '不丢旧键');

  // ── 覆盖已有值 ─────────────────────────────────────────────────────
  final c = applyNested(b, 'compaction', 'keepRecentTokens', 12000);
  check((c['compaction'] as Map)['keepRecentTokens'] == 12000, '覆盖已有值');

  // ── value=null 删除子键 ────────────────────────────────────────────
  final d = applyNested(c, 'compaction', 'keepRecentTokens', null);
  final dComp = d['compaction'] as Map;
  check(!dComp.containsKey('keepRecentTokens'), 'null 删除该子键');
  check(dComp['reserveTokens'] == 16000, '父对象其它子键保留');
  check(d['shellPath'] != null, '顶层键不受影响');

  // ── 删空后父键一起删 ───────────────────────────────────────────────
  final e = applyNested(d, 'compaction', 'reserveTokens', null);
  check(!e.containsKey('compaction'), '子对象删空 → 父键一并删除');
  check(e.length == 4, '删空的只是 compaction，其它键齐全：${e.keys.toList()}');

  // ── 删除不存在的子键是 no-op ───────────────────────────────────────
  final f = applyNested(deviceLike(), 'compaction', 'keepRecentTokens', null);
  check(!f.containsKey('compaction'), '父键不存在 + null → 仍是 no-op（不凭空建对象）');

  // ── 脏数据：父键不是对象时不应抛错 ─────────────────────────────────
  var threw = false;
  Map<String, dynamic>? g;
  try {
    g = applyNested({'compaction': 'broken'}, 'compaction', 'keepRecentTokens', 8000);
  } catch (_) {
    threw = true;
  }
  check(!threw, '父键是字符串（手改坏）时不抛错');
  check(g != null && (g['compaction'] as Map)['keepRecentTokens'] == 8000,
      '脏父键被替换为对象并写入新值');

  // ── 布尔/字符串值（images.autoResize 等复用同函数） ────────────────
  final h = applyNested(deviceLike(), 'images', 'autoResize', false);
  check((h['images'] as Map)['autoResize'] == false, '布尔值写入（images.autoResize）');

  if (failures > 0) {
    print('\nsettings_nested_test: $failures 项失败');
    exit(1);
  }
  print('\nsettings_nested_test: 全部通过');
}
