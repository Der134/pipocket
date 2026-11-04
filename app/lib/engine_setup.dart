/// 引擎资产安装（ISSUE-018）：把 APK 内的 pi.tgz（裁剪版 pi 运行集）
/// 解压到 App 私有目录，并准备 piHome（PI_CODING_AGENT_DIR）。
/// 全程纯 Dart（archive 包），不依赖设备外部工具。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'settings_merge.dart';
import 'engine_asset_transaction.dart';
import 'asset_quarantine.dart';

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
  static final _installer = EngineAssetTransaction();
  static const _piRequired = [
    'dist/bundle/cli.js', 'dist/core/agent-session.js',
    'dist/modes/rpc/rpc-mode.js', 'package.json',
    'node_modules/jiti/package.json',
  ];
  static const _npmRequired = [
    'bin/npm-cli.js', 'lib/cli.js', 'package.json',
  ];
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
  static Future<File> piCli() async {
    final support = await supportDir();
    await _installer.recoverBundle(support);
    final want = await manifestAssetVersion();
    final piVersion = await manifestPiVersion();
    if (want == null || piVersion == null ||
        !_installer.isBundleInstalled(support, want, piVersion, _piRequired, _npmRequired)) {
      throw StateError('引擎资产版本不匹配或不完整，请重新安装引擎资产');
    }
    return File('${support.path}/pi-apk/dist/bundle/cli.js');
  }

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

  static Future<String?> manifestPiVersion() async {
    try {
      final m = jsonDecode(await rootBundle.loadString('assets/engine/engine_manifest.json'))
          as Map<String, dynamic>;
      return m['piVersion'] as String;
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
    await _installer.recoverBundle(support);
    final marker = File('${support.path}/.engine-assets-active.json');
    final cli = File('${support.path}/pi-apk/dist/bundle/cli.js');
    final markerExists = marker.existsSync();
    final cliExists = cli.existsSync();
    final want = await manifestAssetVersion();
    final piVersion = await manifestPiVersion();
    final got = markerExists ? await markerAssetVersion(marker) : null;
    final versionMatch = want != null && piVersion != null && got != null && want == got &&
        _installer.isBundleInstalled(support, want, piVersion, _piRequired, _npmRequired);
    final needsUpdate = markerExists && !versionMatch;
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

  /// 解压 pi.tgz → staging，校验完成后替换 pi-apk/；失败保留旧目录。
  /// onProgress(已解压文件数)，-1 表示已安装跳过。
  static Future<void> extractPi({void Function(int)? onProgress, bool force = false}) async {
    final support = await supportDir();
    await _installer.recoverBundle(support);
    final want = await manifestAssetVersion();
    final piVersion = await manifestPiVersion();
    if (want == null || piVersion == null) throw StateError('引擎资产清单损坏，未替换旧资产');
    if (!force && _installer.isBundleInstalled(support, want, piVersion, _piRequired, _npmRequired)) {
      await _ensurePiHome();
      onProgress?.call(-1); // -1 = 已安装
      return;
    }
    await _ensurePiHome();
    final pi = await rootBundle.load(_tgzAsset);
    final npm = await rootBundle.load(_npmTgzAsset);
    await _installer.installBundle(support,
        piTgz: pi.buffer.asUint8List(), npmTgz: npm.buffer.asUint8List(),
        assetVersion: want, piVersion: piVersion,
        piRequired: _piRequired, npmRequired: _npmRequired,
        onPiProgress: onProgress);
  }

  static Future<int> resetEngineAssets({void Function(int)? onProgress}) async {
    await _installer.forceResetBundle(await supportDir());
    await extractPi(force: true, onProgress: onProgress);
    return retainLatestAssetQuarantine(await supportDir());
  }

  /// 启动前复核 pi/npm 组合标记；混合状态必须回引擎页整组重装。
  static Future<void> extractNpm() async {
    final support = await supportDir();
    await _installer.recoverBundle(support);
    final want = await manifestAssetVersion();
    final piVersion = await manifestPiVersion();
    if (want == null || piVersion == null ||
        !_installer.isBundleInstalled(support, want, piVersion, _piRequired, _npmRequired)) {
      throw StateError('pi/npm 资产组不完整，请在引擎页重新安装资产');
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
