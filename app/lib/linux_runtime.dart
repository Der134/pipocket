import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';

import 'linux_rootfs.dart';

class LinuxRuntime {
  static const _native = MethodChannel('pipocket/native');
  static Future<void>? _installing;

  static Future<void> ensureInstalled(String supportPath) async {
    if (_installing != null) return _installing!;
    final task = _install(supportPath);
    _installing = task;
    try {
      await task;
    } finally {
      _installing = null;
    }
  }

  static Future<void> _install(String supportPath) async {
    final manifest = jsonDecode(
      await rootBundle.loadString('assets/linux/manifest.json'),
    ) as Map<String, dynamic>;
    final version = manifest['runtimeVersion'] as String;
    final digest = manifest['rootfsSha256'] as String;
    if (version.isEmpty || !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException('Linux 资产清单无效');
    }
    final root = Directory('$supportPath/linux-rootfs');
    final rootType = await FileSystemEntity.type(root.path, followLinks: false);
    if (rootType != FileSystemEntityType.notFound) {
      if (rootType != FileSystemEntityType.directory) {
        throw const FormatException('Linux 安装路径不是目录');
      }
      final markerFile = File('${root.path}/.installed.json');
      if (await FileSystemEntity.type(markerFile.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const FormatException('Linux 安装标记缺失');
      }
      final marker =
          jsonDecode(await markerFile.readAsString()) as Map<String, dynamic>;
      if (marker['runtimeVersion'] != version ||
          marker['rootfsSha256'] != digest) {
        throw const FormatException('Linux 资产版本不匹配，未覆盖已有目录');
      }
      final base = await root.resolveSymbolicLinks();
      for (final path in ['usr/local/bin/node', 'usr/bin/env', 'bin/sh']) {
        final required = File('${root.path}/$path');
        if (!await required.exists()) {
          throw FormatException('Linux 资产缺少 $path');
        }
        if (!(await required.resolveSymbolicLinks()).startsWith('$base/')) {
          throw FormatException('Linux 必需文件越界：$path');
        }
      }
      return;
    }
    final stage = await Directory(supportPath).createTemp('.linux-install-');
    try {
      final archive = File('${stage.path}/rootfs.tar.gz');
      {
        final bytes = await rootBundle.load('assets/linux/rootfs.tar.gz');
        await archive.writeAsBytes(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          flush: true,
        );
      }
      final actual = await _native.invokeMethod<String>('hashFile', {
        'path': archive.path,
      });
      if (actual != digest) throw const FormatException('Linux 资产 SHA256 不匹配');
      final stagingPath = '${stage.path}/rootfs';
      final archivePath = archive.path;
      final executable = await Isolate.run(
        () => extractLinuxRootfs(archivePath, stagingPath),
      );
      for (var offset = 0; offset < executable.length; offset += 128) {
        final end = offset + 128 < executable.length
            ? offset + 128
            : executable.length;
        await _native.invokeMethod<void>('chmodFiles', {
          'paths': executable.sublist(offset, end),
          'mode': 493,
        });
      }
      await File('$stagingPath/.installed.json').writeAsString(
        jsonEncode({'runtimeVersion': version, 'rootfsSha256': digest}),
        flush: true,
      );
      await Directory(stagingPath).rename(root.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  static Future<
    ({
      String executable,
      List<String> arguments,
      Map<String, String> environment,
    })
  >
  command({
    required String nativeDir,
    required String supportPath,
    required String cwd,
    required List<String> nodeArgs,
    required Map<String, String> environment,
  }) async {
    await ensureInstalled(supportPath);
    if (!await Directory(cwd).exists()) {
      throw FileSystemException('Linux 工作目录不存在', cwd);
    }
    await Directory('$supportPath/linux-proot-tmp').create();
    await Directory('$supportPath/linux-proot-links').create();
    await Directory('$supportPath/linux-shm').create();
    return linuxRuntimeCommand(
      nativeDir: nativeDir,
      supportPath: supportPath,
      cwd: cwd,
      nodeArgs: nodeArgs,
      environment: environment,
      hostEnvironment: Platform.environment,
    );
  }
}
