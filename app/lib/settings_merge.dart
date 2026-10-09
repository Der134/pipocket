/// settings.json 的纯函数（无 flutter 依赖，供纯 dart 逻辑测试直接 import，
/// 原因同 workspace_paths.dart / key_parse.dart）：
/// 嵌套键合并 `applyNested`（ISSUE-062）+ 旧出厂默认模型识别（ISSUE-074/A2）。
///
/// 行为约定（与 SettingsManager.setNested 一致）：
/// - value != null：写入 cur[parent][key]
/// - value == null：删除 cur[parent][key]；parent 子对象删空后连父键一起删除
/// - cur[parent] 不是对象（历史脏数据/手改坏）时视为不存在，直接替换为对象，
///   而不是像旧实现那样 `as Map` 抛 TypeError（会导致 UI 静默丢保存）。
library;

/// 把嵌套键应用到 settings 的内存表示并返回同一 Map（原地修改，便于设屏调用）。
Map<String, dynamic> applyNested(
    Map<String, dynamic> cur, String parent, String key, dynamic value) {
  final prev = cur[parent];
  final obj =
      prev is Map ? Map<String, dynamic>.from(prev) : <String, dynamic>{};
  if (value == null) {
    obj.remove(key);
  } else {
    obj[key] = value;
  }
  if (obj.isEmpty) {
    cur.remove(parent);
  } else {
    cur[parent] = obj;
  }
  return cur;
}

/// ISSUE-074/A2：旧出厂 settings.json 写死的默认模型对。
/// `deepseek-v4-flash` 在官方 deepseek 目录中不存在（ISSUE-074 F5），
/// 用户 2026-10-06 拍板「不设默认模型，留空」。
const legacyFactoryDefaultProvider = 'deepseek';
const legacyFactoryDefaultModel = 'deepseek-v4-flash';

/// 判断 settings 里的默认模型是否仍是**用户未改过的旧出厂对**。
/// 只有两键逐字命中才算——用户改过 provider/model 的任一键则返回 false，
/// 调用方（`EngineSetup._ensurePiHome`）据此只清出厂值、绝不动用户值。
bool isLegacyFactoryDefault(Map<String, dynamic> cur) =>
    cur['defaultProvider'] == legacyFactoryDefaultProvider &&
    cur['defaultModel'] == legacyFactoryDefaultModel;

// ---------- ISSUE-081 / F1：`defaultTools` 工具开关（纯函数） ----------

/// 原生工具（App 既有 8 项；pi 1.0.4 侧 `DEFAULT_TOOL_NAMES` 只有 read/bash/edit/write，
/// App 另含 powershell，且显式列全 8 项 ⇒ 走「plain 列表替换」分支）。
const List<String> kNativeToolNames = [
  'read',
  'bash',
  'powershell',
  'edit',
  'write',
  'grep',
  'find',
  'ls',
];

/// pi 1.0.4 的**内置扩展工具**：注册但不默认激活（`dist/extensions/codemode/index.js:5-7`）。
/// 开启方式 = 把名字放进 `settings.json` 的 `defaultTools`（App 不传 `--tools`）。
/// **默认关闭**（用户 2026-10-09 拍板 (a)：接受其工具说明占用的 prompt token，但只在用户手动开启后产生）。
const List<String> kExtensionToolNames = ['codemode', 'tool_search'];

/// 设置页展示的全量工具清单（原生在前、扩展在后，顺序稳定便于比对）。
const List<String> kAllToolNames = [...kNativeToolNames, ...kExtensionToolNames];

/// `defaultTools` 缺省时默认开启的工具（与改动前的硬编码 `defaults` 逐字一致）。
const List<String> kDefaultEnabledToolNames = [
  'read',
  'bash',
  'powershell',
  'edit',
  'write',
];

/// `defaultTools`（settings.json 原始值）→ 每工具开关态。
/// 键缺失/类型不对 ⇒ 回落 [kDefaultEnabledToolNames]（扩展工具因此默认关）。
Map<String, bool> toolStatesFrom(Object? defaultTools) {
  final list = defaultTools is List
      ? defaultTools.map((e) => e.toString()).toList()
      : null;
  return {
    for (final t in kAllToolNames)
      t: list?.contains(t) ?? kDefaultEnabledToolNames.contains(t),
  };
}

/// 切换单个工具，返回要写回 `defaultTools` 的**完整列表**（整体重写语义，与改动前一致）。
/// 未知条目（用户手写的 `+name`/`-name` 或其他工具名）**原样保留**，不静默丢弃。
List<String> toggleTool(List<String>? current, String tool, bool on) {
  final list = [...(current ?? kDefaultEnabledToolNames)];
  if (on) {
    if (!list.contains(tool)) list.add(tool);
  } else {
    list.removeWhere((e) => e == tool);
  }
  return list;
}
