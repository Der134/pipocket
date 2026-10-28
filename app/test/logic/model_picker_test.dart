/// 模型选择器纯逻辑断言（`dart run test/logic/model_picker_test.dart`）。
///
/// 覆盖（3B + 2C-C1）：
/// ① 按 `type` 分类：chat（缺省/空白视为 chat）/ classifier / decision；
/// ② `NEW` 标记命中 pi 1.1.0 新增 id（含 `modelId` 兼容、非新增不误标）；
/// ③ 分组：只有 chat 组 `selectable=true`，非对话组带用途说明；
/// ④ 兜底：空列表、未知 type、缺字段/异形值不抛异常。
library;

import '../../lib/model_picker.dart';

int _pass = 0, _fail = 0;

void _check(bool ok, String what, [String extra = '']) {
  if (ok) {
    _pass++;
    print('  PASS  $what');
  } else {
    _fail++;
    print('  FAIL  $what ${extra.isEmpty ? '' : '→ $extra'}');
  }
}

Map<String, dynamic> _m(String id, {String? type, String? provider, String? name}) => {
      'id': id,
      'provider': ?provider,
      'type': ?type,
      'name': ?name,
    };

void main() {
  // ── ① type 分类 ──────────────────────────────────────────────────────
  _check(modelTypeOf(_m('a')) == 'chat', '① 缺 type ⇒ chat（pi getModelType 语义）');
  _check(modelTypeOf(_m('a', type: 'chat')) == 'chat', '① type=chat ⇒ chat');
  _check(modelTypeOf(_m('b', type: 'classifier')) == 'classifier', '① type=classifier ⇒ classifier');
  _check(modelTypeOf(_m('c', type: 'decision')) == 'decision', '① type=decision ⇒ decision');
  _check(modelTypeOf(_m('d', type: ' CLASSIFIER ')) == 'classifier', '① type 去空白/转小写');
  _check(modelTypeOf(_m('e', type: '')) == 'chat', '① 空串 type ⇒ chat');
  _check(isChatModel(_m('a')) && !isChatModel(_m('b', type: 'classifier')), '① 只有 chat 是对话模型');
  _check(!isChatModel(_m('c', type: 'decision')), '① decision 不是对话模型');
  _check(modelIdOf({'modelId': 'f'}) == 'f', '① 无 id 时兼容 modelId');
  _check(modelIdOf({'id': ' g '}) == 'g', '① id 去空白');

  // ── ② NEW 标记（pi 1.1.0 新增） ──────────────────────────────────────
  _check(isPi110NewModel(_m('claude-haiku-5-5', provider: 'anthropic')), '② claude-haiku-5-5 ⇒ NEW');
  _check(isPi110NewModel(_m('gpt-6-luna', provider: 'openai')), '② gpt-6-luna ⇒ NEW');
  _check(isPi110NewModel({'modelId': 'gpt-6-luna'}), '② modelId 写法同样命中');
  _check(!isPi110NewModel(_m('deepseek-flash')), '② 旧模型不误标 NEW');
  _check(!isPi110NewModel(_m('openai/gpt-6-luna', provider: 'openrouter')),
      '② 按 id 精确匹配（openrouter 前缀 id 不误标）');
  _check(pi110NewModelIds.length == 2, '② 新增集合只有 1.1.0 两项', '${pi110NewModelIds.length}');

  // ── ③ 分组与可选性 ──────────────────────────────────────────────────
  final groups = groupModels([
    _m('deepseek-flash', provider: 'deepseek'),
    _m('gpt-6-luna', type: 'classifier', provider: 'openai'),
    _m('claude-haiku-5-5', provider: 'anthropic'),
    _m('judge-x', type: 'decision', provider: 'acme'),
  ]);
  _check(groups.length == 2, '③ 恒定两组', '${groups.length}');
  _check(groups[0].title == chatGroupTitle && chatGroupTitle == '对话模型', '③ 第一组标题 = 对话模型');
  _check(groups[1].title == nonChatGroupTitle && nonChatGroupTitle == '分类器 · 决策模型',
      '③ 第二组标题 = 分类器 · 决策模型');
  _check(groups[0].selectable && !groups[1].selectable, '③ 只有 chat 组 selectable=true');
  _check(groups[0].rows.length == 2 && groups[1].rows.length == 2, '③ 条目按 type 分流',
      '${groups[0].rows.length}/${groups[1].rows.length}');
  _check(groups[0].rows.every((r) => r.selectable && r.type == 'chat'), '③ chat 组每行可选');
  _check(groups[1].rows.every((r) => !r.selectable), '③ 分类器/决策行不可选');
  _check(groups[1].rows.any((r) => r.type == 'classifier') && groups[1].rows.any((r) => r.type == 'decision'),
      '③ 非对话组含 classifier 与 decision');
  _check(groups[1].note == nonChatModelNote && groups[0].note == null, '③ 非对话组带用途说明');
  _check(nonChatModelNote.contains('models.classify()') && nonChatModelNote.contains('不能设为默认对话模型'),
      '③ 说明文案点明 classify / 不可设为默认');
  _check(groups[0].rows.map((r) => modelIdOf(r.model)).join(',') == 'deepseek-flash,claude-haiku-5-5',
      '③ 组内保持输入顺序');
  _check(groups[0].rows[1].isNew && !groups[0].rows[0].isNew, '③ NEW 只落在 1.1.0 新增行');
  _check(groups[1].rows[0].isNew, '③ 分类器 gpt-6-luna 也带 NEW');

  // ── ④ 兜底：空/异形输入不抛异常 ──────────────────────────────────────
  var threw = false;
  var empty = <ModelGroup>[];
  try {
    empty = groupModels(const []);
  } catch (_) {
    threw = true;
  }
  _check(!threw && empty.length == 2, '④ 空列表 ⇒ 两组空壳、不抛异常');
  _check(empty.length == 2 && empty[0].rows.isEmpty && empty[1].rows.isEmpty, '④ 空列表两组都没行');
  _check(groupModels(const [<String, dynamic>{}])[0].rows.length == 1, '④ 空表条目按 chat 兜底');
  try {
    final odd = groupModels([
      {'id': 'img', 'type': 'image'},
      {'id': 'weird', 'type': 'SOMETHING_NEW'},
      {'id': 'num', 'type': 99},
      {'noId': true},
    ]);
    _check(odd[0].rows.every((r) => r.type == 'chat') && odd[1].rows.length == 3,
        '④ 未知 type 全落非对话组、不抛异常', '${odd[0].rows.length}/${odd[1].rows.length}');
    _check(odd[1].rows.every((r) => !r.selectable), '④ 未知 type 一律不可选（保守）');
  } catch (e) {
    _check(false, '④ 未知 type 兜底不抛异常', '$e');
  }

  // ── ⑤ 搜索：OpenRouter 按 key 列表可能上百条 ───────────────────────
  final pool = [
    _m('anthropic/claude-sonnet-4.5', provider: 'openrouter', name: 'Claude Sonnet 4.5'),
    _m('openai/gpt-6', provider: 'openrouter', name: 'GPT-6'),
    _m('deepseek-flash', provider: 'deepseek', name: 'DeepSeek Flash'),
  ];
  _check(filterModels(pool, '').length == 3, '⑤ 空查询 ⇒ 全部');
  _check(filterModels(pool, '   ').length == 3, '⑤ 纯空白 ⇒ 全部');
  _check(filterModels(pool, 'claude').single['id'] == 'anthropic/claude-sonnet-4.5',
      '⑤ 按 id 命中');
  _check(filterModels(pool, 'openrouter').length == 2, '⑤ 按 provider 命中');
  _check(filterModels(pool, 'gpt 6').single['id'] == 'openai/gpt-6', '⑤ 空格分词 AND');
  _check(filterModels(pool, 'OPENROUTER deepseek').isEmpty, '⑤ 多词 AND 不命中');
  _check(filterModels(pool, 'nope').isEmpty, '⑤ 无匹配 ⇒ 空');
  _check(modelMatchesQuery(pool[0], '  '), '⑤ 纯空白查询匹配');
  _check(filterModels(pool, 'deepseek').single['id'] == 'deepseek-flash', '⑤ 保持输入顺序');

  print('model_picker_test: $_pass 通过 / $_fail 失败');
  if (_fail > 0) throw StateError('model_picker_test 有 $_fail 条断言失败');
}
