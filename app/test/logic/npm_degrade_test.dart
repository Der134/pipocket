// ISSUE-096 契约测试：npm 入口缺失时**不能留下指向不存在文件的陈旧 `npmCommand`**。
//
// 背景（B14 真机取证，2026-10-10）：删掉 `<support>/npm` 后引擎照常启动，但 `settings.json` 里
// 那条 `npmCommand` 仍指向已不存在的 `npm-cli.js`（修复前后 sha256 逐字节相同 ⇒ 没被清理）。
// 后果：pi 的 `npm:` 会 spawn 一个不存在的路径，而不是文档承诺的 `spawn npm ENOENT`。
//
// 运行：dart run app/test/logic/npm_degrade_test.dart（或 tools/run-logic-tests.ps1）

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

String readLib(String name) {
  final starts = <Directory>[File.fromUri(Platform.script).parent, Directory.current];
  for (final start in starts) {
    var dir = start;
    for (var i = 0; i < 6; i++) {
      for (final p in <String>[
        '${dir.path}/lib/$name',
        '${dir.path}/app/lib/$name',
        '${dir.path}/pipocket/app/lib/$name',
      ]) {
        final f = File(p);
        if (f.existsSync()) return f.readAsStringSync();
      }
      final up = dir.parent;
      if (up.path == dir.path) break;
      dir = up;
    }
  }
  failures++;
  print('  FAIL  找不到 lib/$name');
  return '';
}

String bodyAfter(String src, String signature) {
  final i = src.indexOf(signature);
  if (i < 0) return '';
  final opening = src.indexOf(' async {', i);
  if (opening < 0) return '';
  final start = opening + ' async '.length;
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

void main() {
  final svc = readLib('engine_service.dart');
  if (svc.isEmpty) {
    print('\nnpm_degrade_test: 源文件缺失');
    exit(1);
  }
  final settings = readLib('settings_manager.dart');
  final fn = bodyAfter(settings, 'Future<void> prepareLinuxCommands');
  check(fn.isNotEmpty, 'prepareLinuxCommands 可定位');
  check(fn.contains("File('\$home/settings.json')"), '配置归属显式启动 home');
  check(fn.contains('ConfigStore.update(file,') && fn.contains('ConfigStore.decode(file, text)'),
      '同文件原子更新且坏 JSON 拒绝写入');

  print('== 入口缺失分支：清理陈旧值（ISSUE-096）==');
  final iMissing = fn.indexOf('if (!File(npmCli).existsSync())');
  check(iMissing >= 0, '先判「入口不存在」');
  final tail = iMissing < 0 ? '' : fn.substring(iMissing);
  check(tail.contains("cur.remove('npmCommand')"), '入口缺失时**移除** npmCommand（不是留着）');
  check(fn.contains('npm[1] == npmCli') && fn.contains("endsWith('/libnode.so')") &&
      tail.contains('if (ours)'), '只清自己写过的那条（用户自定义命令不动）');
  check(fn.contains('ConfigStore.update(file,') && tail.contains('return jsonEncode(cur)'), '清理要落盘');
  check(tail.indexOf('return jsonEncode(cur)') > tail.indexOf("cur.remove('npmCommand')"), '清完才 return');

  print('== 入口存在的分支：口径不回归 ==');
  final iExists = fn.indexOf("cur['npmCommand'] =");
  check(iExists > iMissing, '入口存在时才会走到注入逻辑');
  check(fn.contains("cur['npmCommand'] = ['/usr/local/bin/node', npmCli];"), 'Linux node 与真实 npm 入口注入');
  check(fn.contains('else if (npm == null || (npm is List && npm.isEmpty) || ours)'),
      '用户自定义 npmCommand 仍被尊重（判据存在）');

  print('== 3B.3：npm 缺失时拒绝混合资产，提示整组重装 ==');
  final iStart = svc.indexOf("await _prepare(attempt, startupIo.extractNpm());");
  check(iStart > 0, '启动路径调用 extractNpm()');
  final iPrepare = svc.indexOf('SettingsManager.instance.prepareLinuxCommands(home: home, npmCli: npmCli.path)');
  check(iPrepare > iStart, 'extractNpm 在命令准备**之前**（先补目录再决定注入）');
  final setup = readLib('engine_setup.dart');
  check(setup.contains('_installer.isBundleInstalled(support, want, piVersion, _piRequired, _npmRequired)'),
      '启动前核验 pi/npm 组合标记与关键入口');
  check(setup.contains('pi/npm 资产组不完整，请在引擎页重新安装资产'),
      '混合状态明确要求整组重装');

  if (failures > 0) {
    print('\nnpm_degrade_test: $failures 项失败');
    exit(1);
  }
  print('\nnpm_degrade_test: 全部通过');
}
