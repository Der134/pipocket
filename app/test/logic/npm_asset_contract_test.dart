// O8 资产契约测试（ISSUE-064 C1 的出路）：`app/assets/engine/npm.tgz` 必须能被
// `EngineSetup.extractNpm()` 的「`rel.skip(1)` 剥顶层目录」口径解出
// `<support>/npm/bin/npm-cli.js`。
//
// 为什么能这么测：tgz 结构是**冻结的接口契约**（解压目标 = <supportPath>/npm/，
// 入口 = npm/bin/npm-cli.js），而契约的载体就是这个真实资产文件 —— 这里直接读
// 磁盘上的 npm.tgz 解包断言，不需要 package:flutter（extractNpm 本身依赖
// rootBundle/path_provider，纯 dart VM 起不来；那部分由 CFE 全前端编译 + 真机复验）。
//
// 局限（如实）：本测试**不覆盖**「落盘写文件」那一段（解压后的目录树、权限、
// exec 位）—— 那需要真机/模拟器跑 extractNpm。真机上 O8 是否真的能 `npm:`
// 装包，仍需设备复验。
//
// 运行：dart run app/test/logic/npm_asset_contract_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show Directory, File, Platform, exit;

import 'package:archive/archive.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 找 npm.tgz（从脚本位置推导，避免依赖调用方 CWD）。
File? findNpmTgz() {
  final here = File.fromUri(Platform.script).parent; // app/test/logic
  final cwd = Directory.current.path;
  for (final p in <String>[
    '${here.parent.parent.path}/assets/engine/npm.tgz', // app/assets/engine
    '$cwd/app/assets/engine/npm.tgz',
    '$cwd/assets/engine/npm.tgz',
    '$cwd/pipocket/app/assets/engine/npm.tgz',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  return null;
}

void main() {
  final tgz = findNpmTgz();
  if (tgz == null) {
    // 资产缺席 = O8 契约无法验证（不伪造、不跳过：如实红）。
    print('  FAIL  找不到 assets/engine/npm.tgz（O8 资产未入库 ⇒ 解压路径无法验证）');
    print('\nnpm_asset_contract_test: 1 项失败');
    exit(1);
  }
  print('  资产：${tgz.path}（${tgz.lengthSync()} B）');

  final archive = TarDecoder()
      .decodeBytes(GZipDecoder().decodeBytes(tgz.readAsBytesSync()));
  final files = archive.files.where((e) => e.isFile).toList();
  check(files.isNotEmpty, 'npm.tgz 可解包且含文件条目');

  // 顶层目录契约：与 pi.tgz 同款，只有一个顶层目录（解压时 rel.skip(1) 剥掉）。
  final tops = files.map((e) => e.name.split('/').first).toSet();
  check(tops.length == 1, '顶层只有一个目录（rel.skip(1) 契约）', '实际顶层：$tops');
  print('  顶层目录：${tops.join(', ')}｜文件条目 ${files.length} 个');

  // 映射后的相对路径集合 —— 与 EngineSetup.extractNpm 的写法逐字一致。
  final mapped = <String>{};
  var emptyAfterSkip = 0;
  for (final e in files) {
    final rel = e.name.split('/');
    if (rel.isEmpty) continue;
    final p = rel.skip(1).join('/');
    if (p.isEmpty) emptyAfterSkip++;
    mapped.add(p);
  }
  check(emptyAfterSkip == 0, 'skip(1) 后没有空路径（否则会往目录路径写文件）',
      '空路径条目 $emptyAfterSkip 个');
  check(mapped.contains('bin/npm-cli.js'),
      '解压后入口 <support>/npm/bin/npm-cli.js 必然存在（extractNpm 的幂等判据）',
      '实际入口类条目：${mapped.where((p) => p.contains('npm-cli')).join(', ')}');
  check(mapped.contains('package.json'), '含 package.json（npm CLI 自检依据）');
  check(mapped.any((p) => p.startsWith('lib/')), '含 lib/ 目录（npm CLI 依赖树）',
      '前 5 条：${mapped.take(5).join(', ')}');

  // 入口不能是符号链接（archive 的 isFile 对目录为 false；符号链接会连同
  // 链接目标文本一起落成普通文件 —— 若 bin/npm-cli.js 是链接，解压出的
  // "入口"就不是可跑的 CLI，这里必须拦住）。
  final entry = files.where((e) => e.name.split('/').skip(1).join('/') == 'bin/npm-cli.js').toList();
  check(entry.length == 1, 'bin/npm-cli.js 恰好一个条目');
  if (entry.isNotEmpty) {
    check(entry.first.isFile && !entry.first.isSymbolicLink,
        'bin/npm-cli.js 是普通文件（不是目录/符号链接）');
  }

  if (failures > 0) {
    print('\nnpm_asset_contract_test: $failures 项失败');
    exit(1);
  }
  print('\nnpm_asset_contract_test: 全部通过');
}
