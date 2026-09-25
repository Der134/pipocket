/// settings.json 嵌套键合并的纯函数（ISSUE-062）——无 flutter 依赖，
/// 供纯 dart 逻辑测试直接 import（原因同 workspace_paths.dart / key_parse.dart）。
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
