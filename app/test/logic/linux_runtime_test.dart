import 'dart:io';

import 'package:archive/archive.dart';

import '../../lib/linux_rootfs.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void rejects(void Function() action, String message) {
  try {
    action();
  } on FormatException {
    return;
  } on ArgumentError {
    return;
  }
  throw StateError(message);
}

Future<void> main() async {
  for (final path in ['usr/local/bin/node', './usr/bin/env', 'bin/']) {
    check(!linuxArchivePath(path).startsWith('/'), 'relative package path');
  }
  check(
    linuxArchivePath('var/lib/dpkg/info/gcc-14-base:arm64.list').contains(':'),
    'POSIX dpkg path',
  );
  for (final path in [
    '/usr/bin/node',
    '../node',
    'usr/../../node',
    r'usr\node',
    'usr//node',
    'usr/./node',
    'C:/node',
    'usr/\u0000node',
  ]) {
    rejects(() => linuxArchivePath(path), 'accepted unsafe archive path');
  }
  validateLinuxLinks({
    'bin': 'usr/bin',
    'usr/bin/sh': 'dash',
    'usr/local/bin/npm': '../lib/node_modules/npm/bin/npm-cli.js',
  });
  rejects(() => validateLinuxLinks({'bin': '/usr/bin'}), 'absolute link');
  rejects(() => validateLinuxLinks({'bin': '../outside'}), 'escaping link');
  rejects(
    () => validateLinuxLinks({'a': '.', 'b': 'a/..'}),
    'combined link escape',
  );
  rejects(() => validateLinuxLinks({'a': 'b', 'b': 'a'}), 'link cycle');

  // Failure archives retain bytes from the repository's real engine manifest.
  final data = File.fromUri(
    Platform.script.resolve('../../assets/engine/engine_manifest.json'),
  ).readAsBytesSync();
  final temp = await Directory.systemTemp.createTemp(
    'pipocket-linux-rootfs-test-',
  );
  try {
    var index = 0;
    void rejectArchive(
      List<({String name, String type, String link})> entries,
      String expected,
    ) {
      final output = OutputMemoryStream();
      for (final entry in entries) {
        final tar = TarFile()
          ..filename = entry.name
          ..typeFlag = entry.type
          ..mode = 420
          ..nameOfLinkedFile = entry.link
          ..fileSize = entry.type == '0' ? data.length : 0;
        if (entry.type == '0') tar.contentBytes = data;
        tar.write(output);
      }
      output.writeBytes(List<int>.filled(1024, 0));
      final archive = File('${temp.path}/case-${index++}.tar.gz')
        ..writeAsBytesSync(GZipEncoder().encode(output.getBytes()));
      final destination = '${archive.path}.root';
      try {
        extractLinuxRootfs(archive.path, destination);
      } on FormatException catch (error) {
        check(
          error.message.contains(expected),
          'failure came from wrong boundary: ${error.message}',
        );
        check(
          !File('${temp.path}/escaped').existsSync(),
          'archive escaped staging',
        );
        check(
          !File('$destination/.installed.json').existsSync(),
          'failed tree got a marker',
        );
        return;
      }
      throw StateError('unsafe archive was accepted');
    }

    rejectArchive([(name: '../escaped', type: '0', link: '')], '路径无效');
    rejectArchive([(name: '/escaped', type: '0', link: '')], '路径无效');
    rejectArchive([
      (name: 'usr/share/item', type: '1', link: 'usr/share/source'),
    ], '类型不支持');
    rejectArchive([(name: 'dev/fifo', type: '6', link: '')], '类型不支持');
    rejectArchive([(name: '.installed.json', type: '0', link: '')], '安装标记');
    rejectArchive([
      (name: 'usr/share/item', type: '0', link: ''),
      (name: 'usr/share/item', type: '0', link: ''),
    ], '路径重复');
    rejectArchive([
      (name: 'usr/share/link', type: '2', link: '../../../escaped'),
    ], '链接越界');
    rejectArchive([
      (name: 'usr/share/link', type: '2', link: '.'),
      (name: 'usr/share/link/item', type: '0', link: ''),
    ], '覆盖目录');
  } finally {
    await temp.delete(recursive: true);
  }

  const support = '/data/user/0/com.pipocket.linuxlab.debug/files';
  const native = '/data/app/package/lib/arm64';
  const cwd = '$support/workspace';
  final command = linuxRuntimeCommand(
    nativeDir: native,
    supportPath: support,
    cwd: cwd,
    nodeArgs: ['$support/pi-apk/dist/bundle/cli.js', '--mode', 'rpc'],
    environment: {
      'LD_LIBRARY_PATH': '/android/libs',
      'LD_PRELOAD': '/android/preload',
      'BASH_ENV': '/android/bootstrap',
      'PI_CODING_AGENT_DIR': '$support/pihome',
      'PROOT_LOADER': '/wrong/guest-loader',
      'PATH': '/android/bin',
    },
    hostEnvironment: {
      'PATH': '/system/bin',
      'LD_PRELOAD': '/wrong/preload',
      'PROOT_LOADER': '/wrong/host-loader',
    },
  );
  check(command.executable == '$native/libproot.so', 'PRoot executable');
  check(command.arguments.contains('--rootfs=$support/linux-rootfs'), 'rootfs');
  check(
    command.arguments.contains('--bind=$support/linux-shm:/dev/shm'),
    'private shm',
  );
  check(
    command.arguments.contains(
      '--bind=/data/user/0/com.pipocket.linuxlab.debug:/data/user/0/com.pipocket.linuxlab.debug',
    ),
    'app path binding',
  );
  check(command.arguments.contains('--bind=$cwd:$cwd'), 'workspace binding');
  check(
    command.arguments.contains('PI_CODING_AGENT_DIR=$support/pihome'),
    'configuration path retained',
  );
  check(
    command.arguments.contains('HOME=$support') &&
        command.arguments.contains('TMPDIR=/tmp'),
    'guest home/tmp',
  );
  check(
    command.arguments.contains('UV_USE_IO_URING=0'),
    'Android kernel compatibility',
  );
  check(
    !command.arguments.any(
      (arg) =>
          arg.startsWith('LD_') ||
          arg.startsWith('BASH_ENV=') ||
          arg.startsWith('PROOT_'),
    ),
    'host loader leaked into guest',
  );
  check(
    command.environment['LD_LIBRARY_PATH'] == native &&
        !command.environment.containsKey('LD_PRELOAD'),
    'host loader environment',
  );
  check(
    command.environment['PROOT_LOADER'] == '$native/libproot-loader.so',
    'PRoot loader',
  );
  for (final invalid in ['/', '/data/../etc', '/data:outside', '//']) {
    rejects(
      () => linuxRuntimeCommand(
        nativeDir: native,
        supportPath: support,
        cwd: invalid,
        nodeArgs: [],
        environment: {},
        hostEnvironment: {},
      ),
      'unsafe bind',
    );
  }
  rejects(
    () => linuxRuntimeCommand(
      nativeDir: native,
      supportPath: support,
      cwd: cwd,
      nodeArgs: [],
      environment: {'-S': 'sh'},
      hostEnvironment: {},
    ),
    'env option injection',
  );
  print('Linux runtime: archive boundaries and launch contract verified');
}
