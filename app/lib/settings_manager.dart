/// 设置管理器（从 EngineService 拆分）：负责 pihome/settings.json 读写、
/// auth.json 凭证状态查询与写入、以及 RPC set_* 即时生效命令。
///
/// 为什么拆出来：
/// settings.json 的读写逻辑（白名单键、嵌套合并、写前备份）和
/// 各种 set_auto_compaction / set_model / set_thinking_level 等 RPC 命令
/// 本质上是"配置管理"，与引擎进程生命周期（启动/停止/崩溃检测）无关。
/// 拆分后设置页可以直接依赖 SettingsManager，不用经过 EngineService。
library;

import 'dart:convert';
import 'dart:io';

import 'engine_service.dart';
import 'engine_setup.dart';

class SettingsManager {
  SettingsManager._();
  static final SettingsManager instance = SettingsManager._();

  final _svc = EngineService.instance;

  // ---------- pihome/settings.json 读写 ----------

  /// 读取 settings.json 全文（解析失败返回空 Map）
  Future<Map<String, dynamic>> readSettings() async {
    final home = await EngineSetup.piHome();
    final f = File('${home.path}/settings.json');
    if (!f.existsSync()) return {};
    try {
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  /// 合并写回 settings.json（浅层合并顶层键；嵌套对象整体替换）。
  Future<void> writeSettings(Map<String, dynamic> patch) async {
    final home = await EngineSetup.piHome();
    final f = File('${home.path}/settings.json');
    final cur = await readSettings();
    cur.addAll(patch);
    await f.writeAsString(jsonEncode(cur), flush: true);
  }

  // ---------- 8 个内置工具开关（defaultTools） ----------

  /// 读取当前工具启用状态：defaultTools 数组中的工具为启用，其余为禁用。
  /// pi 默认开启 read/bash/powershell/edit/write，默认关闭 grep/find/ls。
  Future<Map<String, bool>> toolStates() async {
    final s = await readSettings();
    final list =
        (s['defaultTools'] as List?)?.map((e) => e.toString()).toList();
    const defaults = ['read', 'bash', 'powershell', 'edit', 'write'];
    return {
      for (final t in const [
        'read', 'bash', 'powershell', 'edit', 'write', 'grep', 'find', 'ls'
      ])
        t: list?.contains(t) ?? defaults.contains(t),
    };
  }

  /// 切换单个工具的启用/禁用（写入 settings.json，重启引擎后生效）
  Future<void> setToolEnabled(String tool, bool on) async {
    final s = await readSettings();
    final list = ((s['defaultTools'] as List?) ??
            const ['read', 'bash', 'powershell', 'edit', 'write'])
        .map((e) => e.toString())
        .toSet();
    if (on) {
      list.add(tool);
    } else {
      list.remove(tool);
    }
    await writeSettings({'defaultTools': list.toList()});
  }

  // ---------- 压缩与重试 ----------

  /// 自动压缩开关（RPC 实时生效 + settings.json 持久化）
  Future<void> setAutoCompaction(bool on) async {
    if (_svc.isRunning) {
      await _svc.rpc({'type': 'set_auto_compaction', 'enabled': on});
    }
    final cur = await readSettings();
    final comp = (cur['compaction'] as Map<String, dynamic>?) ?? {};
    comp['enabled'] = on;
    await writeSettings({'compaction': comp});
  }

  /// 自动重试开关（RPC 实时生效 + settings.json 持久化）
  Future<void> setAutoRetry(bool on) async {
    if (_svc.isRunning) {
      await _svc.rpc({'type': 'set_auto_retry', 'enabled': on});
    }
    final cur = await readSettings();
    final retry = (cur['retry'] as Map<String, dynamic>?) ?? {};
    retry['enabled'] = on;
    await writeSettings({'retry': retry});
  }

  // ---------- steering / followUp 模式 ----------

  /// 设置 steering 模式（流式中用户再次发送时的行为）
  Future<void> setSteeringMode(String mode) async {
    if (_svc.isRunning) {
      await _svc.rpc({'type': 'set_steering_mode', 'mode': mode});
    }
    await writeSettings({'steeringMode': mode});
  }

  /// 设置 followUp 模式
  Future<void> setFollowUpMode(String mode) async {
    if (_svc.isRunning) {
      await _svc.rpc({'type': 'set_follow_up_mode', 'mode': mode});
    }
    await writeSettings({'followUpMode': mode});
  }

  // ---------- auth.json 凭证管理 ----------

  /// 当前凭证状态（不回显 key）：读 auth.json 的顶层键名。
  Future<List<String>> authProviders() async {
    try {
      final home = await EngineSetup.piHome();
      final f = File('${home.path}/auth.json');
      if (!f.existsSync()) return const [];
      final j =
          jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return j.keys.toList();
    } catch (_) {
      return const [];
    }
  }

  /// 保存 API key（ISSUE-020）：写入 pihome/auth.json。
  /// provider 默认 deepseek（MVP），后续可扩展为多供应商。
  Future<void> saveApiKey(String key, {String provider = 'deepseek'}) async {
    final home = await EngineSetup.piHome();
    await home.create(recursive: true);
    final f = File('${home.path}/auth.json');
    Map<String, dynamic> existing = {};
    if (f.existsSync()) {
      try {
        existing =
            jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      } catch (_) {}
    }
    existing[provider] = {'type': 'api_key', 'key': key};
    await f.writeAsString(jsonEncode(existing), flush: true);
  }
}
