/// 默认模型持久化的纯逻辑断言（`dart run test/logic/model_default_test.dart`）。
///
/// 覆盖：补丁键名（必须与 pi `settings-manager.js` 一致）、标签拼装、缺项兜底。
library;

import '../../lib/model_default.dart';

int _pass = 0, _fail = 0;

void _check(bool ok, String what, [String extra = '']) {
  if (ok) {
    _pass++;
    print('  PASS  $what');
  } else {
    _fail++;
    print('  FAIL  $what ${extra.isEmpty ? '' : ' → $extra'}');
  }
}

void main() {
  // ① 补丁键名：pi 读的是 defaultProvider / defaultModel（settings-manager.js:506-523）
  final p = defaultModelPatch('deepseek', 'deepseek-flash');
  _check(p.length == 2, '补丁只有两个键', '${p.length}');
  _check(p['defaultProvider'] == 'deepseek', 'defaultProvider 正确', '${p['defaultProvider']}');
  _check(p['defaultModel'] == 'deepseek-flash', 'defaultModel 正确', '${p['defaultModel']}');

  // ② 标签：provider/model
  _check(defaultModelLabel({'defaultProvider': 'deepseek', 'defaultModel': 'deepseek-flash'}) ==
      'deepseek/deepseek-flash', '标签 = provider/modelId');
  _check(defaultModelLabel({'defaultModel': 'x'}) == 'x', '只有模型时省略 provider');
  _check(defaultModelLabel({'defaultProvider': 'p'}) == '', '只有 provider ⇒ 空串');
  _check(defaultModelLabel(<String, dynamic>{}) == '', '空表 ⇒ 空串');
  _check(defaultModelLabel({'defaultProvider': ' p ', 'defaultModel': ' m '}) == 'p/m',
      '两侧空白被裁剪');

  // ③ 写回语义（浅层合并，模拟 SettingsManager.writeSettings）：不覆盖其它键
  final cur = <String, dynamic>{'thinking': 'high', 'autoCompaction': true};
  cur.addAll(defaultModelPatch('opencode-go', 'deepseek-v4-flash'));
  _check(cur['thinking'] == 'high' && cur['autoCompaction'] == true, '合并保留其它顶层键');
  _check(cur['defaultModel'] == 'deepseek-v4-flash', '合并写入默认模型');

  print('model_default_test: $_pass 通过 / $_fail 失败');
  if (_fail > 0) throw StateError('model_default_test 有 $_fail 条断言失败');
}
