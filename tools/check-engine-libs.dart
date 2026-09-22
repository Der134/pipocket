// ISSUE-044 守护脚本：检查内嵌引擎的动态库命名与依赖是否自洽。
//
// 背景：内置 bash（libbash.so）的 DT_NEEDED 是 `libiconv.so`，而资产里那份文件被
// 按 Debian 习惯存成了 `libiconv.so.2` → 链接器按**精确文件名**找不到 →
// `CANNOT LINK EXECUTABLE: library "libiconv.so" not found`，内置 bash 全废。
// bionic 只在"已加载库"里按 SONAME 兜底，exec 新进程时没有这个兜底。
//
// 本脚本做两件事：
//   1. 资产文件名必须等于其 ELF SONAME（有 SONAME 的文件）；
//   2. 所有库的 DT_NEEDED 必须能按**同名文件**在资产/jniLibs/系统库列表里找到。
//
// 运行：dart run tools/check-engine-libs.dart（退出码 0 = 通过，1 = 有问题）

import 'dart:io';
import 'dart:typed_data';

/// Android bionic 自带的库（不需要随包下发）。
const _systemLibs = {
  'libc.so', 'libdl.so', 'libm.so', 'liblog.so', 'libz.so', 'libstdc++.so',
  'libandroid.so', 'libEGL.so', 'libGLESv2.so', 'libjnigraphics.so',
};

class ElfInfo {
  ElfInfo(this.soname, this.needed);
  final String? soname;
  final List<String> needed;
}

ElfInfo? parseElf64(File f) {
  final d = f.readAsBytesSync();
  if (d.length < 64 || d[0] != 0x7f || d[1] != 0x45 || d[2] != 0x4c || d[3] != 0x46) {
    return null; // 不是 ELF
  }
  if (d[4] != 2) return null; // 只看 64 位（arm64-v8a）
  final bd = ByteData.sublistView(d);
  final ePhOff = bd.getUint64(0x20, Endian.little);
  final ePhEntSize = bd.getUint16(0x36, Endian.little);
  final ePhNum = bd.getUint16(0x38, Endian.little);

  // (type, fileOffset, vaddr, fileSize)
  final segs = <List<int>>[];
  for (var i = 0; i < ePhNum; i++) {
    final off = ePhOff + i * ePhEntSize;
    final type = bd.getUint32(off, Endian.little);
    final pOff = bd.getUint64(off + 8, Endian.little);
    final pVaddr = bd.getUint64(off + 16, Endian.little);
    final pFilesz = bd.getUint64(off + 32, Endian.little);
    segs.add([type, pOff, pVaddr, pFilesz]);
  }

  int? v2o(int v) {
    for (final s in segs) {
      if (s[0] == 1 && v >= s[2] && v < s[2] + s[3]) return s[1] + (v - s[2]);
    }
    return null;
  }

  final dyn = segs.where((s) => s[0] == 2).toList();
  if (dyn.isEmpty) return null;
  final dynOff = dyn.first[1];
  final dynSize = dyn.first[3];

  int? strtab;
  int? sonameOff;
  final neededOffsets = <int>[];
  for (var i = 0; i < dynSize ~/ 16; i++) {
    final off = dynOff + i * 16;
    final tag = bd.getInt64(off, Endian.little);
    final val = bd.getUint64(off + 8, Endian.little);
    if (tag == 5) strtab = val;
    if (tag == 14) sonameOff = val;
    if (tag == 1) neededOffsets.add(val);
  }
  if (strtab == null) return null;
  final strBase = v2o(strtab);
  if (strBase == null) return null;

  String str(int rel) {
    var end = strBase + rel;
    while (end < d.length && d[end] != 0) {
      end++;
    }
    return String.fromCharCodes(d.sublist(strBase + rel, end));
  }

  return ElfInfo(
    sonameOff == null ? null : str(sonameOff),
    neededOffsets.map(str).toList(),
  );
}

void main() {
  final root = File.fromUri(Platform.script).parent.parent.path;
  final dirs = <Directory>[
    Directory('$root/app/assets/engine'),
    Directory('$root/app/android/app/src/main/jniLibs/arm64-v8a'),
  ];

  final files = <String, ElfInfo>{};
  for (final dir in dirs) {
    if (!dir.existsSync()) continue;
    for (final e in dir.listSync()) {
      if (e is! File) continue;
      final name = e.uri.pathSegments.last;
      // ISSUE-048：不过滤扩展名——git/git-remote-http 是无后缀 ELF，
      // 靠 parseElf64 的魔数识别，非 ELF 自动跳过。
      final info = parseElf64(e);
      if (info == null) continue;
      files[name] = info;
    }
  }

  var problems = 0;
  void bad(String msg) {
    problems++;
    print('  FAIL  $msg');
  }

  print('扫描 ${files.length} 个 ELF 动态库');
  print('');

  // 0) 先收集所有 NEEDED（判断某个文件名是否是"被需要的别名"）
  final neededNames = <String>{
    for (final e in files.values) ...e.needed,
  };

  // 1) 文件名应当等于 SONAME；例外：该文件名本身被某个库 NEEDED（合法别名拷贝）
  for (final e in files.entries) {
    final son = e.value.soname;
    if (son == null || son == e.key) continue;
    if (neededNames.contains(e.key)) continue; // 别名拷贝：链接器按文件名找得到
    bad('${e.key} 的文件名与 SONAME（$son）不一致，且没有任何库 NEEDED 这个名字'
        '——要么改名成 $son，要么它是多余拷贝（应删除）');
  }

  // 2) NEEDED 可按同名文件解析
  final provided = files.keys.toSet();
  for (final e in files.entries) {
    for (final need in e.value.needed) {
      if (provided.contains(need) || _systemLibs.contains(need)) continue;
      final sonameHit = files.entries
          .where((x) => x.value.soname == need)
          .map((x) => x.key)
          .toList();
      if (sonameHit.isNotEmpty) {
        bad('${e.key} 需要 $need：没有同名文件，只有 $sonameHit'
            '（SONAME 匹配仅在库已加载时有效，exec 场景会失败）');
      } else {
        bad('${e.key} 需要 $need：资产与 jniLibs 里都没有，且不在系统库白名单');
      }
    }
  }

  print('');
  if (problems > 0) {
    print('check-engine-libs: $problems 个问题');
    exit(1);
  }
  print('check-engine-libs: 全部通过（文件名与 SONAME、DT_NEEDED 均可解析）');
}
