/// 引擎资产安装（ISSUE-018）：把 APK 内的 pi.tgz（裁剪版 pi 运行集）
/// 解压到 App 私有目录，并准备 piHome（PI_CODING_AGENT_DIR）。
/// 全程纯 Dart（archive 包），不依赖设备外部工具。
library;

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

class EngineSetup {
  static const _tgzAsset = 'assets/engine/pi.tgz';

  static Future<Directory> supportDir() => getApplicationSupportDirectory();
  static Future<Directory> piHome() async =>
      Directory('${(await supportDir()).path}/pihome');
  static Future<File> piCli() async =>
      File('${(await supportDir()).path}/pi-apk/dist/bundle/cli.js');

  /// 解压 pi.tgz → 私有目录 pi-apk/（幂等：marker 存在即跳过，force 可重装）。
  /// onProgress(已解压文件数)，-1 表示已安装跳过。
  static Future<void> extractPi({void Function(int)? onProgress, bool force = false}) async {
    final support = await supportDir();
    final dest = Directory('${support.path}/pi-apk');
    final marker = File('${dest.path}/.installed');
    if (marker.existsSync() && !force) {
      await _ensurePiHome();
      onProgress?.call(-1); // -1 = 已安装
      return;
    }
    if (dest.existsSync()) dest.deleteSync(recursive: true);
    dest.createSync(recursive: true);

    // 11.5MB tgz → 读入内存 → gzip 解码 → 逐文件落盘
    final raw = await rootBundle.load(_tgzAsset);
    final tarBytes = GZipDecoder().decodeBytes(raw.buffer.asUint8List());
    final archive = TarDecoder().decodeBytes(tarBytes);
    var n = 0;
    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      final rel = entry.name.split('/');
      if (rel.isEmpty) continue;
      final target = File('${dest.path}/${rel.skip(1).join('/')}');
      final parent = target.parent;
      if (!parent.existsSync()) parent.createSync(recursive: true);
      await target.writeAsBytes(entry.content as List<int>, flush: true);
      n++;
      if (n % 400 == 0) onProgress?.call(n);
    }
    onProgress?.call(n);
    await marker.writeAsString('pi runtime extracted: $n files');
    await _ensurePiHome();
  }

  /// piHome：模型目录缓存 + 默认设置（用户拍板：flash + thinking off）。
  /// settings.json 若用户已改过则不覆盖（write-if-missing）。
  static Future<void> _ensurePiHome() async {
    final home = await piHome();
    if (!home.existsSync()) home.createSync(recursive: true);
    final models = await rootBundle.load('assets/engine/models-store.json');
    await File('${home.path}/models-store.json')
        .writeAsBytes(models.buffer.asUint8List(), flush: true);
    final settings = File('${home.path}/settings.json');
    if (!settings.existsSync()) {
      final s = await rootBundle.loadString('assets/engine/settings.json');
      await settings.writeAsString(s, flush: true);
    }
  }

  /// 沙盒内运行 `pi --version`（node 于 nativeLibraryDir，LD_LIBRARY_PATH 指向私有 node_libs）。
  static Future<ProcessResult> runPiVersion(String nodeBin) async {
    final support = await supportDir();
    final cli = await piCli();
    return Process.run(nodeBin, [cli.path, '--version'], environment: {
      ...Platform.environment,
      'LD_LIBRARY_PATH': '${support.path}/node_libs',
      'OPENSSL_CONF': '/dev/null',
      'HOME': support.path,
      'PI_CODING_AGENT_DIR': '${support.path}/pihome',
    });
  }
}
