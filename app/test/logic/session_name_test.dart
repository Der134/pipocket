// ISSUE-095 逻辑测试：会话名（pi `session_info` 条目）解析 —— 纯函数，取**最后**一条非空者。
//
// 运行：dart run app/test/logic/session_name_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:convert' show jsonEncode;
import 'dart:io' show exit;

import '../../lib/session_files.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

String info(String? name, {String id = 'e1'}) =>
    jsonEncode({'type': 'session_info', 'id': id, 'timestamp': 't', 'name': name});

String msg(String text) => jsonEncode({
      'type': 'message',
      'id': 'm1',
      'message': {'role': 'user', 'content': text},
    });

void main() {
  print('== sessionNameFromLines ==');
  check(sessionNameFromLines([info('我的会话')]) == '我的会话', '单条 session_info 直接取到');
  check(sessionNameFromLines([info('旧名'), msg('hi'), info('新名')]) == '新名',
      '多条取**最后**一条（与 pi getSessionName 同口径）');
  check(sessionNameFromLines([info('旧名'), info(null)]) == '旧名',
      '后面的空名不覆盖（保留最后一条非空）');
  check(sessionNameFromLines([info('  空格名  ')]) == '空格名', 'name 已 trim');
  check(sessionNameFromLines([msg('hi'), '{"type":"session","id":"x"}']) == null,
      '没有 session_info ⇒ null');
  check(sessionNameFromLines([info('')]) == null, '空名 ⇒ null');
  check(sessionNameFromLines(['{"type":"session_info",bad json']) == null,
      '坏 JSON 跳过不炸');
  check(sessionNameFromLines(['{"type":"session_info","name":"半行"']) == null,
      '被截断的半行（缺右括号）跳过');
  check(sessionNameFromLines([]) == null, '空输入 ⇒ null');

  print('== sessionNameFromTail ==');
  final tail = '${msg('早期消息')}\n${info('尾部名')}\n';
  check(sessionNameFromTail(tail) == '尾部名', '从尾部文本块取到名字');
  // 首行被截断（tail 从中间切）
  final cut = 'pe","id":"x","name":"垃圾"}\n${info('尾部名')}\n';
  check(sessionNameFromTail(cut) == '尾部名', '截断的半行被丢弃、不影响后续解析');
  check(sessionNameFromTail('${info('整行完整')}\n') == '整行完整',
      '普通完整行不被误丢（尾随换行）');
  check(sessionNameFromTail('') == null, '空 tail ⇒ null');
  check(sessionNameFromTail('no json at all') == null, '没有可解析行 ⇒ null');

  if (failures > 0) {
    print('\nsession_name_test: $failures 项失败');
    exit(1);
  }
  print('\nsession_name_test: 全部通过');
}
