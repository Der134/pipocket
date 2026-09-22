/// 内嵌引擎自检（ISSUE-017 闸门 C）：在 App 沙盒内 exec jniLibs 里的 node。
/// Android 10+ 禁止 exec 数据目录文件，因此 node 以 libnode.so 名义随 jniLibs
/// 安装到 nativeLibraryDir；依赖 .so 走 assets 解压到私有目录，用 LD_LIBRARY_PATH 供给。
library;

import 'dart:io';

import 'engine_setup.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const _engineAssets = [
  'libc++_shared.so', 'libcares.so', 'libcrypto.so.3', 'libssl.so.3',
  'libicudata.so.78', 'libicui18n.so.78', 'libicuuc.so.78', 'libicuio.so.78',
  'libicutu.so.78', 'libicutest.so.78', 'libz.so.1', 'libsqlite3.so.0',
  'libsqlite3.so', 'libffi.so',
  'libreadline.so.8', 'libhistory.so.8', 'libncursesw.so.6',
  // ISSUE-044：名字必须等于 libbash.so 的 DT_NEEDED（不能带 Debian 版本号）；
  // libtinfo.so.6 已删（只是 ncursesw 的副本，无人依赖）
  'libiconv.so', 'libcharset.so', 'libandroid-support.so',
];

class EngineProbe {
  static const _channel = MethodChannel('pipocket/native');

  final List<String> log = [];

  void _say(String s) => log.add(s);

  Future<String> _nativeLibraryDir() async =>
      await _channel.invokeMethod<String>('nativeLibraryDir') ?? '';

  /// 解压 assets/engine 的 14 个 so 到 support 目录下的 node_libs（幂等：存在即跳过）。
  Future<Directory> _ensureLibs() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/node_libs');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    for (final name in _engineAssets) {
      final f = File('${dir.path}/$name');
      if (f.existsSync() && f.lengthSync() > 0) continue;
      final data = await rootBundle.load('assets/engine/$name');
      await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      _say('解压 $name (${f.lengthSync() ~/ 1024}KB)');
    }
    return dir;
  }

  /// 运行一段内联 JS 验证 node 可执行、动态库可加载。
  Future<bool> run() async {
    log.clear();
    try {
      final nativeDir = await _nativeLibraryDir();
      _say('nativeLibraryDir = $nativeDir');
      final nodeBin = File('$nativeDir/libnode.so');
      if (!nodeBin.existsSync()) {
        _say('✗ 未找到 libnode.so（apk 未包含 arm64 jniLibs？）');
        return false;
      }
      _say('libnode.so ${(nodeBin.lengthSync() ~/ 1e6)}MB');
      final libsDir = (await _ensureLibs()).path;
      final env = {
        ...Platform.environment,
        'LD_LIBRARY_PATH': libsDir,
        'OPENSSL_CONF': '/dev/null',
        'HOME': (await getApplicationSupportDirectory()).path,
      };
      final r = await Process.run(
        nodeBin.path,
        ['-e', 'console.log("node-in-sandbox OK", process.version, process.arch)'],
        environment: env,
      );
      _say('exit=${r.exitCode}');
      _say('stdout: ${r.stdout}');
      _say('stderr: ${r.stderr}');
      if (r.exitCode != 0) return false;
      // 第二步：沙盒内运行 pi --version（资产未安装则提示）
      final cli = File('${(await EngineSetup.supportDir()).path}/pi-apk/dist/bundle/cli.js');
      if (!cli.existsSync()) {
        _say('⚠ pi 运行集未安装——先点「安装引擎资产」');
        return true;
      }
      final pv = await EngineSetup.runPiVersion(nodeBin.path);
      _say('pi --version exit=${pv.exitCode} stdout=${pv.stdout.trim()}');
      _say('stderr: ${pv.stderr}');
      return pv.exitCode == 0;
    } catch (e) {
      _say('✗ 异常: $e');
      return false;
    }
  }
}
