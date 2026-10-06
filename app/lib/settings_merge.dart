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
