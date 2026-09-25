// ISSUE-056 纯逻辑测试：extension_ui 桥（帧解析 / 应答 / 取消 / 状态语义）。
//
// 运行：dart run app/test/logic/extension_ui_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/extension_ui.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

Map<String, dynamic> frame(String method, [Map<String, dynamic> extra = const {}]) =>
    {'type': 'extension_ui_request', 'id': 'x-$method', 'method': method, ...extra};

void main() {
  // ── 9 种 method 全解析 ────────────────────────────────────────────
  final b = ExtensionUiBridge();
  final sel = b.handle(frame('select', {'title': 'T', 'options': ['A', 'B']}));
  check(sel is SelectRequest && sel.options.length == 2 && sel.needsReply, 'select 解析 + 需回执');
  check(b.handle(frame('confirm', {'message': 'M'})) is ConfirmRequest, 'confirm 解析');
  check(b.handle(frame('input', {'placeholder': 'p'})) is InputRequest, 'input 解析');
  check((b.handle(frame('editor', {'prefill': 'l1\nl2'})) as EditorRequest).prefill == 'l1\nl2',
      'editor 带 prefill');
  final n = b.handle(frame('notify', {'message': 'hi'})) as NotifyRequest;
  check(n.notifyType == 'info' && !n.needsReply, 'notify 缺省 info + 免回执');
  check(b.handle(frame('setStatus', {'statusKey': 'k1', 'statusText': 'v1'})) is SetStatusRequest,
      'setStatus 解析');
  check(b.handle(frame('setWidget', {'widgetLines': ['a', 'b']})) is SetWidgetRequest, 'setWidget 解析');
  check(b.handle(frame('setTitle', {'title': 'pi - p'})) is SetTitleRequest, 'setTitle 解析');
  check(b.handle(frame('set_editor_text', {'text': 't'})) is SetEditorTextRequest, 'set_editor_text 解析');

  // ── 容错：未知 method / 非本帧 / 无 id ────────────────────────────
  check(b.handle(frame('telepathy')) == null, '未知 method 返回 null 不抛');
  check(b.handle({'type': 'message_update'}) == null, '非 extension_ui 帧返回 null');
  check(ExtensionUiBridge.parse({'type': 'extension_ui_request', 'method': 'confirm'}) == null,
      '缺 id 的帧拒收');

  // ── pending / reply / cancelAll ──────────────────────────────────
  check(b.pending.keys.toSet().containsAll({'x-select', 'x-confirm', 'x-input', 'x-editor'}),
      '4 个对话框请求进 pending');
  check(b.pending['x-notify'] == null, 'fire-and-forget 不进 pending');
  final rep = b.reply('x-select', {'value': 'A'});
  check(rep != null && rep['type'] == 'extension_ui_response' && rep['id'] == 'x-select' &&
      rep['value'] == 'A', 'select 应答组帧正确');
  check(b.reply('x-select', {'value': 'B'}) == null, '重复应答幂等丢弃');
  final all = b.cancelAll();
  check(all.length == 3 && all.every((f) => f['cancelled'] == true) && b.pending.isEmpty,
      'cancelAll 全部回 cancelled 且清表');
  // ISSUE-059 #4：引擎停止/重启 = 新会话，落点状态不能跨会话残留。
  check(b.statusText.isEmpty && b.widgets.isEmpty && b.lastTitle == null && b.editorText == null,
      'cancelAll 同时清落点状态（status/widget/title/editorText）');
  check(b.cancelAll().isEmpty, '二次 cancelAll 空转');

  // ── setStatus / setWidget 的「缺省 = 清除」语义 ───────────────────
  b.handle(frame('setStatus', {'statusKey': 'k1', 'statusText': 'v1'}));
  check(b.statusText['k1'] == 'v1', 'setStatus 写入');
  b.handle(frame('setStatus', {'statusKey': 'k1'}));
  check(!b.statusText.containsKey('k1'), 'statusText 缺省 = 清除该键');
  b.handle(frame('setWidget', {'widgetLines': ['a'], 'widgetPlacement': 'belowEditor'}));
  check(b.widgets['belowEditor']?.join() == 'a', 'setWidget 按 placement 存');
  b.handle(frame('setWidget', {'widgetPlacement': 'belowEditor'}));
  check(!b.widgets.containsKey('belowEditor'), 'widgetLines 缺省 = 清除');
  check(b.handle(frame('setWidget', {'widgetLines': ['z']})) is SetWidgetRequest &&
      (b.handle(frame('setWidget', {'widgetLines': ['z']})) as SetWidgetRequest).widgetPlacement ==
          'aboveEditor', 'widgetPlacement 缺省 aboveEditor');

  // ── 落点状态 ─────────────────────────────────────────────────────
  b.handle(frame('setTitle', {'title': 'hello'}));
  check(b.lastTitle == 'hello', 'setTitle 存 lastTitle');
  b.handle(frame('set_editor_text', {'text': 'draft'}));
  check(b.editorText == 'draft', 'set_editor_text 存 editorText');

  if (failures > 0) {
    print('\nextension_ui_test: $failures 个失败');
    exit(1);
  }
  print('\nextension_ui_test: 全部通过');
}
