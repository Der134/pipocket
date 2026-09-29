// ISSUE-073 第二部分（D-C）回归测试：**运行态**资产过期提示条必须可达。
//
// 背景：`svc.assetsNeedsUpdate` 此前只在 App 初始化算一次，回前台对账
// （resumed → get_state + touch status）不重算 ⇒ 引擎跑着的时候资产变旧永远不被
// 发现（真机 dump 引擎页检索「资产已过期」hits=0）。
//
// 为什么这里写成「源码契约断言」而不是行为测试（如实说明局限）：
// `engine_service.dart` / `engine_setup.dart` / `ui/engine_page.dart` 的传递依赖是
// package:flutter（ValueNotifier / rootBundle / Widget）→ 需要 dart:ui，而本机逻辑
// 测试是**纯 dart VM**（tools/run-logic-tests.ps1；flutter test 起不来），import 它们
// 直接编译失败。所以退一步对源码做结构化断言（先例：rpc_result_guard_test.dart）。
// **它不覆盖运行时行为**：真机仍需"引擎运行中改 marker → 回前台出条"复验。
//
// 运行：dart run app/test/logic/asset_staleness_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show Directory, File, Platform, exit;

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 取 [signature] 之后第一个 `{...}` 块（按花括号配平）——即函数体。
/// 先按圆括号配平跳过参数列表，避免把 `{Duration ...}` 这类可选命名参数当成函数体。
/// 已知局限同 rpc_result_guard_test.dart：不识别字符串字面量里的裸花括号；
/// 本文件断言的目标代码里花括号都是配平的（含 `${...}` 插值）。
String bodyAfter(String src, String signature) {
  final i = src.indexOf(signature);
  if (i < 0) return '';
  final p = src.indexOf('(', i);
  var start = -1;
  if (p >= 0) {
    var d = 0;
    var j = p;
    for (; j < src.length; j++) {
      if (src[j] == '(') {
        d++;
      } else if (src[j] == ')') {
        d--;
        if (d == 0) break;
      }
    }
    start = src.indexOf('{', j);
  } else {
    start = src.indexOf('{', i);
  }
  if (start < 0) return '';
  var depth = 0;
  for (var j = start; j < src.length; j++) {
    final c = src[j];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return src.substring(start, j + 1);
    }
  }
  return '';
}

String readLib(String name) {
  final here = File.fromUri(Platform.script).parent; // app/test/logic
  final cwd = Directory.current.path;
  final candidates = <String>[
    '${here.parent.parent.path}/lib/$name', // app/lib
    '$cwd/app/lib/$name',
    '$cwd/lib/$name',
    '$cwd/pipocket/app/lib/$name',
  ];
  for (final p in candidates) {
    final f = File(p);
    if (f.existsSync()) return f.readAsStringSync();
  }
  failures++;
  print('  FAIL  找不到 lib/$name，尝试过：');
  for (final p in candidates) {
    print('          $p');
  }
  return '';
}

void main() {
  final es = readLib('engine_service.dart');
  final setup = readLib('engine_setup.dart');
  final page = readLib('ui/engine_page.dart');
  if (es.isEmpty || setup.isEmpty || page.isEmpty) {
    print('\nasset_staleness_test: 源文件缺失，无法断言');
    exit(1);
  }

  // ── ① 回前台对账必须重算资产状态（D-C 根因 1）──────────────────────────
  // 变异点：删掉 reconcile() 里的 `await refreshAssetsStaleness();`
  // （= 回到"只 get_state + touch status"的旧行为）应让本项 FAIL。
  final rec = bodyAfter(es, 'Future<void> reconcile(');
  check(rec.isNotEmpty, 'reconcile() 可定位');
  check(rec.contains('refreshAssetsStaleness()'), 'reconcile() 重算资产版本状态（D-C 根因 1）');
  check(rec.contains('get_state') || rec.contains('rpc('), 'reconcile() 仍做引擎响应性对账');
  check(RegExp(r'(?<![A-Za-z])status\.value\s*=').hasMatch(rec),
      'reconcile() 仍 touch status 通知 UI');

  // ── ② 重算只刷提示条状态，不动引擎（"运行中 + 资产过期"可共存）────────
  final st = bodyAfter(es, 'Future<void> refreshAssetsStaleness(');
  check(st.isNotEmpty, 'refreshAssetsStaleness() 可定位');
  check(st.contains('EngineSetup.assetsStatus()'), '重算走 assetsStatus()（真实读盘）');
  check(st.contains('assetsNeedsUpdate.value = s.needsUpdate'),
      '重算刷新 assetsNeedsUpdate（提示条据此出现）');
  check(st.contains('assetsMarkerVersion.value = s.markerVersion'),
      '重算刷新 marker 实际版本（提示条措辞的数据源）');
  check(st.contains('catch'), '重算失败静默（不把异常抛给对账路径）');
  check(!RegExp(r'(?<![A-Za-z])status\.value\s*=').hasMatch(st),
      '重算不改引擎状态（不得因资产过期把 running 置成别的）');
  check(!st.contains('_proc'), '重算不碰进程（不停引擎、不阻断已运行的引擎）');
  check(!st.contains('assetsReady.value ='),
      '重算不改写 assetsReady（否则引擎页会把「停止引擎」整行换成「重装资产」）');

  // ── ③ 冷启动/安装路径仍完整刷新（回归保护，不许被改成只算 needsUpdate）──
  final ra = bodyAfter(es, 'Future<bool> refreshAssetsReady(');
  check(ra.contains('assetsReady.value = s.installed'), 'refreshAssetsReady 仍写 assetsReady');
  check(ra.contains('assetsNeedsUpdate.value = s.needsUpdate'), 'refreshAssetsReady 仍写 needsUpdate');
  check(ra.contains('assetsMarkerVersion.value = s.markerVersion'),
      'refreshAssetsReady 也记 marker 实际版本');

  // ── ④ 版本比对口径（过期 = marker 存在但与内嵌 manifest 不一致）───────
  check(setup.contains('final needsUpdate = markerExists && !versionMatch;'),
      'needsUpdate 口径 = marker 存在且版本不一致');
  check(setup.contains('installed: markerExists && cliExists && versionMatch'),
      'installed 口径仍要求版本一致（marker 过期 ⇒ 不算已安装）');

  // ── ⑤ 提示条：仍由 assetsNeedsUpdate 门控，措辞用 marker 实际值 ────────
  check(page.contains('if (svc.assetsNeedsUpdate.value) ...['),
      '提示条仍由 assetsNeedsUpdate 门控');
  final bi = page.indexOf('引擎资产已过期');
  check(bi >= 0, '提示条文案仍在');
  if (bi >= 0) {
    final tail = page.substring(bi, bi + 260 > page.length ? page.length : bi + 260);
    check(tail.contains('assetsMarkerVersion'),
        '提示条显示设备**已装**（marker）实际版本，不再把内嵌期望值说成设备值');
    check(tail.contains('vm.assetVersion'), '提示条同时给出内嵌期望版本');
  }

  if (failures > 0) {
    print('\nasset_staleness_test: $failures 项失败');
    exit(1);
  }
  print('\nasset_staleness_test: 全部通过');
}
