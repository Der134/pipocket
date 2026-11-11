import 'dart:io';

import 'package:archive/archive.dart';

String linuxArchivePath(String value) {
  while (value.startsWith('./')) {
    value = value.substring(2);
  }
  if (value.endsWith('/')) value = value.substring(0, value.length - 1);
  if (value.isEmpty ||
      value.contains(r'\') ||
      RegExp(r'^[A-Za-z]:').hasMatch(value) ||
      value.contains('\u0000') ||
      value.split('/').any((p) => p.isEmpty || p == '.' || p == '..')) {
    throw FormatException('Linux 资产路径无效：$value');
  }
  return value;
}

void validateLinuxLinks(Map<String, String> links) {
  for (final entry in links.entries) {
    final target = entry.value;
    if (target.isEmpty ||
        target.startsWith('/') ||
        target.contains(r'\') ||
        RegExp(r'^[A-Za-z]:').hasMatch(target) ||
        target.contains('\u0000')) {
      throw FormatException('Linux 链接目标无效：${entry.key}');
    }
    final pending = [
      ...entry.key.split('/')..removeLast(),
      ...target.split('/'),
    ];
    final resolved = <String>[];
    var expanded = 0;
    while (pending.isNotEmpty) {
      final part = pending.removeAt(0);
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (resolved.isEmpty) throw FormatException('Linux 链接越界：${entry.key}');
        resolved.removeLast();
        continue;
      }
      resolved.add(part);
      final next = links[resolved.join('/')];
      if (next != null) {
        if (++expanded > 40) throw FormatException('Linux 链接循环：${entry.key}');
        resolved.removeLast();
        pending.insertAll(0, next.split('/'));
      }
    }
  }
}

/// Reads file contents from a disk-backed tar, retaining only entry metadata.
List<String> extractLinuxRootfs(String compressedPath, String destination) {
  final root = Directory(destination)..createSync();
  final tarPath = '$destination.tar';
  final compressed = InputFileStream(compressedPath);
  final unpacked = OutputFileStream(tarPath);
  try {
    if (!const GZipDecoder().decodeStream(compressed, unpacked, verify: true)) {
      throw const FormatException('Linux gzip 资产不完整');
    }
  } finally {
    compressed.closeSync();
    unpacked.closeSync();
  }
  final input = InputFileStream(tarPath);
  final decoder = TarDecoder();
  final seen = <String>{};
  final links = <String, String>{};
  final executable = <String>[];
  void parents(String name) {
    var path = root.path;
    for (final part in name.split('/')..removeLast()) {
      path = '$path/$part';
      final type = FileSystemEntity.typeSync(path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        Directory(path).createSync();
      } else if (type != FileSystemEntityType.directory) {
        throw FormatException('Linux 资产祖先不是目录：$name');
      }
    }
  }

  try {
    decoder.decodeStream(
      input,
      verify: true,
      callback: (entry) {
        final tar = decoder.files.last;
        if (tar.typeFlag == '5' && (entry.name == '.' || entry.name == './')) {
          return;
        }
        final name = linuxArchivePath(entry.name);
        if (Platform.isWindows && name.contains(':')) {
          throw FileSystemException('Windows 无法安全提取含冒号的 Linux 文件名', name);
        }
        if (name == '.installed.json') {
          throw const FormatException('Linux 资产占用安装标记');
        }
        if (!seen.add(name)) throw FormatException('Linux 资产路径重复：$name');
        if (!const ['', '0', '2', '5'].contains(tar.typeFlag)) {
          throw FormatException('Linux 资产类型不支持：$name');
        }
        parents(name);
        final path = '${root.path}/$name';
        final type = FileSystemEntity.typeSync(path, followLinks: false);
        if (tar.typeFlag == '5') {
          if (type == FileSystemEntityType.notFound) {
            Directory(path).createSync();
          } else if (type != FileSystemEntityType.directory) {
            throw FormatException('Linux 资产目录冲突：$name');
          }
        } else {
          if (type != FileSystemEntityType.notFound) {
            throw FormatException('Linux 资产路径冲突：$name');
          }
          if (tar.typeFlag == '2') {
            if (tar.fileSize != 0) {
              throw FormatException('Linux 链接包含文件内容：$name');
            }
            links[name] = tar.nameOfLinkedFile!;
          } else {
            if (tar.nameOfLinkedFile!.isNotEmpty) {
              throw FormatException('Linux 文件包含链接目标：$name');
            }
            final output = OutputFileStream(path);
            try {
              entry.writeContent(output);
              if (output.length != tar.fileSize) {
                throw FormatException('Linux 文件内容不完整：$name');
              }
            } finally {
              output.closeSync();
            }
            if ((tar.mode & 0x49) != 0) executable.add(path);
          }
        }
        entry.clear();
      },
    );
    validateLinuxLinks(links);
    for (final entry in links.entries) {
      parents(entry.key);
      final path = '${root.path}/${entry.key}';
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw FormatException('Linux 链接覆盖目录：${entry.key}');
      }
      Link(path).createSync(entry.value);
    }
    for (final required in ['usr/local/bin/node', 'usr/bin/env', 'bin/sh']) {
      if (!File('${root.path}/$required').existsSync()) {
        throw FormatException('Linux 资产缺少 $required');
      }
    }
    return executable;
  } finally {
    input.closeSync();
    File(tarPath).deleteSync();
  }
}

({String executable, List<String> arguments, Map<String, String> environment})
linuxRuntimeCommand({
  required String nativeDir,
  required String supportPath,
  required String cwd,
  required List<String> nodeArgs,
  required Map<String, String> environment,
  required Map<String, String> hostEnvironment,
}) {
  for (final path in [nativeDir, supportPath, cwd]) {
    if (!path.startsWith('/') ||
        path.contains('//') ||
        (path.endsWith('/') && path != '/') ||
        path.contains(':') ||
        path.contains('\u0000') ||
        path.contains(r'\') ||
        path.split('/').any((p) => p == '.' || p == '..')) {
      throw ArgumentError('Linux 启动路径必须是绝对路径');
    }
  }
  if (cwd == '/') throw ArgumentError('Linux 工作区不能绑定宿主根目录');
  if (supportPath.lastIndexOf('/') == 0) {
    throw ArgumentError('Linux 应用目录不能绑定宿主根目录');
  }
  for (final entry in environment.entries) {
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(entry.key) ||
        entry.value.contains('\u0000')) {
      throw ArgumentError('Linux 环境变量无效');
    }
  }
  final guest = {...environment}
    ..removeWhere(
      (key, _) =>
          key == 'LD_LIBRARY_PATH' ||
          key == 'LD_PRELOAD' ||
          key == 'BASH_ENV' ||
          key == 'PIPOCKET_NODE_BIN' ||
          key.startsWith('PROOT_'),
    )
    ..addAll({
      'PATH': '/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin',
      'HOME': supportPath,
      'SHELL': '/bin/bash',
      'TMPDIR': '/tmp',
      'UV_USE_IO_URING': '0',
      'LANG': 'C.UTF-8',
    });
  final host = {...hostEnvironment}
    ..removeWhere((key, _) => key == 'LD_PRELOAD' || key.startsWith('PROOT_'))
    ..addAll({
      'LD_LIBRARY_PATH': nativeDir,
      'PROOT_LOADER': '$nativeDir/libproot-loader.so',
      'PROOT_TMP_DIR': '$supportPath/linux-proot-tmp',
      'PROOT_L2S_DIR': '$supportPath/linux-proot-links',
    });
  final parent = supportPath.substring(0, supportPath.lastIndexOf('/'));
  return (
    executable: '$nativeDir/libproot.so',
    arguments: [
      '--kill-on-exit',
      '--link2symlink',
      '--sysvipc',
      '-L',
      '-0',
      '--rootfs=$supportPath/linux-rootfs',
      '--cwd=$cwd',
      for (final path in [
        '/dev',
        '/proc',
        '/sys',
        '/system',
        '/apex',
        parent,
        cwd,
      ])
        '--bind=$path:$path',
      '--bind=$supportPath/linux-shm:/dev/shm',
      '/usr/bin/env',
      '-i',
      for (final entry in guest.entries) '${entry.key}=${entry.value}',
      '/usr/local/bin/node',
      ...nodeArgs,
    ],
    environment: host,
  );
}
