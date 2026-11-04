import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

/// Installs one bundled asset tree without removing the previous tree first.
class EngineAssetTransaction {
  static const _active = '.engine-assets-active.json';
  static const _journal = '.engine-assets-journal.json';
  bool _installing = false;

  String _hash(List<int> bytes) {
    var value = 0xcbf29ce484222325;
    for (final byte in bytes) {
      value = ((value ^ byte) * 0x100000001b3) & 0xffffffffffffffff;
    }
    return value.toRadixString(16).padLeft(16, '0');
  }

  String _version(File package) =>
      (jsonDecode(package.readAsStringSync())
              as Map<String, dynamic>)['version']
          as String;

  bool isBundleInstalled(
    Directory support,
    int version,
    String piVersion,
    List<String> piRequired,
    List<String> npmRequired,
  ) {
    try {
      if (File('${support.path}/$_journal').existsSync()) return false;
      final marker = jsonDecode(
        File('${support.path}/$_active').readAsStringSync(),
      ) as Map<String, dynamic>;
      final pi = Directory('${support.path}/pi-apk');
      final npm = Directory('${support.path}/npm');
      return marker['assetVersion'] == version &&
          marker['piVersion'] == piVersion &&
          marker['npmVersion'] == _version(File('${npm.path}/package.json')) &&
          marker['piArchiveHash'] is String &&
          marker['npmArchiveHash'] is String &&
          _version(File('${pi.path}/package.json')) == piVersion &&
          piRequired.every((path) => File('${pi.path}/$path').existsSync()) &&
          npmRequired.every((path) => File('${npm.path}/$path').existsSync()) &&
          marker['piCliHash'] ==
              _hash(File('${pi.path}/dist/bundle/cli.js').readAsBytesSync()) &&
          marker['npmCliHash'] ==
              _hash(File('${npm.path}/bin/npm-cli.js').readAsBytesSync());
    } catch (_) {
      return false;
    }
  }

  Future<int> _extract(
    Directory dest,
    List<int> tgz,
    int version,
    List<String> requiredPaths, {
    void Function(int)? onProgress,
  }) async {
    await dest.create(recursive: true);
    final archive = TarDecoder().decodeBytes(GZipDecoder().decodeBytes(tgz));
    String? top;
    var count = 0;
    for (final entry in archive.files) {
      if (entry.isSymbolicLink) throw FormatException('资产含符号链接');
      if (!entry.isFile) continue;
      final parts = entry.name.split('/');
      if (parts.length < 2 ||
          parts.any(
            (part) =>
                part.isEmpty ||
                part == '.' ||
                part == '..' ||
                part.contains('\\'),
          )) {
        throw FormatException('资产路径无效：${entry.name}');
      }
      top ??= parts.first;
      if (parts.first != top) throw FormatException('资产顶层目录不一致');
      final file = File('${dest.path}/${parts.skip(1).join('/')}');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(entry.content as List<int>, flush: true);
      count++;
      if (count % 400 == 0) onProgress?.call(count);
    }
    for (final path in requiredPaths) {
      if (!File('${dest.path}/$path').existsSync()) {
        throw FormatException('资产缺少 $path');
      }
    }
    await File('${dest.path}/.installed').writeAsString(
      jsonEncode({
        'assetVersion': version,
        'files': count,
        'installedAt': DateTime.now().toUtc().toIso8601String(),
      }),
      flush: true,
    );
    onProgress?.call(count);
    return count;
  }

  bool isInstalled(
    Directory support,
    String name,
    int version,
    List<String> requiredPaths,
  ) {
    final dest = Directory('${support.path}/$name');
    try {
      final marker = jsonDecode(
        File('${dest.path}/.installed').readAsStringSync(),
      );
      return marker is Map &&
          marker['assetVersion'] == version &&
          requiredPaths.every(
            (path) => File('${dest.path}/$path').existsSync(),
          );
    } catch (_) {
      return false;
    }
  }

  Future<void> install(
    Directory support,
    String name,
    List<int> tgz,
    int version,
    List<String> requiredPaths, {
    void Function(int)? onProgress,
    void Function()? beforeMarker,
    void Function()? beforeCommit,
  }) async {
    if (version <= 0) throw StateError('引擎资产清单版本无效');
    final dest = Directory('${support.path}/$name');
    if (!dest.existsSync()) {
      final backups = support
          .listSync()
          .where(
            (entry) => entry.path
                .split(Platform.pathSeparator)
                .last
                .startsWith('.$name-old-'),
          )
          .toList();
      if (backups.length > 1 ||
          backups.any(
            (entry) =>
                FileSystemEntity.typeSync(entry.path, followLinks: false) !=
                FileSystemEntityType.directory,
          )) {
        throw StateError('旧资产恢复状态不明，请重试安装');
      }
      if (backups.isNotEmpty) {
        await Directory(backups.single.path).rename(dest.path);
      }
    }
    final id = '${DateTime.now().microsecondsSinceEpoch}-$pid';
    final stage = Directory('${support.path}/.$name-staging-$id');
    final backup = Directory('${support.path}/.$name-old-$id');
    var oldMoved = false;
    var committed = false;
    try {
      await stage.create();
      final count = await _extract(
        stage,
        tgz,
        version,
        requiredPaths,
        onProgress: onProgress,
      );
      beforeMarker?.call();
      if (dest.existsSync()) {
        await dest.rename(backup.path);
        oldMoved = true;
      }
      beforeCommit?.call();
      await stage.rename(dest.path);
      committed = true;
      onProgress?.call(count);
    } catch (_) {
      if (oldMoved && !dest.existsSync()) await backup.rename(dest.path);
      rethrow;
    } finally {
      if (stage.existsSync()) {
        try {
          await stage.delete(recursive: true);
        } catch (_) {
          /* Preserve primary result. */
        }
      }
      if (committed && backup.existsSync()) {
        try {
          await backup.delete(recursive: true);
        } catch (_) {
          /* Keep committed asset. */
        }
      }
    }
  }

  Future<void> installBundle(
    Directory support, {
    required List<int> piTgz,
    required List<int> npmTgz,
    required int assetVersion,
    required String piVersion,
    required List<String> piRequired,
    required List<String> npmRequired,
    void Function()? beforeSecondSwap,
    void Function()? beforeActiveMarker,
    void Function(int)? onPiProgress,
  }) async {
    if (assetVersion <= 0) throw StateError('引擎资产清单版本无效');
    if (_installing) throw StateError('引擎资产安装正在进行');
    _installing = true;
    try {
      await _recoverBundle(support);
      final id = '${DateTime.now().microsecondsSinceEpoch}-$pid';
      final stage = Directory('${support.path}/.engine-assets-staging-$id');
      final backup = Directory('${support.path}/.engine-assets-old-$id');
      final journal = File('${support.path}/$_journal');
      final active = File('${support.path}/$_active');
      try {
        await stage.create();
        await _extract(
          Directory('${stage.path}/pi-apk'),
          piTgz,
          assetVersion,
          piRequired,
          onProgress: onPiProgress,
        );
        await _extract(
          Directory('${stage.path}/npm'),
          npmTgz,
          assetVersion,
          npmRequired,
        );
        final stagedPi = Directory('${stage.path}/pi-apk');
        final stagedNpm = Directory('${stage.path}/npm');
        if (_version(File('${stagedPi.path}/package.json')) != piVersion) {
          throw FormatException('pi 版本与引擎清单不一致');
        }
        final newMarker = File('${stage.path}/active.json');
        await newMarker.writeAsString(
          jsonEncode({
            'assetVersion': assetVersion,
            'piVersion': piVersion,
            'npmVersion': _version(File('${stagedNpm.path}/package.json')),
            'piArchiveHash': _hash(piTgz),
            'npmArchiveHash': _hash(npmTgz),
            'piCliHash': _hash(
              File('${stagedPi.path}/dist/bundle/cli.js').readAsBytesSync(),
            ),
            'npmCliHash': _hash(
              File('${stagedNpm.path}/bin/npm-cli.js').readAsBytesSync(),
            ),
          }),
          flush: true,
        );
        await backup.create();
        if (active.existsSync()) {
          await active.copy('${backup.path}/active.json');
        }
        final hadPi = Directory('${support.path}/pi-apk').existsSync();
        final hadNpm = Directory('${support.path}/npm').existsSync();
        await journal.writeAsString(
          jsonEncode({
            'id': id,
            'hadPi': hadPi,
            'hadNpm': hadNpm,
            'hadMarker': active.existsSync(),
          }),
          flush: true,
        );
        for (final name in ['pi-apk', 'npm']) {
          final dest = Directory('${support.path}/$name');
          if (dest.existsSync()) await dest.rename('${backup.path}/$name');
          if (name == 'npm') beforeSecondSwap?.call();
          await Directory('${stage.path}/$name').rename(dest.path);
        }
        beforeActiveMarker?.call();
        if (active.existsSync()) await active.delete();
        await newMarker.rename(active.path);
        await journal.delete();
      } catch (error) {
        if (journal.existsSync()) {
          try {
            await _recoverBundle(support);
          } catch (recoveryError) {
            throw StateError('资产回滚未确认：$recoveryError；原错误：$error');
          }
        }
        rethrow;
      } finally {
        if (!journal.existsSync()) {
          if (stage.existsSync()) {
            try {
              await stage.delete(recursive: true);
            } catch (_) {
              /* Retry on next check. */
            }
          }
          if (backup.existsSync()) {
            try {
              await backup.delete(recursive: true);
            } catch (_) {
              /* Retry on next check. */
            }
          }
        }
      }
    } finally {
      _installing = false;
    }
  }

  Future<void> recoverBundle(Directory support) async {
    if (_installing) throw StateError('引擎资产安装正在进行');
    await _recoverBundle(support);
  }

  Future<Directory> forceResetBundle(Directory support) async {
    if (_installing) throw StateError('引擎资产安装正在进行');
    final quarantine = Directory(
      '${support.path}/asset-quarantine-${DateTime.now().microsecondsSinceEpoch}-$pid',
    );
    final entries = support.listSync(followLinks: false).where((entry) {
      final name = entry.path.split(Platform.pathSeparator).last;
      return name == 'pi-apk' ||
          name == 'npm' ||
          name == _active ||
          name == _journal ||
          name.startsWith('.engine-assets-') ||
          name.startsWith('.pi-apk-') ||
          name.startsWith('.npm-');
    }).toList();
    await quarantine.create();
    final moved = <String>[];
    Future<void> move(String from, String to) async {
      switch (FileSystemEntity.typeSync(from, followLinks: false)) {
        case FileSystemEntityType.directory:
          await Directory(from).rename(to);
        case FileSystemEntityType.file:
          await File(from).rename(to);
        case FileSystemEntityType.link:
          await Link(from).rename(to);
        default:
          throw StateError('资产类型不明，未完成重置：$from');
      }
    }

    try {
      for (final entry in entries) {
        final name = entry.path.split(Platform.pathSeparator).last;
        await move(entry.path, '${quarantine.path}/$name');
        moved.add(name);
      }
    } catch (_) {
      for (final name in moved.reversed) {
        await move('${quarantine.path}/$name', '${support.path}/$name');
      }
      await quarantine.delete();
      rethrow;
    }
    return quarantine;
  }

  bool _validActiveMarker(
    Directory support, {
    Directory? piCandidate,
    Directory? npmCandidate,
  }) {
    try {
      final marker = jsonDecode(
        File('${support.path}/$_active').readAsStringSync(),
      ) as Map<String, dynamic>;
      final pi = piCandidate ?? Directory('${support.path}/pi-apk');
      final npm = npmCandidate ?? Directory('${support.path}/npm');
      return marker['assetVersion'] is int &&
          (marker['assetVersion'] as int) > 0 &&
          marker['piArchiveHash'] is String &&
          marker['npmArchiveHash'] is String &&
          marker['piVersion'] == _version(File('${pi.path}/package.json')) &&
          marker['npmVersion'] == _version(File('${npm.path}/package.json')) &&
          marker['piCliHash'] ==
              _hash(File('${pi.path}/dist/bundle/cli.js').readAsBytesSync()) &&
          marker['npmCliHash'] ==
              _hash(File('${npm.path}/bin/npm-cli.js').readAsBytesSync());
    } catch (_) {
      return false;
    }
  }

  Future<void> _recoverBundle(Directory support) async {
    final journal = File('${support.path}/$_journal');
    if (journal.existsSync()) {
      late final Map<String, dynamic> record;
      try {
        record =
            jsonDecode(await journal.readAsString()) as Map<String, dynamic>;
      } catch (_) {
        throw StateError('资产恢复记录损坏，状态 UNKNOWN，已保留现场');
      }
      final id = record['id'];
      if (id is! String ||
          !RegExp(r'^\d+-\d+$').hasMatch(id) ||
          record['hadPi'] is! bool ||
          record['hadNpm'] is! bool ||
          record['hadMarker'] is! bool) {
        throw StateError('资产恢复记录损坏，状态 UNKNOWN，请重装资产');
      }
      final stage = Directory('${support.path}/.engine-assets-staging-$id');
      final backup = Directory('${support.path}/.engine-assets-old-$id');
      for (final name in ['pi-apk', 'npm']) {
        final had = record[name == 'pi-apk' ? 'hadPi' : 'hadNpm'] as bool;
        final old = Directory('${backup.path}/$name');
        final staged = Directory('${stage.path}/$name');
        final dest = Directory('${support.path}/$name');
        if (had &&
            !old.existsSync() &&
            !(staged.existsSync() && dest.existsSync())) {
          throw StateError('旧 $name 资产归属不明，状态 UNKNOWN，请重装资产');
        }
        if (!had && old.existsSync()) {
          throw StateError('意外的旧 $name 资产，状态 UNKNOWN，请重装资产');
        }
      }
      final savedMarker = File('${backup.path}/active.json');
      if (record['hadMarker'] == true && !savedMarker.existsSync()) {
        throw StateError('旧资产标记缺失，状态 UNKNOWN，请重装资产');
      }
      for (final name in ['pi-apk', 'npm']) {
        final old = Directory('${backup.path}/$name');
        final dest = Directory('${support.path}/$name');
        if (old.existsSync()) {
          if (dest.existsSync()) await dest.delete(recursive: true);
          await old.rename(dest.path);
        } else if (record[name == 'pi-apk' ? 'hadPi' : 'hadNpm'] == false &&
            dest.existsSync()) {
          await dest.delete(recursive: true);
        }
      }
      final active = File('${support.path}/$_active');
      if (active.existsSync()) await active.delete();
      if (savedMarker.existsSync()) await savedMarker.copy(active.path);
      await journal.delete();
      if (stage.existsSync()) await stage.delete(recursive: true);
      if (backup.existsSync()) await backup.delete(recursive: true);
    }
    final oldCandidates = <String, Directory>{};
    final leftoversByName = <String, List<FileSystemEntity>>{};
    for (final name in ['pi-apk', 'npm']) {
      final dest = Directory('${support.path}/$name');
      final leftovers = support.listSync().where((entry) {
        final base = entry.path.split(Platform.pathSeparator).last;
        return base.startsWith('.$name-old-') ||
            base.startsWith('.$name-staging-');
      }).toList();
      final old = leftovers
          .where(
            (entry) => entry.path
                .split(Platform.pathSeparator)
                .last
                .startsWith('.$name-old-'),
          )
          .toList();
      if (old.length > 1) {
        throw StateError('多个旧 $name 目录，状态 UNKNOWN，已保留现场');
      }
      for (final entry in leftovers) {
        if (FileSystemEntity.typeSync(entry.path, followLinks: false) !=
            FileSystemEntityType.directory) {
          throw StateError('资产残留类型不明，状态 UNKNOWN，已保留现场');
        }
      }
      if (!dest.existsSync() && old.isNotEmpty) {
        oldCandidates[name] = Directory(old.single.path);
      }
      leftoversByName[name] = leftovers;
    }
    final groupOld = support
        .listSync()
        .where(
          (entry) => entry.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('.engine-assets-old-'),
        )
        .toList();
    if (groupOld.length > 1) {
      throw StateError('多个资产组旧目录，状态 UNKNOWN，已保留现场；可重置引擎资产');
    }
    final hasOrphans =
        groupOld.isNotEmpty ||
        leftoversByName.values.any((entries) => entries.isNotEmpty) ||
        support.listSync().any(
          (entry) => entry.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('.engine-assets-staging-'),
        );
    if (hasOrphans &&
        !_validActiveMarker(
          support,
          piCandidate: oldCandidates['pi-apk'],
          npmCandidate: oldCandidates['npm'],
        )) {
      throw StateError('资产标记缺失或旧资产归属不明，状态 UNKNOWN；可回退旧资产或重置引擎资产');
    }
    for (final name in ['pi-apk', 'npm']) {
      final dest = Directory('${support.path}/$name');
      final old = oldCandidates[name];
      if (old != null) await old.rename(dest.path);
      for (final entry in leftoversByName[name]!) {
        if (Directory(entry.path).existsSync()) {
          await Directory(entry.path).delete(recursive: true);
        }
      }
    }
    for (final entry in support.listSync().where((entry) {
      final base = entry.path.split(Platform.pathSeparator).last;
      return base.startsWith('.engine-assets-old-') ||
          base.startsWith('.engine-assets-staging-');
    })) {
      if (FileSystemEntity.typeSync(entry.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw StateError('资产组残留类型不明，状态 UNKNOWN，已保留现场');
      }
      await Directory(entry.path).delete(recursive: true);
    }
  }
}
