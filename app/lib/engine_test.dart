/// 实验 Linux 环境自检：验证真实 Node、子进程、临时文件及 Pi 版本。
library;

import 'engine_service.dart';
import 'engine_setup.dart';

class EngineProbe {
  final List<String> log = [];

  Future<bool> run() async {
    log.clear();
    try {
      await EngineSetup.extractPi();
      await EngineSetup.ensureLibs();
      final result = await EngineService.instance.runNode([
        '-e',
        r'''
console.log(JSON.stringify({stage:'node-entered',platform:process.platform,node:process.version}));
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const cp = require('node:child_process');
if (process.platform !== 'linux') throw Error('Expected Linux Node');
const glibc = process.report.getReport().header.glibcVersionRuntime;
if (!glibc) throw Error('Expected glibc');
console.log(JSON.stringify({stage:'node-started',node:process.version,glibc}));
const shell = cp.execFileSync('/bin/sh', ['-c', 'printf linux-shell-ok'], {encoding:'utf8'});
if (shell !== 'linux-shell-ok') throw Error('Shell output mismatch');
console.log(JSON.stringify({stage:'shell-complete'}));
const child = cp.execFileSync('node', ['-p', 'process.platform'], {encoding:'utf8'}).trim();
if (child !== 'linux') throw Error('Child did not use Linux Node');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pipocket-linux-probe-'));
try {
  const file = path.join(dir, 'roundtrip.txt');
  fs.writeFileSync(file, 'Linux 文件往返');
  if (fs.readFileSync(file, 'utf8') !== 'Linux 文件往返') throw Error('File roundtrip mismatch');
} finally {
  fs.rmSync(dir, {recursive:true});
}
console.log(JSON.stringify({platform:process.platform,arch:process.arch,node:process.version,glibc,shell,child}));
''',
      ]);
      log.add('Linux Node exit=${result.exitCode}');
      log.add('${result.stdout}'.trim());
      log.add('${result.stderr}'.trim());
      if (result.exitCode != 0) return false;
      final version = await EngineSetup.runPiVersion();
      log.add(
        'pi --version exit=${version.exitCode} stdout=${version.stdout}'.trim(),
      );
      log.add('${version.stderr}'.trim());
      return version.exitCode == 0;
    } catch (error, stack) {
      log.add('Linux 自检失败：$error\n$stack');
      return false;
    }
  }
}
