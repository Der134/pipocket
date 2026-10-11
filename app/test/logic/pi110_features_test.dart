/// pi 1.1.0 新能力接入的纯逻辑断言（`dart run test/logic/pi110_features_test.dart`）。
///
/// 覆盖：
/// ① `agent_settled.aborted`（pi 1.1.0 权威字段）⇒ 工具体「已中止」；缺字段回落旧行为；
/// ② `tool_execution_end.durationMs` ⇒ 工具卡徽标 + 实时统计用引擎实测值，缺字段回落自算；
/// ③ `defaultTools` 的 `+name`/`-name` 增量语义（pi 1.1.0 `resolveDefaultTools`）：解析 + 读写不混用
/// （4B 起写回一律纯增量，见 `tool_delta_test.dart`）。
library;

import '../../lib/chat_reducer.dart';
import '../../lib/settings_merge.dart' as sm;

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

ChatReducer _withRunningTool(String name, {String id = ''}) {
  final r = ChatReducer();
  r.handleEvent({'type': 'agent_start'});
  r.handleEvent({
    'type': 'message_update',
    'assistantMessageEvent': {
      'type': 'toolcall_start',
      'contentIndex': 0,
      if (id.isNotEmpty) 'id': id,
      'toolName': name,
    },
  });
  return r;
}

void main() {
  // ── ① agent_settled.aborted ──────────────────────────────────────────
  {
    final r = _withRunningTool('bash', id: 'c1');
    final b = r.msgs.last.blocks[0];
    _check(b.runningTool, '① 起始工具卡运行中');
    r.handleEvent({'type': 'agent_settled', 'aborted': true});
    _check(b.aborted && !b.runningTool, '① aborted=true ⇒ 工具卡立刻「已中止」');
    _check(!b.isError, '① 中止 ≠ 失败（isError=false）');
  }
  {
    // aborted=false：清掉本轮覆盖 ⇒ 下一轮普通错误仍按失败显示
    final r = _withRunningTool('bash', id: 'c1');
    r.markRunningToolsAborted();
    r.handleEvent({'type': 'agent_settled', 'aborted': false});
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'toolcall_start', 'contentIndex': 0, 'toolName': 'bash'},
    });
    final b = r.msgs.last.blocks[0];
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': '',
      'toolName': 'bash',
      'isError': true,
      'result': {'content': 'boom'},
    });
    _check(b.isError && !b.aborted, '① aborted=false 清覆盖 ⇒ 新轮次错误照常显示失败');
  }
  {
    // 旧引擎（1.0.4）无 aborted 字段：不得抛异常、行为与改动前一致
    final r = _withRunningTool('bash', id: 'c1');
    var threw = false;
    try {
      r.handleEvent({'type': 'agent_settled'});
    } catch (_) {
      threw = true;
    }
    _check(!threw, '① 缺 aborted 字段（pi 1.0.4）不抛异常');
    _check(r.msgs.last.blocks[0].runningTool, '① 缺字段 ⇒ 保持改动前行为（不清运行态）');
  }

  // ── ② tool_execution_end.durationMs ─────────────────────────────────
  {
    final r = _withRunningTool('bash', id: 'c2');
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'c2',
      'toolName': 'bash',
      'isError': false,
      'durationMs': 1700,
      'result': {
        'content': [
          {'type': 'text', 'text': 'ok'},
        ],
      },
    });
    final b = r.msgs.last.blocks[0];
    _check(b.seconds == '1.7s', '② durationMs=1700 ⇒ 徽标 1.7s', '${b.seconds}');
    _check(b.output == 'ok', '② 输出回填不受影响');
    _check(r.liveStats.toolSeconds == 1.7, '② 实时统计用引擎值 1.7s', '${r.liveStats.toolSeconds}');
  }
  {
    // 缺 durationMs（1.0.4）⇒ seconds 保持 null，App 自算计时器兜底
    final r = _withRunningTool('bash', id: 'c3');
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'c3',
      'toolName': 'bash',
      'isError': false,
      'result': {'content': 'ok'},
    });
    _check(r.msgs.last.blocks[0].seconds == null, '② 缺 durationMs ⇒ seconds 仍为 null（回落自算）');
  }
  _check(fmtToolMs(400) == '0.4s', '② fmtToolMs(400) = 0.4s', fmtToolMs(400));

  // ── ③ defaultTools 的 +name / -name 增量语义（解析）+ 4B 纯增量写回 ──
  {
    // plain 列表：替换语义与改动前逐字一致
    final st = sm.toolStatesFrom(['read', 'bash']);
    _check(st['read'] == true && st['bash'] == true, '③ plain 列表：在列表内 ⇒ 开');
    _check(st['edit'] == false && st['powershell'] == false, '③ plain 列表：不在列表内 ⇒ 关');
    // 缺省（defaultTools 未设）回落 App 既有默认 5 项
    final d = sm.toolStatesFrom(null);
    _check(d['read'] == true && d['powershell'] == true && d['codemode'] == false,
        '③ defaultTools 缺省 ⇒ 回落 kDefaultEnabledToolNames');
    // 纯增量：基线 = pi DEFAULT_TOOL_NAMES（read/bash/edit/write，settings-manager.js:35）
    final inc = sm.toolStatesFrom(['-write', '+codemode']);
    _check(inc['read'] == true && inc['edit'] == true, '③ 纯增量基线含 pi 默认 read/edit');
    _check(inc['write'] == false, '③ -write ⇒ 关');
    _check(inc['codemode'] == true, '③ +codemode ⇒ 开');
    _check(inc['powershell'] == false, '③ 增量基线不含 powershell');
    _check(sm.resolveDefaultTools(['+grep']).contains('grep'), '③ resolveDefaultTools(+grep) 含 grep');
    _check(!sm.resolveDefaultTools(['-read']).contains('read'), '③ resolveDefaultTools(-read) 去 read');
  }
  {
    // 写回（4B：纯增量）：绝不把 plain 与 +/- 混用（pi getToolListError 会拒绝，settings-manager.js:45-55）
    final delta = sm.toggleTool(['-write'], 'codemode', true);
    _check(delta.every(sm.isToolModifier), '③ 纯增量进 ⇒ 纯增量出（不混用）', '$delta');
    _check(delta.contains('+codemode') && delta.contains('-write'), '③ 纯增量：+codemode / -write 保留', '$delta');
    final back = sm.toggleTool(delta, 'codemode', false);
    _check(!back.contains('+codemode') && !back.contains('-codemode'), '③ 纯增量：关 ⇒ +codemode 净消失', '$back');
    _check(back.contains('-write'), '③ 关 codemode 不动 -write', '$back');
    final plain = sm.toggleTool(['read', 'bash'], 'edit', true);
    _check(plain.every(sm.isToolModifier), '③ plain 进 ⇒ 纯增量出（不混用）', '$plain');
    _check(plain.join(',') == '-write', '③ plain：开 edit ⇒ 只补基线差异 -write', '$plain');
    final off = sm.toggleTool(['read', 'bash'], 'bash', false);
    _check(off.join(',') == '-bash,-edit,-write', '③ plain：关 bash ⇒ -bash + 基线差异', '$off');
    final anon = sm.toggleTool(null, 'codemode', true);
    _check(anon.every(sm.isToolModifier), '③ 无值 ⇒ 纯增量起步（不写 App 全量 plain 清单）', '$anon');
    _check(anon.join(',') == '+powershell,+codemode',
        '③ 无值开 codemode ⇒ 保住 App 默认 powershell + 新项', '$anon');
  }

  // ── ④ A25/L72：工具**执行期间**必须有「运行中」卡 ─────────────────────
  {
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    final o = r.handleEvent(
        {'type': 'tool_execution_start', 'toolCallId': 'x1', 'toolName': 'bash'});
    _check(r.msgs.isNotEmpty && r.msgs.last.blocks.isNotEmpty, '④ 执行开始就建出工具体');
    final b = r.msgs.last.blocks.first;
    _check(b.kind == 'tool' && b.runningTool, '④ 执行期卡片为「运行中」');
    _check(b.toolName == 'bash', '④ 卡片带工具名');
    _check(o.structural, '④ 标记结构性刷新（页面重绘）');
    r.handleEvent({'type': 'tool_execution_start', 'toolCallId': 'x1', 'toolName': 'bash'});
    _check(r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').length == 1,
        '④ 同 id 重复 start 不叠卡（幂等）');
    // 权威重建发生在工具仍在飞时 ⇒ 重建后必须保持「运行中」（否则卡片会闪成「执行成功 · 0.0s ✓」）
    r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': [
          {
            'type': 'toolCall', 'id': 'x1', 'name': 'bash',
            'arguments': {'command': 'sleep 60'},
          },
        ],
        'stopReason': 'toolUse',
      },
    });
    final tb = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(tb.length == 1 && tb[0].runningTool, '④ message_end 重建后（工具在飞）仍为运行中');
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'x1',
      'toolName': 'bash',
      'isError': false,
      'durationMs': 60000,
      'result': {
        'content': [
          {'type': 'text', 'text': 'done'},
        ],
      },
    });
    final tb2 = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(tb2.length == 1, '④ 结束后仍只有一张卡（无重复）');
    _check(!tb2[0].runningTool && tb2[0].output == 'done' && tb2[0].seconds == '60.0s',
        '④ 结束后填输出 + 引擎耗时 60.0s',
        '${tb2[0].runningTool}/${tb2[0].output}/${tb2[0].seconds}');
  }
  {
    // 执行期中止 ⇒ 卡片即时显示「已中止」（这正是 ① 要拿的真机可见路径）
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({'type': 'tool_execution_start', 'toolCallId': 'x2', 'toolName': 'bash'});
    final b = r.msgs.last.blocks.first;
    _check(b.runningTool, '④ 中止前卡片为运行中');
    r.markRunningToolsAborted();
    _check(b.aborted && !b.runningTool, '④ 按停止 ⇒ 执行期卡片即时「已中止」');
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'x2',
      'toolName': 'bash',
      'isError': true,
      'durationMs': 2500,
      'result': {'content': 'Request was aborted'},
    });
    _check(b.aborted && !b.isError && b.seconds == '2.5s',
        '④ 引擎补报 error ⇒ 仍显示已中止且保留耗时 2.5s',
        '${b.aborted}/${b.isError}/${b.seconds}');
  }

  {
    // A25/L72②：中止后**权威重建不得吞掉**「已中止」的工具卡
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({'type': 'tool_execution_start', 'toolCallId': 'x3', 'toolName': 'bash'});
    r.markRunningToolsAborted();
    final b = r.msgs.last.blocks.first;
    _check(b.aborted && !b.runningTool, '④ 中止后卡为「已中止」');
    // pi 在中止时可能不回吐该 toolCall（真机实测：重建后卡片整张消失）
    r.handleEvent({
      'type': 'message_end',
      'message': {'role': 'assistant', 'content': <Object>[], 'stopReason': 'aborted'},
    });
    final tb = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(tb.length == 1 && tb[0].aborted, '④ 权威重建后「已中止」卡不丢', '${tb.length}');
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'x3',
      'toolName': 'bash',
      'isError': true,
      'durationMs': 9000,
      'result': {'content': 'Request was aborted'},
    });
    final tb2 = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(tb2.length == 1 && tb2[0].aborted && tb2[0].seconds == '9.0s',
        '④ 中止后仍回填引擎耗时 9.0s', '${tb2.length}/${tb2.isEmpty ? '-' : tb2[0].seconds}');
  }

  {
    // A25/L72③：**真实 abort 帧序**回归 —— 引擎先发 tool_execution_end（已填输出+耗时），
    // 再发 message_end（stopReason:'aborted'、content 不含 toolCall）
    // 依据：pi-agent-core/dist/agent-loop.js:429-438（abort ⇒ tool_execution_end "Operation aborted"）
    //       + dist/agent.js:364-377（handleRunFailure ⇒ message_end）
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({'type': 'tool_execution_start', 'toolCallId': 'x4', 'toolName': 'bash'});
    _check(r.msgs.last.blocks.first.runningTool, '④ 帧序：执行期卡为运行中');
    r.markRunningToolsAborted(); // 用户点停止
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'x4',
      'toolName': 'bash',
      'isError': true,
      'durationMs': 9000,
      'result': {'content': 'Operation aborted'},
    });
    final filled = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(filled.length == 1 && filled[0].aborted && filled[0].seconds == '9.0s',
        '④ 帧序：中止回执先填「已中止 + 9.0s」',
        '${filled.length}/${filled.isEmpty ? '-' : filled[0].seconds}');
    // 关键帧：权威重建（content 不含 toolCall）—— 此前卡片就在这里被吞掉（真机 v1.3.4 复现）
    r.handleEvent({
      'type': 'message_end',
      'message': {'role': 'assistant', 'content': <Object>[], 'stopReason': 'aborted'},
    });
    final kept = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(kept.length == 1 && kept[0].aborted && kept[0].seconds == '9.0s',
        '④ 帧序：权威重建后「已中止 + 耗时」卡必须保留（本轮根因回归）',
        '${kept.length}/${kept.isEmpty ? '-' : kept[0].seconds}');
    r.handleEvent({'type': 'agent_settled', 'aborted': true});
    final after = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(after.length == 1 && after[0].aborted, '④ 帧序：settle 后卡片仍在', '${after.length}');
  }

  {
    // A25/L72④：工具卡活在**已吸收的普通消息**里（`_curAssistant` 已置空）时，权威重建同样不能删掉它
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'toolcall_start', 'contentIndex': 0, 'id': 'x5', 'toolName': 'bash',
      },
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'toolcall_end', 'contentIndex': 0,
        'toolCall': {
          'type': 'toolCall', 'id': 'x5', 'name': 'bash',
          'arguments': {'command': 'sleep 20'},
        },
      },
    });
    // 权威重建（含 toolCall）⇒ 卡进入普通消息、`_curAssistant` 置空
    r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': [
          {
            'type': 'toolCall', 'id': 'x5', 'name': 'bash',
            'arguments': {'command': 'sleep 20'},
          },
        ],
        'stopReason': 'toolUse',
      },
    });
    _check(r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').length == 1,
        '④ 帧序2：重建后有一张卡');
    r.handleEvent({'type': 'tool_execution_start', 'toolCallId': 'x5', 'toolName': 'bash'});
    final b = r.msgs.expand((m) => m.blocks).firstWhere((x) => x.kind == 'tool');
    _check(b.runningTool, '④ 帧序2：执行期卡为运行中（块已存在时只置位，不叠卡）');
    r.markRunningToolsAborted();
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'x5',
      'toolName': 'bash',
      'isError': true,
      'durationMs': 8000,
      'result': {'content': 'Operation aborted'},
    });
    r.handleEvent({
      'type': 'message_end',
      'message': {'role': 'assistant', 'content': <Object>[], 'stopReason': 'aborted'},
    });
    final kept = r.msgs.expand((m) => m.blocks).where((x) => x.kind == 'tool').toList();
    _check(kept.length == 1 && kept[0].aborted && kept[0].seconds == '8.0s',
        '④ 帧序2：卡在已吸收消息里也必须在重建后保留（第二根因回归）',
        '${kept.length}/${kept.isEmpty ? '-' : kept[0].seconds}');
  }

  print('pi110_features_test: $_pass 通过 / $_fail 失败');
  if (_fail > 0) throw StateError('pi110_features_test 有 $_fail 条断言失败');
}
