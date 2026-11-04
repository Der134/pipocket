// B16 契约测试：诊断面扩到**对话级失败**（方案 A）—— 只增失败帧、不噪音化正常对话。
//
// 运行：dart run app/test/logic/diag_failure_frames_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show Directory, File, Platform, exit;

import '../../lib/engine_log.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

String readLib(String name) {
  final starts = <Directory>[File.fromUri(Platform.script).parent, Directory.current];
  for (final start in starts) {
    var dir = start;
    for (var i = 0; i < 6; i++) {
      for (final p in <String>[
        '${dir.path}/lib/$name',
        '${dir.path}/app/lib/$name',
        '${dir.path}/pipocket/app/lib/$name',
      ]) {
        final f = File(p);
        if (f.existsSync()) return f.readAsStringSync();
      }
      final up = dir.parent;
      if (up.path == dir.path) break;
      dir = up;
    }
  }
  failures++;
  print('  FAIL  找不到 lib/$name');
  return '';
}

void main() {
  final svc = readLib('engine_service.dart');
  if (svc.isEmpty) {
    print('\ndiag_failure_frames_test: 源文件缺失');
    exit(1);
  }

  print('== 开关与白名单（不回归既有口径）==');
  check(svc.contains("static const _diagFrameTypes = {'compact', 'abort'}"),
      'compact/abort 白名单保持原样');
  check(svc.contains('_diagTrackPrompt = true'), 'prompt 只记时刻（不落「→」行）');
  check(svc.contains('_diagFailureFrames = true'), '失败帧开关存在（可关回）');

  print('== 失败帧判据（仅失败，降噪）==');
  check(svc.contains("obj['success'] == false"), '按 success:false 判失败响应');
  check(svc.contains('messageEndFailed(obj)'), 'message_end 用纯函数判失败（不是顶层 stopReason）');
  check(svc.contains("obj['type'] == 'error'"), 'pi 的 error 事件帧也落');
  check(svc.contains("_diagFrame('←', '\${obj['type']}', generation: g, frame: line)"), '失败帧落盘（带类型）');
  check(svc.contains('final failed = _diagFailureFrames && obj[\'success\'] == false;'),
      'failed 门控存在');
  check(svc.contains('final trackedOut = _diagFrameTypes.contains(sentType);'),
      'compact/abort 仍按类型白名单落（成功也落）');
  check(svc.contains('elapsedMs: sentAt == null'), '没记到时刻时省略 elapsedMs（不猜）');

  print('== 纯函数 messageEndFailed（与 chat_reducer 的 UI 口径一致）==');
  {
    Map<String, dynamic> frame(Object? message) => {'type': 'message_end', 'message': message};
    check(messageEndFailed(frame({'role': 'assistant', 'stopReason': 'error'})),
        'message.stopReason=error ⇒ 失败');
    check(messageEndFailed(frame({'role': 'assistant', 'errorMessage': 'boom'})),
        'message.errorMessage 非空 ⇒ 失败');
    check(!messageEndFailed(frame({'role': 'assistant', 'stopReason': 'stop'})), '正常结束 ⇒ 不落');
    check(!messageEndFailed(frame({'role': 'assistant', 'errorMessage': ''})), '空 errorMessage ⇒ 不落');
    check(!messageEndFailed(frame(null)), '无 message ⇒ 不落');
    check(!messageEndFailed({'type': 'message_end', 'stopReason': 'error'}),
        '**顶层** stopReason=error 不算（首轮踩过：这让 B16 一条帧都没落）');
  }

  print('== 出帧时刻簿（prompt 也要记，否则失败帧没有时间差）==');
  check(readLib('engine_runtime_deps.dart').contains('final diagSentType = <String, String>{};') && svc.contains('final diagSentType = g.diagSentType;'), '按 id 记命令类型');
  check(svc.contains("diagSentType[id] = 'prompt';"), 'prompt 记类型但不落「→」行');
  check(svc.contains('g.diagSentType.clear();'), '引擎退出/重启时清空（与 _diagSentAt 同寿命）');

  print('== 开关仍由既有设置项控制（B15 的 UI 路径）==');
  check(svc.contains("extra['diagCompactFrames'] == true"), '诊断开关读 engine_args.json 同一键');
  final settingsPage = readLib('settings_page.dart');
  if (settingsPage.isNotEmpty) {
    check(settingsPage.contains('diagCompactFrames') || settingsPage.contains('诊断帧'),
        '设置页仍有该开关入口（B15 已落地）');
  }

  if (failures > 0) {
    print('\ndiag_failure_frames_test: $failures 项失败');
    exit(1);
  }
  print('\ndiag_failure_frames_test: 全部通过');
}
