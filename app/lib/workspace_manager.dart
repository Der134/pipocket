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
/// 3. 共享存储权限桥（MethodChannel `pipocket/storage`）
///
/// "切换"这个编排动作放在 [SessionManager.enterWorkspace]（它本来就有 RPC 通道）。
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine_setup.dart';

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
  WorkspaceManager._();
  static final WorkspaceManager instance = WorkspaceManager._();

  static const _kCurrent = 'workspace.current';
  static const _kRecent = 'workspace.recent';
  static const _recentMax = 8;

  static const _channel = MethodChannel('pipocket/storage');

  /// 共享存储根（/storage/emulated/0）。拿不到时退化为私有目录。
  Future<String> sharedRoot() async {
    try {
      final r = await _channel.invokeMethod<String>('sharedStorageRoot');
      if (r != null && r.isNotEmpty) return r;
    } catch (_) {}
    return (await EngineSetup.supportDir()).path;
  }

  /// App 专属外部目录（`/sdcard/Android/data/<pkg>/files`）。
  /// **不需要任何权限**，所以它是「还没授权时的默认工作区」。
  Future<String> appExternalDir() async {
    try {
      final r = await _channel.invokeMethod<String>('appExternalFilesDir');
      if (r != null && r.isNotEmpty) return r;
    } catch (_) {}
    return (await EngineSetup.supportDir()).path;
  }

  /// 「所有文件访问」权限是否已授予。
  Future<bool> hasAllFilesAccess() async {
    try {
      return await _channel.invokeMethod<bool>('hasAllFilesAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 跳系统设置里的「所有文件访问」授权页。
  Future<bool> openAllFilesAccessSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAllFilesAccessSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  // ── 路径计算（纯函数，便于离线验证）────────────────────────────────

  /// 复刻 pi 的 `getDefaultSessionDirPath`：
  /// `<agentDir>/sessions/--<cwd 去掉开头 /、把 / : \ 换成 ->--`
  ///
  /// 必须与 pi 一致，否则种出来的 session 文件会落在 pi 找不到的目录里
  /// —— 那样切过去之后"新会话写在哪"就跟"会话列表扫哪"对不上了。
  static String sessionSlug(String cwd) {
    final stripped = cwd.replaceFirst(RegExp(r'^[/\\]'), '');
    return '--${stripped.replaceAll(RegExp(r'[/\\:]'), '-')}--';
  }

  /// 某个 cwd 对应的 sessions 子目录（绝对路径）。
  Future<Directory> sessionDirFor(String cwd) async {
    final home = await EngineSetup.piHome();
    return Directory('${home.path}/sessions/${sessionSlug(cwd)}');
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
          '；/sdcard 下的目录需要开启「所有文件访问」权限';
    }
    // 试写：agent 要在工作目录里建文件/改文件，只读目录等于不可用
    final probe = File('$p/.pipocket-write-probe');
    try {
      probe.writeAsStringSync('probe', flush: true);
      probe.deleteSync();
    } on FileSystemException catch (e) {
      return '目录不可写（${e.osError?.message ?? e.message}）；'
          '工作区需要可写，请换一个目录';
    }
    return null; // null = 通过
  }

  /// 造一个「空 session」文件的字节内容 + 文件名。
  ///
  /// 只有头行就够：pi 的 `SessionManager.open` 只读头行拿 cwd，
  /// 空会话切过去之后再 `new_session` 就会落在新目录的 sessions 里。
  /// 版本号必须等于 pi 的 `CURRENT_SESSION_VERSION`（0.85.1 = 3）。
  static ({String name, String body}) craftSession({required String cwd}) {
    final now = DateTime.now().toUtc();
    final iso = now.toIso8601String();
    final id = _uuidv7(now);
    final stamp = iso.replaceAll(RegExp(r'[:.]'), '-');
    return (
      name: '${stamp}_$id.jsonl',
      body: '{"type":"session","version":3,"id":"$id",'
          '"timestamp":"$iso","cwd":${_jsonString(cwd)}}',
    );
  }

  /// 在目标 cwd 对应的 sessions 目录里写一个空 session，返回其绝对路径。
  Future<String> seedSession(String cwd) async {
    final dir = await sessionDirFor(cwd);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final crafted = craftSession(cwd: cwd);
    final f = File('${dir.path}/${crafted.name}');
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
    await sp.setString(_kCurrent, path);
    final list = (sp.getStringList(_kRecent) ?? const <String>[])
        .where((e) => e != path)
        .toList()
      ..insert(0, path);
    await sp.setStringList(_kRecent, list.take(_recentMax).toList());
  }

  Future<List<String>> recentPaths() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getStringList(_kRecent) ?? const <String>[];
  }

  /// 首次运行时的默认工作区：优先 App 专属外部目录（文件管理器可见、无需权限）。
  Future<String> defaultPath() async {
    final p = await appExternalDir();
    Directory(p).createSync(recursive: true);
    return p;
  }

  // ── 小工具 ─────────────────────────────────────────────────────────

  static String _jsonString(String s) {
    final esc = s
        .replaceAll(r'\', r'\\')
        .replaceAll('"', r'\"')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', r'\r')
        .replaceAll('\t', r'\t');
    return '"$esc"';
  }

  /// uuidv7 形状（48bit 毫秒时间戳 + 版本/variant 位）。
  /// pi 只用正则 `^[A-Za-z0-9](?:[A-Za-z0-9._-]*[A-Za-z0-9])?$` 校验，
  /// 但排序按时间戳，所以保持 v7 前缀更稳妥。
  static String _uuidv7(DateTime t) {
    final ms = t.millisecondsSinceEpoch.toRadixString(16).padLeft(12, '0');
    final rnd = Random();
    String hex(int n) =>
        List.generate(n, (_) => rnd.nextInt(16).toRadixString(16)).join();
    return '${ms.substring(0, 8)}-${ms.substring(8, 12)}-7${hex(3)}'
        '-8${hex(3)}-${hex(12)}';
  }
}
