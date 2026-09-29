// O8 只读校验脚本：证明 app/assets/engine/npm.tgz 能被 Dart archive 解开，
// 且结构满足冻结契约（消费方 engine_setup/engine_service 按此编码）：
//   1. gzip tar；
//   2. 顶层**有且只有一个**目录（解压方用 `rel.skip(1)`，与 pi.tgz 同款）；
//   3. 入口落在 `<顶层>/bin/npm-cli.js`。
//
// 只读：不写任何文件；可重复运行（幂等）。
// 运行（脚本在 app/ 之外，必须显式指定 app 的 package config 才能解析
// package:archive —— 与 app 解压用的是同一个包，这才算"同款解压"证明）：
//   cd pipocket\app
//   dart --packages=.dart_tool\package_config.json run ..\tools\check-engine-npm-tgz.dart [可选 tgz 路径]
// 退出码：0 = 通过；1 = 有问题。

import 'dart:io';

import 'package:archive/archive.dart';

const _entryPath = 'bin/npm-cli.js';

/// 按优先级给出候选 tgz 路径（默认取仓库内交付位置）。
List<String> _candidates(List<String> args) {
  if (args.isNotEmpty) return [args.first];
  final scriptDir = File.fromUri(Platform.script).parent; // tools/
  final root = scriptDir.parent; // pipocket/
  return [
    '$root/app/assets/engine/npm.tgz',
    '${Directory.current.path}/app/assets/engine/npm.tgz',
    '${Directory.current.path}/../app/assets/engine/npm.tgz',
  ];
}

void main(List<String> args) {
  var problems = 0;
  void bad(String msg) {
    problems++;
    print('  FAIL  $msg');
  }

  String? tgzPath;
  for (final c in _candidates(args)) {
    if (File(c).existsSync()) {
      tgzPath = c;
      break;
    }
  }
  if (tgzPath == null) {
    print('FAIL  找不到 npm.tgz，候选路径：');
    for (final c in _candidates(args)) {
      print('        $c');
    }
    exit(1);
  }

  final f = File(tgzPath);
  print('tgz: ${f.absolute.path}');
  print('tgz 字节数: ${f.lengthSync()}');

  final List<int> tarBytes;
  final Archive archive;
  try {
    final raw = f.readAsBytesSync();
    tarBytes = GZipDecoder().decodeBytes(raw);
    archive = TarDecoder().decodeBytes(tarBytes);
  } catch (e) {
    print('FAIL  GZipDecoder/TarDecoder 解不开：$e');
    exit(1);
  }
  print('gunzip 后 tar 字节数: ${tarBytes.length}');
  print('tar 条目总数（含目录条目）: ${archive.files.length}');

  final files = archive.files.where((e) => e.isFile).toList();
  var bytes = 0;
  for (final e in files) {
    bytes += e.size;
  }
  print('解压后文件数: ${files.length}');
  print('解压后总字节数: $bytes');

  // 1) 顶层目录：所有条目必须同一个第一段
  final tops = <String>{};
  var escapes = 0;
  var longest = 0;
  var nonAscii = 0;
  for (final e in archive.files) {
    final parts = e.name.split('/');
    if (parts.isEmpty || parts.first.isEmpty) {
      bad('条目路径异常：${e.name}');
      continue;
    }
    tops.add(parts.first);
    if (parts.contains('..')) escapes++;
    if (e.name.length > longest) longest = e.name.length;
    for (final r in e.name.runes) {
      if (r > 127) nonAscii++;
    }
  }
  print('顶层名集合: $tops');
  print('最长条目路径长度: $longest');
  print('非 ASCII 条目名 rune 数: $nonAscii');
  if (tops.length != 1) {
    bad('顶层目录不唯一（${tops.length} 个）：$tops —— 解压方 rel.skip(1) 会丢错东西');
  }
  if (escapes > 0) bad('有 $escapes 个条目含 ".."（路径逃逸风险）');
  final top = tops.length == 1 ? tops.first : null;
  if (top != null) print('顶层目录: $top/');

  // 2) 入口与其它启动文件
  final names = {for (final e in archive.files) e.name};
  final want = top == null ? null : '$top/$_entryPath';
  print('契约入口 $want: ${want != null && names.contains(want)}');
  if (want == null || !names.contains(want)) {
    bad('找不到契约入口 <顶层>/$_entryPath');
  }
  print('顶层/bin 下的条目:');
  for (final n in names.where((n) => top != null && n.startsWith('$top/bin/')).toList()
    ..sort()) {
    print('  $n');
  }
  for (final extra in ['npx-cli.js', 'npm-prefix.js', 'npm', 'npm.cmd']) {
    final p = top == null ? null : '$top/bin/$extra';
    print('是否存在 bin/$extra: ${p != null && names.contains(p)}');
  }
  final libCli = top == null ? null : '$top/lib/cli.js';
  print('是否存在 lib/cli.js: ${libCli != null && names.contains(libCli)}');
  final pkgJson = top == null ? null : '$top/package.json';
  print('是否存在 package.json: ${pkgJson != null && names.contains(pkgJson)}');
  if (libCli == null || !names.contains(libCli)) {
    bad('缺少 lib/cli.js（npm-cli.js 会 require 它）');
  }
  if (pkgJson == null || !names.contains(pkgJson)) {
    bad('缺少 package.json（npm 读自身版本会用）');
  }
  // npm-cli.js 只有一层 require('../lib/cli.js')，内容须如实
  if (want != null && names.contains(want)) {
    final entry = files.firstWhere((e) => e.name == want);
    final text = String.fromCharCodes(entry.content as List<int>);
    print('$_entryPath 内容: ${text.trim().replaceAll('\n', ' | ')}');
    if (!text.contains("../lib/cli.js")) {
      bad('$_entryPath 与预期不符（应 require ../lib/cli.js）');
    }
  }

  print('');
  if (problems > 0) {
    print('check-engine-npm-tgz: $problems 个问题');
    exit(1);
  }
  print('check-engine-npm-tgz: 全部通过（可解压、顶层唯一、入口存在）');
}
