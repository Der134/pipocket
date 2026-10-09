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
import 'mcp_config.dart';
import 'settings_merge.dart';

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

  // ---------- 通用键值读写（ISSUE-013 设置页） ----------

  /// 读单个顶层键（不存在返回 null）。
  Future<dynamic> getValue(String key) async => (await readSettings())[key];

  /// 写顶层键；value 为 null 时删除该键（恢复 pi 默认）。
  Future<void> setValue(String key, dynamic value) async {
    final cur = await readSettings();
    if (value == null) {
      cur.remove(key);
    } else {
      cur[key] = value;
    }
    final home = await EngineSetup.piHome();
    final f = File('${home.path}/settings.json');
    await f.writeAsString(jsonEncode(cur), flush: true);
  }

  /// 写嵌套键（如 compaction.reserveTokens）；value 为 null 时删除该子键。
  /// 合并逻辑抽到 `settings_merge.dart`（纯函数，ISSUE-062 离线单测覆盖）。
  Future<void> setNested(String parent, String key, dynamic value) async {
    final cur = applyNested(await readSettings(), parent, key, value);
    final home = await EngineSetup.piHome();
    final f = File('${home.path}/settings.json');
    await f.writeAsString(jsonEncode(cur), flush: true);
  }

  // ---------- 引擎启动参数（ISSUE-013：PRD §5 的〔启动参数〕类） ----------
  //
  // pi 的 --offline / --no-context-files / --name 与 PI_* 环境变量
  // 只能随进程启动注入。App 侧把用户选择存到 supportDir/engine_args.json：
  //   { "args": ["--offline", ...], "namedArgs": {"--name": "xxx"},
  //     "env": {"PI_SKIP_VERSION_CHECK": "1"} }
  // EngineService.start() 每次启动时读取并拼进 Process.start。

  Future<File> _engineArgsFile() async {
    final support = await EngineSetup.supportDir();
    return File('${support.path}/engine_args.json');
  }

  Future<Map<String, dynamic>> engineArgs() async {
    try {
      final f = await _engineArgsFile();
      if (!f.existsSync()) return {};
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeEngineArgs(Map<String, dynamic> j) async {
    final f = await _engineArgsFile();
    await f.writeAsString(jsonEncode(j), flush: true);
  }

  /// ISSUE-061 / B15：**compact 诊断帧**开关（`engine_args.json` 的**自定义键** `diagCompactFrames`）。
  ///
  /// 为什么需要 UI：逐帧时间差（「请求已发出」→「收到响应帧」）只在开启后落引擎日志
  /// （`EngineService._diagFrames = extra['diagCompactFrames'] == true`，`engine_service.dart:268`；
  /// 帧格式见 `engine_log.dart` 的 `diagFrameLine`，落盘前已脱敏）。
  /// 此前只能手改 App 私有目录里的 `engine_args.json` ⇒ 普通用户在 App 里**无法开启** ⇒ 卡住 A3（ISSUE-061）。
  /// **重启引擎生效**（与其它启动参数一致）。
  Future<void> setDiagCompactFrames(bool on) async {
    final j = await engineArgs();
    if (on) {
      j['diagCompactFrames'] = true;
    } else {
      j.remove('diagCompactFrames');
    }
    await _writeEngineArgs(j);
  }

  Future<bool> diagCompactFrames() async {
    final j = await engineArgs();
    return j['diagCompactFrames'] == true;
  }

  /// 开关型启动参数（--offline / --no-context-files 等），重启引擎生效。
  Future<void> setEngineFlag(String flag, bool on) async {
    final j = await engineArgs();
    final args = ((j['args'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    if (on) {
      args.add(flag);
    } else {
      args.remove(flag);
    }
    j['args'] = args.toList();
    await _writeEngineArgs(j);
  }

  Future<bool> engineFlag(String flag) async {
    final j = await engineArgs();
    return ((j['args'] as List?) ?? const []).contains(flag);
  }

  /// 带值启动参数（如 --name 会话名初始）；value 为空时移除。
  Future<void> setEngineNamedArg(String name, String? value) async {
    final j = await engineArgs();
    final named =
        (j['namedArgs'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    if (value == null || value.trim().isEmpty) {
      named.remove(name);
    } else {
      named[name] = value.trim();
    }
    j['namedArgs'] = named;
    await _writeEngineArgs(j);
  }

  Future<String?> engineNamedArg(String name) async {
    final j = await engineArgs();
    return (j['namedArgs'] as Map<String, dynamic>?)?[name] as String?;
  }

  /// ISSUE-056（D12）：显式扩展文件路径列表 → 启动时拼成多组 `--extension <path>`。
  /// 与 namedArgs 分开存：同名多值 map 装不下。
  Future<List<String>> engineExtensions() async {
    final j = await engineArgs();
    return ((j['extensions'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .toList();
  }

  Future<void> setEngineExtensions(List<String> paths) async {
    final j = await engineArgs();
    final cleaned = paths.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleaned.isEmpty) {
      j.remove('extensions');
    } else {
      j['extensions'] = cleaned;
    }
    await _writeEngineArgs(j);
  }

  /// 启动环境变量（PI_SKIP_VERSION_CHECK 等）；value 为空时移除。
  Future<void> setEngineEnv(String key, String? value) async {
    final j = await engineArgs();
    final env = (j['env'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    if (value == null || value.isEmpty) {
      env.remove(key);
    } else {
      env[key] = value;
    }
    j['env'] = env;
    await _writeEngineArgs(j);
  }

  Future<String?> engineEnv(String key) async {
    final j = await engineArgs();
    return (j['env'] as Map<String, dynamic>?)?[key] as String?;
  }

  // ---------- 8 个内置工具开关（defaultTools） ----------

  /// 读取当前工具启用状态：defaultTools 数组中的工具为启用，其余为禁用。
  /// 工具开关态（settings.json 的 `defaultTools`）。
  /// 清单 = 8 个原生工具 + 2 个内置扩展工具（`codemode` / `tool_search`，**默认关**，见 settings_merge.dart）。
  Future<Map<String, bool>> toolStates() async {
    final s = await readSettings();
    return toolStatesFrom(s['defaultTools']);
  }

  /// 切换单个工具的启用/禁用（写入 settings.json，重启引擎后生效）
  Future<void> setToolEnabled(String tool, bool on) async {
    final s = await readSettings();
    final current = (s['defaultTools'] as List?)?.map((e) => e.toString()).toList();
    await writeSettings({'defaultTools': toggleTool(current, tool, on)});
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

  // ---------- MCP 服务器配置（pihome/mcp.json，ISSUE-082 F2） ----------
  //
  // 为什么**直读写文件**而不走 `pi mcp` CLI（实测证据 `_scratch/mcp-exposure-probe-2026-10-09/`）：
  // ① CLI **无** `--tool-exposure` 选项；② `pi mcp add <同名>` 会**整体替换**条目 ⇒ 改 exposure 走 CLI
  // 会丢 url/command/args/env/headers；③ `pi mcp list --json` 的 `toolExposure` 是**从已连接工具反推**的，
  // 读不回用户配置。只写**全局**文件；项目级 `.pi/mcp.json` 仍只读（D19 该部分不变，→ DECISIONS D23）。

  Future<File> _mcpFile() async {
    final home = await EngineSetup.piHome();
    return File('${home.path}/mcp.json');
  }

  /// 读全局 mcp.json 原文（不存在 / 读失败 ⇒ `{}`，调用方按空配置处理）。
  Future<String> readMcpText() async {
    try {
      final f = await _mcpFile();
      if (!f.existsSync()) return '{}';
      return await f.readAsString();
    } catch (_) {
      return '{}';
    }
  }

  /// 全局 mcp.json 的服务器配置视图（`服务器名 → 暴露配置`）。
  Future<Map<String, McpFileEntry>> mcpEntries() async => mcpFileEntries(await readMcpText());

  Future<void> _writeMcpText(String text) async {
    final home = await EngineSetup.piHome();
    await home.create(recursive: true);
    await (await _mcpFile()).writeAsString(text, flush: true);
  }

  /// 设置某服务器的 exposure（`null` = 回到 pi 默认）。非法值 / 服务器不存在 ⇒ 抛错且**不落盘**。
  Future<void> setMcpExposure(String server, String? exposure) async =>
      _writeMcpText(setMcpExposureIn(await readMcpText(), server, exposure));

  /// 设置 / 删除某服务器的单条工具级覆盖（`exposure == null` = 删除该条）。
  Future<void> setMcpToolExposure(String server, String pattern, String? exposure) async =>
      _writeMcpText(setMcpToolExposureIn(await readMcpText(), server, pattern, exposure));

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

  /// 已配置供应商 → 其 baseUrl 覆盖（无覆盖为 null）。
  /// 合并 auth.json 键名与 models.json 的 `providers.<id>.baseUrl`。
  Future<Map<String, String?>> configuredProviders() async {
    final ids = await authProviders();
    final models = await _readModelsJson();
    final result = <String, String?>{};
    for (final id in ids) {
      final p = (models['providers'] as Map<String, dynamic>?)?[id];
      result[id] =
          (p is Map<String, dynamic>) ? p['baseUrl'] as String? : null;
    }
    // models.json 里有覆盖但 auth.json 没凭证的（自定义/代理供应商）也列出
    (models['providers'] as Map<String, dynamic>?)?.forEach((id, v) {
      if (!result.containsKey(id) && v is Map<String, dynamic>) {
        result[id] = v['baseUrl'] as String?;
      }
    });
    return result;
  }

  Future<Map<String, dynamic>> _readModelsJson() async {
    try {
      final home = await EngineSetup.piHome();
      final f = File('${home.path}/models.json');
      if (!f.existsSync()) return {};
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeModelsJson(Map<String, dynamic> j) async {
    final home = await EngineSetup.piHome();
    await home.create(recursive: true);
    final f = File('${home.path}/models.json');
    await f.writeAsString(jsonEncode(j), flush: true);
  }

  /// 保存 API key（ISSUE-020）：写入 pihome/auth.json。
  /// provider 默认 deepseek（MVP），后续可扩展为多供应商。
  Future<void> saveApiKey(String key, {String provider = 'deepseek'}) async {
    await saveProviderCredential(provider, key);
  }

  /// 保存供应商凭证（phase-13 全供应商版）：
  /// - auth.json：`{provider: {type:'api_key', key, env: {...}?}}`
  /// - baseUrl 非空时写 models.json `providers.<provider>.baseUrl`
  ///   （同名覆盖内置供应商仅改路由，内置模型保留 —— pi 文档语义）；
  ///   baseUrl 为空则清除既有覆盖。
  Future<void> saveProviderCredential(String provider, String key,
      {String? baseUrl, Map<String, String> extraEnv = const {}}) async {
    final home = await EngineSetup.piHome();
    await home.create(recursive: true);
    // 1) auth.json
    final f = File('${home.path}/auth.json');
    Map<String, dynamic> existing = {};
    if (f.existsSync()) {
      try {
        existing =
            jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      } catch (_) {}
    }
    final entry = <String, dynamic>{'type': 'api_key', 'key': key};
    final env = Map<String, String>.from(extraEnv)
      ..removeWhere((k, v) => v.trim().isEmpty);
    if (env.isNotEmpty) entry['env'] = env;
    existing[provider] = entry;
    await f.writeAsString(jsonEncode(existing), flush: true);
    // 2) models.json 的 baseUrl 覆盖
    await _setProviderBaseUrl(provider, baseUrl);
  }

  /// 仅设置/清除某供应商的 baseUrl 覆盖（不动 key）。
  Future<void> _setProviderBaseUrl(String provider, String? baseUrl) async {
    final models = await _readModelsJson();
    final providers =
        (models['providers'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final url = baseUrl?.trim() ?? '';
    if (url.isEmpty) {
      final p = providers[provider];
      if (p is Map<String, dynamic>) {
        p.remove('baseUrl');
        if (p.isEmpty) providers.remove(provider);
      }
    } else {
      final p = (providers[provider] as Map<String, dynamic>?) ??
          <String, dynamic>{};
      p['baseUrl'] = url;
      providers[provider] = p;
    }
    if (providers.isEmpty) {
      models.remove('providers');
    } else {
      models['providers'] = providers;
    }
    await _writeModelsJson(models);
  }

  /// 删除供应商凭证：auth.json 条目 + models.json 覆盖一并清除。
  Future<void> deleteProviderCredential(String provider) async {
    final home = await EngineSetup.piHome();
    final f = File('${home.path}/auth.json');
    if (f.existsSync()) {
      try {
        final existing =
            jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        if (existing.remove(provider) != null) {
          await f.writeAsString(jsonEncode(existing), flush: true);
        }
      } catch (_) {}
    }
    await _setProviderBaseUrl(provider, null);
  }
}
