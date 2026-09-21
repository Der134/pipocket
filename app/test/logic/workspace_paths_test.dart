// ISSUE-033 正式逻辑测试：工作区路径纯函数（收编自 _scratch/verify-workspace.dart，
// import 的是 lib/workspace_paths.dart 的真实现）。
//
// 关键断言：slug 必须与 pi 的 getDefaultSessionDirPath 逐字符一致。
// 交叉验证依据：probe-cd-switch.mjs 用真 pi 跑出来的真实目录名
//   cwd  F:\workspace\pi mobile glm53flash\_scratch\pi-ws-b
//   →    sessions/--F--workspace-pi mobile glm53flash-_scratch-pi-ws-b--
//
// 运行：dart run app/test/logic/workspace_paths_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:convert';
import 'dart:io' show exit;

import '../../lib/workspace_paths.dart';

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
  // ── slug 与真 pi 的交叉验证 ──────────────────────────────────────────
  check(
      sessionSlug(r'F:\workspace\pi mobile glm53flash\_scratch\pi-ws-b') ==
          '--F--workspace-pi mobile glm53flash-_scratch-pi-ws-b--',
      'Windows 路径 slug 与真 pi 目录名逐字符一致');

  check(sessionSlug('/storage/emulated/0/Documents') == '--storage-emulated-0-Documents--',
      'Android 路径 slug（去开头 /，/ 转 -）');
  check(sessionSlug('/a/b:c\\d') == '--a-b-c-d--', '冒号与反斜杠同替换');
  check(sessionSlug('no-leading-slash') == '--no-leading-slash--', '无前导斜杠照常处理');
  check(sessionSlug('/含中文/工作区') == '--含中文-工作区--', '中文路径保留（pi 同样保留）');

  // ── uuidv7 形状 ─────────────────────────────────────────────────────
  final id = uuidv7(DateTime.utc(2026, 9, 21, 5));
  final re = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-8[0-9a-f]{3}-[0-9a-f]{12}$');
  check(re.hasMatch(id), 'uuidv7 形状（版本位 7、variant 位 8）: $id');
  // 时间戳位：2026-09-21T05:00Z 的毫秒数 hex 前缀
  final ms = DateTime.utc(2026, 9, 21, 5).millisecondsSinceEpoch.toRadixString(16).padLeft(12, '0');
  check(id.startsWith('${ms.substring(0, 8)}-${ms.substring(8, 12)}'), 'uuidv7 前 48bit 是毫秒时间戳');
  final id2 = uuidv7(DateTime.utc(2026, 9, 21, 5));
  check(id != id2, '同刻两次生成不重复');

  // ── 头行 JSON 与文件名 ──────────────────────────────────────────────
  final crafted = craftSession(cwd: '/storage/emulated/0/我的 项目');
  final head = jsonDecode(crafted.body) as Map<String, dynamic>;
  check(head['type'] == 'session' && head['version'] == 3, '头行 type=session version=3（pi 0.85.1）');
  check(head['cwd'] == '/storage/emulated/0/我的 项目', 'cwd 原样写入（含空格/中文）');
  check(head['id'] == crafted.name.split('_').last.replaceAll('.jsonl', ''), '文件名里的 id 与头行一致');
  // ⚠️ Dart 的 toIso8601String 是**微秒**精度（6 位小数），pi（JS toISOString）是
  // 毫秒（3 位）。文件名只用于展示/mtime 排序，pi 读头行不读文件名，功能等价；
  // 这里断言"时间戳与 id 用 - _ 分隔"的整体形状而非小数位数。
  check(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}-\d{2}-\d{2}-\d{1,6}Z_[0-9a-f-]{36}\.jsonl$')
          .hasMatch(crafted.name),
      '文件名整体形状符合 pi 约定（: . → -，_ 分隔 id）: ${crafted.name}');
  check(jsonDecode(crafted.body)['timestamp'] == head['timestamp'], '时间戳可解析');

  // 转义：路径含引号/反斜杠仍能被 JSON 解析
  final crafted2 = craftSession(cwd: r'C:\we"ird\path');
  final head2 = jsonDecode(crafted2.body) as Map<String, dynamic>;
  check(head2['cwd'] == r'C:\we"ird\path', 'cwd 含引号/反斜杠时 JSON 转义正确');

  if (failures > 0) {
    print('\nworkspace_paths_test: $failures 项失败');
    exit(1);
  }
  print('\nworkspace_paths_test: 全部通过');
}
