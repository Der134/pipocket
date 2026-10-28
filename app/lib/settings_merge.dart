/// settings.json 的纯函数（无 flutter 依赖，供纯 dart 逻辑测试直接 import，
/// 原因同 workspace_paths.dart / key_parse.dart）：
/// 嵌套键合并 `applyNested`（ISSUE-062）+ 旧出厂默认模型识别（ISSUE-074/A2）
/// + `defaultTools` 工具开关（ISSUE-081/F1；4B 起写回**纯 `+name`/`-name` 增量**）。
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

/// pi 1.3.0 的启动默认工具（`dist/core/settings-manager.js:35` `DEFAULT_TOOL_NAMES`，与 1.1.0 相同）——
/// 纯 `+name`/`-name` 增量列表的**基线**（[resolveDefaultTools] 用）。
const List<String> kPiDefaultToolNames = ['read', 'bash', 'edit', 'write'];

/// 条目是否为 `+name`/`-name` 增量（pi 1.1.0 `isToolModifier`，`settings-manager.js:37-39`）。
bool isToolModifier(String entry) => entry.startsWith('+') || entry.startsWith('-');

/// `defaultTools`（settings.json 原始值）→ **生效工具名集合**，照抄 pi 1.1.0
/// `resolveDefaultTools`（`settings-manager.js:90-93`）：
/// ① 含 plain 名 ⇒ 用 plain 名**替换**基线（1.0.4 起的既有语义）；
/// ② 纯 `+/-` 增量 ⇒ 基线 = [kPiDefaultToolNames]，再按列表顺序增删。
/// ⚠️ pi 侧禁止 plain 与 `+/-` 混用（`getToolListError`，`settings-manager.js:45-55`）⇒ 混合时按替换处理。
Set<String> resolveDefaultTools(Object? defaultTools) {
  final entries =
      defaultTools is List ? defaultTools.map((e) => e.toString()).toList() : const <String>[];
  final plain = entries.where((e) => !isToolModifier(e)).toList();
  final out = <String>[...(plain.isNotEmpty ? plain : kPiDefaultToolNames)];
  for (final e in entries.where(isToolModifier)) {
    final name = e.substring(1);
    if (name.isEmpty) continue;
    if (e.startsWith('+')) {
      if (!out.contains(name)) out.add(name);
    } else {
      out.remove(name);
    }
  }
  return out.toSet();
}

/// 当前**生效**工具集 → 纯 `+name`/`-name` 增量列表（基线 = [kPiDefaultToolNames]）。
///
/// 默认开而现在关 ⇒ `-name`；默认关而现在开 ⇒ `+name`；与基线一致 ⇒ 不出条目
/// （空列表 = pi 的启动默认工具，见 `settings-manager.js:92`）。
/// 顺序稳定可预测：先按基线顺序列 `-name`，再按 [kAllToolNames] 顺序列 `+name`。
/// 只覆盖 App 清单内的十项 ⇒ 增量不会误伤用户手写在 `defaultTools` 里的其它条目
/// （`toggleTool` 对这些条目原样保留）。
List<String> toolDeltaFrom(Iterable<String> enabled) {
  final on = enabled.toSet();
  return [
    for (final t in kPiDefaultToolNames)
      if (!on.contains(t)) '-$t',
    for (final t in kAllToolNames)
      if (on.contains(t) && !kPiDefaultToolNames.contains(t)) '+$t',
  ];
}

/// `defaultTools`（settings.json 原始值）→ 每工具开关态。
/// 键缺失/类型不对 ⇒ 回落 [kDefaultEnabledToolNames]（扩展工具因此默认关）；
/// 纯 `+/-` 增量（pi 1.1.0 新语义）⇒ 走 [resolveDefaultTools] 解析；
/// ⚠️ 混合列表（plain + `+/-`）按「plain 替换」处理——pi 的 `mergeDefaultTools`
/// 只在**两侧都是纯增量**时追加，否则整体替换（`settings-manager.js:78-85`）。
Map<String, bool> toolStatesFrom(Object? defaultTools) {
  final list = defaultTools is List
      ? defaultTools.map((e) => e.toString()).toList()
      : null;
  if (list != null && list.any(isToolModifier)) {
    final eff = resolveDefaultTools(defaultTools);
    return {for (final t in kAllToolNames) t: eff.contains(t)};
  }
  return {
    for (final t in kAllToolNames)
      t: list?.contains(t) ?? kDefaultEnabledToolNames.contains(t),
  };
}

/// 切换单个工具，返回要写回 `defaultTools` 的**纯 `+name`/`-name` 增量列表**
/// （规范形式：幂等，重复同一调用逐字相同）。
///
/// 4B（用户拍板）：写回**只写差异**（默认开而现在关 ⇒ `-name`，默认关而现在开 ⇒ `+name`，
/// 基线 = [kPiDefaultToolNames]）⇒ pi 将来新增的默认工具**不会被 App 的旧全量列表挡住**。
/// - `current` 已是纯增量 ⇒ 只重算该工具的修饰项，其余增量原样保留；
/// - `current` 是 plain（老配置）⇒ 先把 plain 当**完整启用集**、`null` 当
///   [kDefaultEnabledToolNames] 算出「当前生效集」，据此整体转成增量再应用本次开关；
/// - 输出永不含 plain 名（pi `getToolListError` 禁止 plain 与 `+/-` 混用，`settings-manager.js:45-55`）。
///
/// 转换**保留当前生效集**：不在 pi 默认工具里的已启用项（如 `powershell` / `grep`）
/// 必须显式写成 `+name`，否则关掉一个基线条目后它们会随基线一起消失
/// （[resolveDefaultTools] 的纯增量分支以 `DEFAULT_TOOL_NAMES` 起算，
/// `settings-manager.js:35,90-93`）—— 即迁移**不静默关工具**。
/// 输出对同一生效集唯一（幂等 + 无重复条目，见 `tool_delta_test.dart` ②）；
/// 清单外的条目（`+custom` 等）在生效集仍含该工具时原样保留，其余（与生效集矛盾或已冗余的）
/// 一并清洗掉，避免列表随反复拨开关无限膨胀。
/// ⚠️ `current` 里只要有一个 plain 名（pi 判非法的混用列表），整表按 plain 语义重算 ⇒
/// 同一表里的 `+custom` / `-bash` 这类修饰项会被丢弃（该表本来就非法，不可表达的用户内容不保证保留）。
List<String> toggleTool(List<String>? current, String tool, bool on) {
  final stored = current ?? const <String>[];
  final plain = stored.where((e) => !isToolModifier(e)).toList();
  final effective = plain.isNotEmpty
      ? plain.toSet()
      : (current == null ? kDefaultEnabledToolNames.toSet() : resolveDefaultTools(stored));
  effective.remove(tool);
  if (on) effective.add(tool);
  // 规范形式：App 清单内的条目不保留（一律由 [toolDeltaFrom] 重算，否则会留下与生效集矛盾的
  // `-name`：上次写过 `-bash`，这次把 bash 开回来，`-bash` 必须消失）；
  // 清单外的条目（`+custom` 之类）在生效集仍含该工具时原样保留（迁移/开关都不丢用户内容）。
  final delta = <String>[
    ...toolDeltaFrom(effective),
    for (final e in stored)
      if (isToolModifier(e) &&
          !kAllToolNames.contains(e.substring(1)) &&
          effective.contains(e.substring(1)))
        e,
  ];
  return delta;
}