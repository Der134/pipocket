/// 引擎资产安装（ISSUE-018）：把 APK 内的 pi.tgz（裁剪版 pi 运行集）
/// 解压到 App 私有目录，并准备 piHome（PI_CODING_AGENT_DIR）。
/// 全程纯 Dart（archive 包），不依赖设备外部工具。
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'settings_merge.dart';

/// ISSUE-022：引擎资产安装状态（引擎页首启引导用）。
class EngineAssetsStatus {
  const EngineAssetsStatus({
    required this.installed,
    required this.cliExists,
    required this.markerExists,
    this.needsUpdate = false,
    this.piVersion,
    this.markerVersion,
  });

  /// 资产齐备（marker + cli.js 都在）**且版本与 APK 内 manifest 一致**。
  final bool installed;
  final bool cliExists;
  final bool markerExists;

  /// ISSUE-032：marker 存在但版本与 APK 内 manifest 不一致（或旧格式无法解析）
  /// → 内嵌引擎升级过，需要 force 重装资产。这是"升级 APK 后仍跑旧 pi"的防线。
  final bool needsUpdate;

  /// APK 内 manifest 声明的 pi 版本（关于/引擎页展示用）。
  final String? piVersion;

  /// marker 里记录的资产版本号（诊断用）。
  final int? markerVersion;

  /// 半成品：有 marker 但 cli.js 丢了（解压中断/被清理），需重装。
  bool get partial => markerExists && !cliExists;
}

class EngineSetup {
  static const _tgzAsset = 'assets/engine/pi.tgz';

  /// O8（ISSUE-064 C1 的出路）：随 APK 下发的内置 npm。
  /// 沙盒里没有裸 `npm`（`spawn npm ENOENT`），唯一可 exec 的是
  /// nativeLibraryDir 里的 libnode.so，所以 pi 侧必须走
  /// `npmCommand = [libnode.so, <support>/npm/bin/npm-cli.js]`
  /// （注入方：EngineService._injectNpmCommand）。
  static const _npmTgzAsset = 'assets/engine/npm.tgz';

  /// 随 APK 下发、需解压到私有 node_libs 的动态库（node 依赖 + bash 链依赖）
  static const engineAssets = [
    'libc++_shared.so', 'libcares.so', 'libcrypto.so.3', 'libssl.so.3',
    'libicudata.so.78', 'libicui18n.so.78', 'libicuuc.so.78', 'libicuio.so.78',
    'libicutu.so.78', 'libicutest.so.78', 'libz.so.1', 'libsqlite3.so.0',
    'libsqlite3.so', 'libffi.so',
    'libreadline.so.8', 'libhistory.so.8', 'libncursesw.so.6',
    // ISSUE-044：**文件名必须等于 ELF 里 NEEDED 的名字，不能照抄 Debian 的版本号命名**。
    // Termux 包里的真身就叫 libiconv.so（其 SONAME=libiconv.so），bash 的 DT_NEEDED
    // 也是 libiconv.so；之前存成 libiconv.so.2 → 链接器按精确名找不到 →
    // `CANNOT LINK EXECUTABLE: library "libiconv.so" not found`，内置 bash 全废。
    // （bionic 只在"已加载库"里按 SONAME 兜底，exec 新进程时没有这个兜底。）
    // libtinfo.so.6 已删：它只是 libncursesw.so.6 的副本（Termux 里是 symlink），
    // 没有任何库 NEEDED 它，纯属 384KB 死重。
    'libiconv.so', 'libcharset.so', 'libandroid-support.so',
  ];

  static Future<Directory> supportDir() => getApplicationSupportDirectory();
  static Future<Directory> piHome() async =>
      Directory('${(await supportDir()).path}/pihome');
  static Future<File> piCli() async =>
      File('${(await supportDir()).path}/pi-apk/dist/bundle/cli.js');

  /// O8：内置 npm 的入口（`_injectNpmCommand` 与安装流程共用同一路径口径）。
  static Future<File> npmCli() async =>
      File('${(await supportDir()).path}/npm/bin/npm-cli.js');

  /// ISSUE-032：读 APK 内资产清单的 assetVersion。
  /// 读不到（manifest 缺失/损坏）返回 null —— 调用方按"无法确认版本"处理，
  /// **宁可要求重装也不能让用户跑旧引擎**。
  static Future<int?> manifestAssetVersion() async {
    try {
      final m = jsonDecode(
              await rootBundle.loadString('assets/engine/engine_manifest.json'))
          as Map<String, dynamic>;
      return (m['assetVersion'] as num).toInt();
    } catch (_) {
      return null;
    }
  }

  /// ISSUE-032：读已安装 marker 的 assetVersion。
  /// 旧版 marker 是纯文本（'pi runtime extracted: N files'）→ 解析失败返回
  /// null，与"版本不一致"同样按 needsUpdate 处理。
  static Future<int?> markerAssetVersion(File marker) async {
    try {
      final j = jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
      return (j['assetVersion'] as num).toInt();
    } catch (_) {
      return null;
    }
  }

  /// ISSUE-022：资产安装状态查询（引擎页首启引导用）。
  ///
  /// 为什么需要：全新安装后直接点「启动引擎」会抛「引擎未安装」异常，
  /// 但按钮本来就能点，用户看到的是"点了没反应"——必须在按钮层面就拦住。
  /// 判定同时看 marker 与 cli.js，两者都在才算装好（防解压中断留下半成品）。
  ///
  /// ISSUE-032 补版本判定：marker 存在 ≠ 可用。marker 里的 assetVersion
  /// 必须与 APK 内 manifest 一致，否则用户升级 APK 后仍跑旧 pi 且毫无提示
  /// （旧 marker 连版本都没有，同样判 needsUpdate）。
  static Future<EngineAssetsStatus> assetsStatus() async {
    final support = await supportDir();
    final marker = File('${support.path}/pi-apk/.installed');
    final cli = File('${support.path}/pi-apk/dist/bundle/cli.js');
    final markerExists = marker.existsSync();
    final cliExists = cli.existsSync();
    final want = await manifestAssetVersion();
    final got = markerExists ? await markerAssetVersion(marker) : null;
    final versionMatch = want != null && got != null && want == got;
    final needsUpdate = markerExists && !versionMatch;
    String? piVersion;
    try {
      piVersion = (jsonDecode(await rootBundle
              .loadString('assets/engine/engine_manifest.json'))
          as Map<String, dynamic>)['piVersion'] as String?;
    } catch (_) {}
    return EngineAssetsStatus(
      installed: markerExists && cliExists && versionMatch,
      cliExists: cliExists,
      markerExists: markerExists,
      needsUpdate: needsUpdate,
      piVersion: piVersion,
      markerVersion: got,
    );
  }

  /// 解压 assets/engine 的 so 到私有目录 node_libs（幂等：存在即跳过）。
  static Future<Directory> ensureLibs({void Function(String name)? onExtract}) async {
    final support = await supportDir();
    final dir = Directory('${support.path}/node_libs');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    for (final name in engineAssets) {
      final f = File('${dir.path}/$name');
      if (f.existsSync() && f.lengthSync() > 0) continue;
      final data = await rootBundle.load('assets/engine/$name');
      await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      onExtract?.call(name);
    }
    return dir;
  }

  /// 解压 pi.tgz → 私有目录 pi-apk/（幂等：marker 存在即跳过，force 可重装）。
  /// onProgress(已解压文件数)，-1 表示已安装跳过。
  static Future<void> extractPi({void Function(int)? onProgress, bool force = false}) async {
    final support = await supportDir();
    final dest = Directory('${support.path}/pi-apk');
    final marker = File('${dest.path}/.installed');
    if (marker.existsSync() && !force) {
      await _ensurePiHome();
      await extractNpm(); // O8：老装机（pi 已在、npm 缺）也在这里补齐，幂等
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
    // O8：npm 资产跟着 pi 一起装。降级不变量在 [extractNpm] 内部（本方法绝不抛异常），
    // 因此这里与 marker 命中分支（:164）**都不需要**再包 try/catch。
    await extractNpm();
    // ISSUE-032：marker 记 JSON（带 assetVersion）。升级 APK 后
    // assetsStatus() 靠它与 manifest 比对，决定是否提示重装。
    final want = await manifestAssetVersion();
    await marker.writeAsString(jsonEncode({
      'assetVersion': want,
      'files': n,
      'installedAt': DateTime.now().toUtc().toIso8601String(),
    }), flush: true);
    await _ensurePiHome();
  }

  /// O8：解压 assets/engine/npm.tgz → 私有目录 npm/（幂等：入口文件存在即跳过）。
  ///
  /// 结构与 pi.tgz 同款：tgz 内顶层是一个目录，解压时 `rel.skip(1)` 剥掉
  /// （与 extractPi 一致；两个 tgz 的打包口径由资产入库方保证）。
  /// **不参与 pi 的 marker 语义**：marker 仍只记 pi 资产的 assetVersion，
  /// npm 的"装没装"只由 `<support>/npm/bin/npm-cli.js` 是否存在回答。
  ///
  /// ⚠️ **本方法绝不抛异常**（ISSUE-078 降级策略，2026-09-29 phase-86 修正）：
  /// npm 只是可选的扩展来源，而引擎资产是 App 的硬前置 —— 若让异常抛出去，一个
  /// **漏打 npm.tgz** 的包会让「安装引擎资产」整体失败、App 完全不可用（风险不对称）。
  /// 降级后果可控：入口文件不存在 ⇒ `EngineService._injectNpmCommand` 不注入
  /// `npmCommand` ⇒ `npm:` 装包退回 `spawn npm ENOENT`（即 O8 之前的行为）。
  /// 降级做在本方法内（而不是逐个调用点包 try/catch）：`extractPi` 有**两处**调用
  /// （marker 命中分支与全量解压分支），包在调用点上容易漏掉一处 —— 这正是本修正的由来。
  static Future<void> extractNpm({bool force = false}) async {
    try {
      final entry = await npmCli();
      final dest = entry.parent.parent; // <support>/npm
      if (entry.existsSync() && !force) return;
      if (dest.existsSync()) dest.deleteSync(recursive: true);
      dest.createSync(recursive: true);

      final raw = await rootBundle.load(_npmTgzAsset);
      final tarBytes = GZipDecoder().decodeBytes(raw.buffer.asUint8List());
      final archive = TarDecoder().decodeBytes(tarBytes);
      for (final e in archive.files) {
        if (!e.isFile) continue;
        final rel = e.name.split('/');
        if (rel.isEmpty) continue;
        final target = File('${dest.path}/${rel.skip(1).join('/')}');
        final parent = target.parent;
        if (!parent.existsSync()) parent.createSync(recursive: true);
        await target.writeAsBytes(e.content as List<int>, flush: true);
      }
    } catch (_) {
      // 刻意静默：npm 的「装没装」由 <support>/npm/bin/npm-cli.js 是否存在唯一表达，
      // 无需另记错误；npm.tgz 是否真的进包由构建侧核对（`tools/check-engine-npm-tgz.dart`）。
    }
  }

  /// piHome：模型目录缓存 + 出厂设置（用户拍板 2026-10-06：**不设默认模型**，留空；
  /// 仅 thinking off）。旧资产曾写死 `deepseek/deepseek-v4-flash`（ISSUE-074：该 id 不存在）。
  /// settings.json 若用户已改过则不覆盖（write-if-missing）。
  static Future<void> _ensurePiHome() async {
    final home = await piHome();
    if (!home.existsSync()) home.createSync(recursive: true);
    // ISSUE-079（pi 1.0.4）：models-store 变成 **pi 自管的用户级商店**（首启写 `{}`，catalog 内嵌在 dist）。
    // 旧实现每次启动都无条件覆盖 ⇒ 会把 pi 自己刷新出来的商店打回出厂快照。改为 write-if-missing：
    // 全新装机仍有出厂种子（当前 = `{}`，与 1.0.4 首启一致），老装机不再被覆盖。
    final models = File('${home.path}/models-store.json');
    if (!models.existsSync()) {
      final seed = await rootBundle.load('assets/engine/models-store.json');
      await models.writeAsBytes(seed.buffer.asUint8List(), flush: true);
    }
    final settings = File('${home.path}/settings.json');
    if (!settings.existsSync()) {
      final s = await rootBundle.loadString('assets/engine/settings.json');
      await settings.writeAsString(s, flush: true);
      return;
    }
    // ISSUE-074/A2 一次性迁移：老设备里的旧出厂对（deepseek/deepseek-v4-flash）
    // 逐字清除，使「不设默认模型」对新老装机一致；用户改过的值一律不动。
    // 解析失败（手改坏 JSON）则跳过，不碰文件。
    try {
      final cur = jsonDecode(await settings.readAsString());
      if (cur is Map<String, dynamic> && isLegacyFactoryDefault(cur)) {
        cur.remove('defaultProvider');
        cur.remove('defaultModel');
        await settings.writeAsString(jsonEncode(cur), flush: true);
      }
    } catch (_) {}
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
