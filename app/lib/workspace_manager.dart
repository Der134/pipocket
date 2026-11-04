/// 工作区管理器（ISSUE-029）：把「当前工作目录」变成用户可以切换的东西。
///
/// ## 为什么需要
///
/// pi 里「工作区」的等价物就是**工作目录（cwd）**—— 会话按 cwd 分组存储
/// （`<agentDir>/sessions/--<slug(cwd)>--/`），工具的相对路径基准也是它。
/// pi 没有 `/cd` 命令，也没有任何 RPC 能设 cwd；终端里的做法就是 `cd /path && pi`。
///
/// 但 pi 的 `switch_session` 会**采用目标 session 文件里记录的 cwd** 来重建 runtime
/// （源码：`SessionManager.open` 的 `cwd = cwdOverride ?? header.cwd ?? process.cwd()`）。
/// 所以「不重启引擎就换工作目录」是可以做到的：**种一个空 session 文件再切过去**
/// （实测见 `_scratch/probe-cd-switch.mjs` / ISSUE-029 第九节）。
///
/// ## 职责划分
///
/// 本类只做三件事，**不 import EngineService**，避免循环依赖：
/// 1. 持久化：当前工作区 + 最近使用列表（shared_preferences）
/// 2. 纯路径计算：目录校验、session 目录 slug、种 session 文件
/// 3. App 专属目录 / SAF 导入 / 另存为桥（MethodChannel `pipocket/storage` + `pipocket/picker`）
///
/// "切换"这个编排动作放在 [SessionManager.enterWorkspace]（它本来就有 RPC 通道）。
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine_setup.dart';
import 'safe_paths.dart';
import 'dart:math';
import 'workspace_paths.dart' as wp;

class Workspace {
  const Workspace(this.path, {this.recent = false});
  final String path;
  final bool recent;

  /// 只显示最后两段，避免长路径撑破 UI。
  String get short {
    final parts = path.split('/').where((e) => e.isNotEmpty).toList();
    if (parts.length <= 2) return path;
    return '…/${parts.sublist(parts.length - 2).join('/')}';
  }
}

class WorkspaceManager {
  WorkspaceManager();
  static final WorkspaceManager instance = WorkspaceManager();

  static const _kCurrent = 'workspace.current';
  static const _kRecent = 'workspace.recent';
  static const _kLegacy = 'workspace.legacy';
  static const _recentMax = 8;

  static const _channel = MethodChannel('pipocket/storage');

  /// A8 方案 B（2026-10-10）：SAF 目录导入走**已有的 picker 通道**（`pickFile` 同一条，
  /// 原生侧 `MainActivity` 用同一套 `pendingXxxResult` + `onActivityResult` 模式）。
  static const _picker = MethodChannel('pipocket/picker');

  /// A8 残余（2026-10-10）：导入进度回调（原生 `invokeMethod("importProgress", {copied})` 回推）。
  /// UI 侧设置该回调即显示进度；不设置则完全不影响既有行为。
  static void Function(int copied)? onImportProgress;

  static bool _progressHooked = false;

  /// 装上进度回推处理器（只装一次；幂等）。
  static void _ensureProgressHook() {
    if (_progressHooked) return;
    _progressHooked = true;
    _picker.setMethodCallHandler((call) async {
      if (call.method == 'importProgress') {
        final args = call.arguments;
        final n = args is Map ? args['copied'] : null;
        if (n is int) onImportProgress?.call(n);
      }
      return null;
    });
  }

  /// **SAF 选目录 → 原生递归拷贝进 App 专属目录**，返回可直接交给引擎的真实路径。
  ///
  /// 语义（必须向用户明示）：**一次性拷贝、不与源目录同步**；重复导入同一目录名＝整目录替换。
  /// 好处：**不需要「所有文件访问」**（只读 SAF 授权的内容 URI + 只写 App 专属外部目录）。
  /// 用户取消返回 null；导入失败向调用方报告，旧副本保留。
  Future<String?> importDirectoryViaSaf() async {
    try {
      _ensureProgressHook();
      final p = await _picker.invokeMethod<String>('pickDirectoryAndImport');
      if (p == null || p.isEmpty) return null;
      return p;
    } on PlatformException {
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> listImportRecovery() async {
    final rows = await _picker.invokeListMethod<dynamic>('listImportRecovery') ?? const <dynamic>[];
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<List<String>> retryImportRecovery() async =>
      await _picker.invokeListMethod<String>('retryImportRecovery') ?? const <String>[];

  Future<void> resolveImportRecovery(Map<String, dynamic> item, String action, {String? target}) async {
    await _picker.invokeMethod<bool>('resolveImportRecovery', {
      'name': item['name'], 'key': item['key'], 'action': action, 'target': target,
    });
  }

  /// App 专属外部目录（`/sdcard/Android/data/<pkg>/files`）。
  /// **不需要任何权限**（上架合规后的唯一工作区根）。
  Future<String> appExternalDir() async {
    try {
      final r = await _channel.invokeMethod<String>('appExternalFilesDir');
      if (r != null && r.isNotEmpty) return r;
    } catch (_) {}
    return (await EngineSetup.supportDir()).path;
  }

  /// 导出文件「另存为」：把 [sourcePath] 拷到用户通过系统界面选定的位置。
  ///
  /// 为什么要走原生：Android 11+ 的 App 专属目录在文件管理器里不易直达，
  /// `ACTION_CREATE_DOCUMENT` 让用户自己挑一个可访问的位置，原生只负责拷贝字节。
  /// 返回 false = 用户取消或拷贝失败（调用方保留源文件并如实提示）。
  Future<bool> saveFileViaSaf({
    required String sourcePath,
    required String suggestedName,
    required String mime,
  }) async {
    try {
      return await _picker.invokeMethod<bool>('saveFile', {
            'sourcePath': sourcePath,
            'suggestedName': suggestedName,
            'mime': mime,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  // ── 路径计算（纯函数，便于离线验证）────────────────────────────────

  /// 复刻 pi 的 `getDefaultSessionDirPath` 的 slug（ISSUE-033 起实现移至
  /// `workspace_paths.dart`，纯函数便于离线测试，本类只做委托）。
  static String sessionSlug(String cwd) => wp.sessionSlug(cwd);

  /// 某个 cwd 对应的 sessions 子目录（绝对路径）。
  Future<Directory> sessionsRoot() async =>
      Directory('${(await EngineSetup.piHome()).path}/sessions');

  Future<Directory> sessionDirFor(String cwd) async {
    final root = await sessionsRoot();
    return Directory(requireWithin(root.path, '${root.path}/${sessionSlug(cwd)}'));
  }

  /// 校验一个目录能否当工作区：存在 + 是目录 + **能读且能写**。
  ///
  /// 为什么要真读真写一次：
  /// - 分区存储下目录"存在"但读不到（`EACCES`/`EROFS`）很常见，
  ///   光看 `existsSync()` 会把用户带进坑里，等到引擎报错才发现；
  /// - **只读目录同样不能当工作区** —— 真机测试时发现 `/` 能通过"可读"检查，
  ///   于是一个 agent 根本写不进文件的工作区就被接受了。所以必须试写一个临时文件。
  Future<String?> validate(String path) async {
    final p = path.trim();
    if (p.isEmpty) return '路径为空';
    if (!p.startsWith('/')) return '请填写绝对路径（以 / 开头）';
    final d = Directory(p);
    if (!d.existsSync()) return '目录不存在';
    try {
      d.listSync().take(1).toList();
    } on FileSystemException catch (e) {
      return '目录不可读（${e.osError?.message ?? e.message}）'
          '；请用「导入系统目录」把该目录复制进 App 工作区';
    }
    // 试写：agent 要在工作目录里建文件/改文件，只读目录等于不可用
    final probe = File('$p/.pipocket-write-probe-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}');
    var created = false;
    try {
      probe.createSync(exclusive: true);
      created = true;
      probe.writeAsStringSync('probe', flush: true);
      probe.deleteSync();
    } on FileSystemException catch (e) {
      return '目录不可写（${e.osError?.message ?? e.message}）；'
          '工作区需要可写，请换一个目录';
    } finally {
      if (created && probe.existsSync()) probe.deleteSync();
    }
    return null; // null = 通过
  }

  /// 造一个「空 session」文件（实现见 workspace_paths.dart 的 craftSession）。
  static ({String name, String body}) craftSession({required String cwd}) =>
      wp.craftSession(cwd: cwd);

  /// 在目标 cwd 对应的 sessions 目录里写一个空 session，返回其绝对路径。
  Future<String> seedSession(String cwd) async {
    final dir = await sessionDirFor(cwd);
    final root = await sessionsRoot();
    requireWithin(root.path, dir.path);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final crafted = craftSession(cwd: cwd);
    requireFileName(crafted.name);
    final f = File(requireWithin(root.path, '${dir.path}/${crafted.name}'));
    f.createSync(exclusive: true);
    f.writeAsStringSync(crafted.body, flush: true);
    return f.path;
  }

  /// 该 cwd 下最近的 session 文件（没有则 null）。
  Future<String?> latestSessionFile(String cwd) async {
    final dir = await sessionDirFor(cwd);
    if (!dir.existsSync()) return null;
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.jsonl'))
        .toList()
      ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    return files.isEmpty ? null : files.first.path;
  }

  // ── 持久化 ─────────────────────────────────────────────────────────

  /// 当前工作区；未设置过则返回 null（调用方自行决定默认值）。
  Future<String?> currentPath() async {
    final sp = await SharedPreferences.getInstance();
    final v = sp.getString(_kCurrent);
    return (v == null || v.isEmpty) ? null : v;
  }

  Future<void> setCurrentPath(String path) async {
    final sp = await SharedPreferences.getInstance();
    final list = (sp.getStringList(_kRecent) ?? const <String>[])
        .where((e) => e != path)
        .toList()
      ..insert(0, path);
    try {
      if (!await sp.setStringList(_kRecent, list.take(_recentMax).toList())) {
        throw const FileSystemException('最近工作区保存失败');
      }
      if (!await sp.setString(_kCurrent, path)) {
        throw const FileSystemException('当前工作区保存失败');
      }
    } catch (_) {
      // The plugin updates its memory cache before the native write completes.
      await sp.reload();
      rethrow;
    }
  }

  Future<List<String>> recentPaths() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getStringList(_kRecent) ?? const <String>[];
  }

  /// 上架合规迁移（2026-10-20）：旧版本留下的、当前已不可用的工作区路径。
  /// 引擎页据此提示用户用「导入系统目录」把原目录重新拷进来。
  Future<String?> legacyPath() async {
    final sp = await SharedPreferences.getInstance();
    final v = sp.getString(_kLegacy);
    return (v == null || v.isEmpty) ? null : v;
  }

  Future<void> markLegacyPath(String path) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kLegacy, path);
  }

  Future<void> clearLegacyPath() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kLegacy);
  }

  /// 首次运行时的默认工作区：优先 App 专属外部目录（文件管理器可见、无需权限）。
  Future<String> defaultPath() async {
    final p = await appExternalDir();
    Directory(p).createSync(recursive: true);
    return p;
  }

  // ── 小工具 ─────────────────────────────────────────────────────────
  // jsonString / uuidv7 已移至 workspace_paths.dart（ISSUE-033，纯函数可测）。
}
