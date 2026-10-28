/// 模型选择器的纯逻辑（3B：pi 1.1.0 新模型 `NEW` 标记；2C-C1：分类器/决策模型单列只读）。
///
/// **无 flutter 依赖** ⇒ 可被 `test/logic/model_picker_test.dart` 直接跑
/// （AGENTS.md §5.3：本机 flutter test 起不来，可断言的逻辑走纯 dart）。
///
/// 依据（pi 1.1.0，2026-10-11 本地 RPC 探针实测 + dist 回源）：
/// - `get_available_models` 每条含 `id`/`provider`/`name`/`type`；`type` 缺省语义 = chat
///   （pi-ai `dist/utils/model-operations.js:3` `getModelType(model) => model.type ?? "chat"`）。
/// - 该 RPC 只回 chat 条目（`Models.getAvailable` 走 `provider.getModels()`，内部按 chat 过滤）
///   ⇒ 分类器（`type:"classifier"`）**当前不会出现在列表里**；下面的非对话分组是**按 type 兜底**，
///   供 models.json/扩展登记或后续 pi 版本放开时正确渲染（渲染层语义见 chat_page._pickModel）。
library;

/// 非对话模型（classifier/decision）行的用途说明。
const nonChatModelNote = '这类模型用于 codemode 的 models.classify() / Decisions API 判断任务，'
    '不是对话模型，因此不能设为默认对话模型。';

/// 对话模型分组标题。
const chatGroupTitle = '对话模型';

/// 分类器 · 决策模型分组标题。
const nonChatGroupTitle = '分类器 · 决策模型';

/// pi 1.1.0 changelog 新增模型 id（`anthropic/claude-haiku-5-5`、`openai/gpt-6-luna`）。
const pi110NewModelIds = <String>{'claude-haiku-5-5', 'gpt-6-luna'};

/// 条目 id：RPC 实测字段为 `id`；兼容 `modelId`。缺失 ⇒ 空串（不抛异常）。
String modelIdOf(Map<String, dynamic> model) {
  final v = model['id'] ?? model['modelId'];
  return v == null ? '' : '$v'.trim();
}

/// 条目 type：缺失/空白按 `chat`（pi 语义）；其余小写原样返回
/// （`classifier` / `decision` / `image` / 未来未知值）。
String modelTypeOf(Map<String, dynamic> model) {
  final v = model['type'];
  final s = v == null ? '' : '$v'.trim().toLowerCase();
  return s.isEmpty ? 'chat' : s;
}

/// 是否 pi 1.1.0 新增（渲染成模型名右侧 `NEW` 胶囊）。
bool isPi110NewModel(Map<String, dynamic> model) =>
    pi110NewModelIds.contains(modelIdOf(model));

/// 搜索文本 = id + provider + name（大小写不敏感）。
String modelSearchText(Map<String, dynamic> model) =>
    '${modelIdOf(model)} ${model['provider'] ?? ''} ${model['name'] ?? ''}'
        .toLowerCase();

/// 多词 AND 匹配（空格分词）；空查询 = 全部命中。
bool modelMatchesQuery(Map<String, dynamic> model, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final hay = modelSearchText(model);
  return q.split(RegExp(r'\s+')).every(hay.contains);
}

/// 按搜索词过滤（保持输入顺序）。OpenRouter 按 key 返回的模型可能上百条，
/// 渲染层用它在同一分组结构里收窄。
List<Map<String, dynamic>> filterModels(
  List<Map<String, dynamic>> models,
  String query,
) =>
    models.where((m) => modelMatchesQuery(m, query)).toList();

/// 只有 chat 是对话模型：`set_model` 设的就是聊天模型，分类器/决策模型选进去会坏。
bool isChatModel(Map<String, dynamic> model) => modelTypeOf(model) == 'chat';

/// 选择器里的一行。
class ModelRow {
  const ModelRow({
    required this.model,
    required this.type,
    required this.isNew,
    required this.selectable,
  });

  /// RPC 原始条目（渲染 provider/id/name 直接用）。
  final Map<String, dynamic> model;

  /// [modelTypeOf] 的结果（`chat` / `classifier` / `decision` / 其它）。
  final String type;

  /// 是否带 `NEW` 胶囊。
  final bool isNew;

  /// 是否可选为对话模型（**只有 chat 为 true**）。
  final bool selectable;
}

/// 一个分区：标题 + 条目 + 是否可选（+ 非对话分区的用途说明）。
class ModelGroup {
  const ModelGroup({
    required this.title,
    required this.rows,
    required this.selectable,
    this.note,
  });

  final String title;
  final List<ModelRow> rows;
  final bool selectable;
  final String? note;
}

/// 按 `type` 分组：对话模型（可选）在前，分类器 · 决策模型（只读）在后。
///
/// 契约：**恒定返回两条**（组可能为空，画不画标题由渲染层决定）；组内保持输入顺序。
/// 空列表、未知 `type`、缺字段一律兜底为「chat」或「非对话组」，不抛异常。
List<ModelGroup> groupModels(List<Map<String, dynamic>> models) {
  final chat = <ModelRow>[];
  final nonChat = <ModelRow>[];
  for (final m in models) {
    final type = modelTypeOf(m);
    final row = ModelRow(
      model: m,
      type: type,
      isNew: isPi110NewModel(m),
      selectable: type == 'chat',
    );
    (row.selectable ? chat : nonChat).add(row);
  }
  return [
    ModelGroup(title: chatGroupTitle, rows: chat, selectable: true),
    ModelGroup(
      title: nonChatGroupTitle,
      rows: nonChat,
      selectable: false,
      note: nonChatModelNote,
    ),
  ];
}
