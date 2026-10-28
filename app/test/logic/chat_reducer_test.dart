// ISSUE-033 正式逻辑测试：ChatReducer 事件状态机（新增覆盖，此前完全没有）。
//
// 用合成的 pi 事件 JSON 序列断言完整链路：
//   get_entries 历史 → 用户回显去重（local 跳过 / absorb 吸收）→ 流式增量组装
//   （text/thinking/toolcall）→ message_end 权威终稿 → **errorMessage 错误块**
//   （phase-19 那个"错误被静默丢弃"的回归）→ tool_execution_end 回填 → reset。
//
// 运行：dart run app/test/logic/chat_reducer_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/chat_reducer.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

ChatMessage? lastOf(ChatReducer r) => r.msgs.isEmpty ? null : r.msgs.last;

void main() {
  // ── 1. 历史消息吸收（get_entries 路径）──────────────────────────────
  {
    final r = ChatReducer();
    r.absorbMessage({
      'role': 'user',
      'content': '帮我看看这个报错',
    });
    r.absorbMessage({
      'role': 'assistant',
      'content': [
        {'type': 'thinking', 'thinking': '先看堆栈…'},
        {'type': 'text', 'text': '这是空指针。'},
        {'type': 'toolCall', 'name': 'read', 'arguments': {'path': '/a.md'}},
      ],
    });
    r.absorbMessage({
      'role': 'toolResult',
      'toolName': 'read',
      'isError': false,
      'content': [
        {'type': 'text', 'text': '文件内容……'},
      ],
    });
    check(r.msgs.length == 2, '历史两条：toolResult 配对进工具卡，不再单独成条');
    check(r.msgs[0].role == 'user' && r.msgs[0].blocks[0].kind == 'text', 'user 文本块');
    final asst = r.msgs[1];
    check(asst.blocks.length == 3 &&
        asst.blocks[0].kind == 'thinking' &&
        asst.blocks[1].text == '这是空指针。' &&
        asst.blocks[2].toolName == 'read', 'assistant 思考/文本/工具三块');
    check(asst.blocks[2].args.contains('"path"'), 'toolCall 参数为 JSON');
    check(asst.blocks[2].output == '文件内容……' && !asst.blocks[2].runningTool,
        'toolResult 按名字配对回填到工具卡');
    // 历史消息不做打字机
    check(r.msgs[1].blocks[1].reveal == -1 && r.msgs[1].blocks[1].visible == '这是空指针。',
        '历史块整段显示（reveal=-1）');
  }

  // ── 1b. 历史工具结果按 toolCallId 精确配对（一轮两个工具不串卡） ──
  {
    final r = ChatReducer();
    r.absorbMessage({
      'role': 'assistant',
      'content': [
        {'type': 'toolCall', 'id': 'c1', 'name': 'read', 'arguments': {'path': '/a'}},
        {'type': 'toolCall', 'id': 'c2', 'name': 'bash', 'arguments': {'command': 'ls'}},
      ],
    });
    r.absorbMessage({
      'role': 'toolResult', 'toolCallId': 'c2', 'toolName': 'bash', 'isError': false,
      'content': [{'type': 'text', 'text': 'OUT-2'}],
    });
    r.absorbMessage({
      'role': 'toolResult', 'toolCallId': 'c1', 'toolName': 'read', 'isError': false,
      'content': [{'type': 'text', 'text': 'OUT-1'}],
    });
    check(r.msgs.length == 1, '两个 toolResult 都配到同一张 assistant 卡');
    check(r.msgs[0].blocks[0].output == 'OUT-1' && r.msgs[0].blocks[1].output == 'OUT-2',
        '按 toolCallId 精确配对，不串卡');
  }

  // ── 2. 用户回显去重（ISSUE-012）────────────────────────────────────
  {
    final r = ChatReducer();
    // 本地已渲染（mode=local）→ message_start 回显时跳过
    r.pendingUserEcho.add({'text': '你好', 'mode': 'local'});
    r.msgs.add(ChatMessage('user')..blocks.add(ChatBlock('text')..text = '你好'));
    final o1 = r.handleEvent({
      'type': 'message_start',
      'message': {'role': 'user', 'content': '你好'},
    });
    check(r.msgs.length == 1 && !o1.structural, 'local 回显被跳过，不产生 UI 副作用');
    // steer/followUp 排队（mode=absorb）→ 回显时正式吸收
    r.pendingUserEcho.add({'text': '再看看', 'mode': 'absorb'});
    final o2 = r.handleEvent({
      'type': 'message_start',
      'message': {'role': 'user', 'content': '再看看'},
    });
    check(r.msgs.length == 2 && o2.structural && o2.scroll, 'absorb 回显被吸收并要求滚动');
  }

  // ── 3. 流式增量组装（ISSUE-025 路径）───────────────────────────────
  {
    final r = ChatReducer();
    final o0 = r.handleEvent({'type': 'agent_start'});
    check(o0.streamStarted && o0.ticker, 'agent_start → streamStarted + ticker');

    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_start', 'contentIndex': 0},
    });
    final oDelta = r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_delta', 'contentIndex': 0, 'delta': '你好，'},
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_delta', 'contentIndex': 0, 'delta': '世界'},
    });
    final a = r.curAssistant!;
    check(a.blocks[0].text == '你好，世界', 'text_delta 累积');
    check(a.blocks[0].reveal == 0, '流式块从 0 开始揭示（打字机）');
    check(!oDelta.structural, '纯文本增量不要求当帧 setState（交给 Ticker）');

    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'thinking_start', 'contentIndex': 1},
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'thinking_delta', 'contentIndex': 1, 'delta': '想一下'},
    });
    check(a.blocks[1].kind == 'thinking' && a.blocks[1].text == '想一下', 'thinking 块组装');

    final oTool = r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'toolcall_start', 'contentIndex': 2, 'toolName': 'bash',
      },
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'toolcall_delta', 'contentIndex': 2, 'delta': '{"cmd"'},
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'toolcall_end', 'contentIndex': 2,
        'toolCall': {'name': 'bash', 'arguments': {'cmd': 'ls'}},
      },
    });
    check(a.blocks[2].kind == 'tool' && a.blocks[2].toolName == 'bash' && a.blocks[2].runningTool,
        'toolcall_start 置 runningTool');
    check(a.blocks[2].args == '{\n  "cmd": "ls"\n}', 'toolcall_end 用完整 arguments 覆盖');
    check(oTool.structural, '工具卡出现要求当帧 setState（不参与打字机）');
    check(a.blocks[2].reveal == -1, '工具卡不做打字机');
  }

  // ── 4. message_end 权威终稿 ─────────────────────────────────────────
  {
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_start', 'contentIndex': 0},
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_delta', 'contentIndex': 0, 'delta': '半截话…'},
    });
    final oEnd = r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': [
          {'type': 'text', 'text': '完整终稿内容。'},
        ],
      },
    });
    check(r.msgs.length == 1 && r.msgs[0].blocks[0].text == '完整终稿内容。',
        '终稿替换增量（组装中的块被丢弃）');
    check(r.msgs[0].blocks[0].reveal == -1, '终稿 reveal 复位为整段显示');
    check(oEnd.structural && oEnd.scroll, '终稿要求 setState + 滚动');
    check(r.curAssistant == null, '终稿后无进行中的 assistant');
  }

  // ── 5. 错误路径（phase-19 最严重 bug 的回归）────────────────────────
  {
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    final o = r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': <dynamic>[],
        'stopReason': 'error',
        'errorMessage': '401 {"error":{"message":"The API Key appears to be invalid"}}',
      },
    });
    check(o.structural, '错误也要求 setState（不能静默丢弃）');
    check(r.msgs.length == 1 && r.msgs[0].blocks[0].kind == 'error',
        'errorMessage/stopReason=error → 渲染 error 块');
    final text = r.msgs[0].blocks[0].text;
    check(text.contains('API Key 无效或已过期'), '友好归因：401 → 引导重录 key');
    check(text.contains('原始错误') && text.contains('401'), '原始错误附末尾（不吞排查依据）');

    // stopReason=error 但 errorMessage 为空：也要出错误块
    final r2 = ChatReducer();
    r2.handleEvent({
      'type': 'message_end',
      'message': {'role': 'assistant', 'content': <dynamic>[], 'stopReason': 'error'},
    });
    check(r2.msgs.length == 1 && r2.msgs[0].blocks[0].kind == 'error', '无 errorMessage 的失败同样不丢');
  }

  // ── 5b. 中止/断流：半截内容 + 提示并存（2026-10-20 用户需求）──────────
  {
    // ① 文本流中止：message_end 带部分 content + stopReason=aborted
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_start', 'contentIndex': 0},
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_delta', 'contentIndex': 0, 'delta': '半截回复…'},
    });
    r.markRunningToolsAborted();
    final o = r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': [
          {'type': 'text', 'text': '半截回复…'},
        ],
        'stopReason': 'aborted',
        'errorMessage': 'Request was aborted',
      },
    });
    check(o.structural && o.scroll, '中止终稿要求刷新+滚动');
    check(r.msgs.length == 1, '中止不丢消息、不重复', '实际 ${r.msgs.length}');
    final bs = r.msgs.last.blocks;
    check(bs.length == 2 && bs.first.kind == 'text' && bs.first.text == '半截回复…',
        '半截正文保留在提示之前');
    check(bs.last.kind == 'error' && bs.last.text.contains('已按你的要求中止'),
        '提示与半截内容并存');
    check(r.curAssistant == null, '中止终稿后无进行中的 assistant');
  }
  {
    // ② 工具执行中中止：失败终稿 content 为空 ⇒ 用被移除消息的正文兜底
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': [
          {'type': 'text', 'text': '我先查一下。'},
          {'type': 'toolCall', 'id': 'c1', 'name': 'bash', 'arguments': {'command': 'sleep 30'}},
        ],
      },
    });
    r.handleEvent({'type': 'tool_execution_start', 'toolCallId': 'c1', 'toolName': 'bash'});
    r.markRunningToolsAborted();
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'c1',
      'toolName': 'bash',
      'isError': true,
      'result': {'content': 'Operation aborted'},
    });
    r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': <dynamic>[],
        'stopReason': 'aborted',
        'errorMessage': 'Request was aborted',
      },
    });
    check(r.msgs.length == 1, '工具中止仍是一条消息', '实际 ${r.msgs.length}');
    final bs = r.msgs.last.blocks;
    check(bs.any((b) => b.kind == 'text' && b.text == '我先查一下。'), '已产出的正文不丢');
    final card = bs.where((b) => b.kind == 'tool').single;
    check(card.aborted && !card.runningTool, '工具卡仍为已中止');
    check(bs.last.kind == 'error' && bs.last.text.contains('已按你的要求中止'), '提示追加在末尾');
  }
  {
    // ③ 断流（非用户中止）带部分内容：同样保留半截 + 网络归因提示
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'text_start', 'contentIndex': 0},
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'text_delta', 'contentIndex': 0, 'delta': '已经写了一半',
      },
    });
    r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': [
          {'type': 'text', 'text': '已经写了一半'},
        ],
        'stopReason': 'error',
        'errorMessage': 'Connection error.',
      },
    });
    final bs = r.msgs.last.blocks;
    check(bs.first.kind == 'text' && bs.first.text == '已经写了一半', '断流也保留半截');
    check(bs.last.kind == 'error' && bs.last.text.contains('网络不可达'), '断流提示归因不变');
  }
  {
    // ④ 重启后历史回放：JSONL 里 stopReason=aborted 的终稿也要「半截 + 提示」
    // （真机 2026-10-20：重启后半截文字在、提示丢 —— get_entries 回放未补 error 块）
    final r = ChatReducer();
    r.absorbMessage({
      'role': 'assistant',
      'content': [
        {'type': 'text', 'text': 'A very long essay is best written'},
      ],
      'stopReason': 'aborted',
      'errorMessage': 'Request was aborted',
    }, notifyFailure: true);
    check(r.msgs.length == 1, '历史回放不丢中止消息', '实际 ${r.msgs.length}');
    final bs = r.msgs.last.blocks;
    check(bs.first.kind == 'text' && bs.first.text == 'A very long essay is best written',
        '历史回放保留半截');
    check(bs.last.kind == 'error' && bs.last.text.contains('已按你的要求中止'),
        '历史回放补出中止提示');
  }

  // ── 6. tool_execution_end 回填（真实事件顺序）+ agent_settled ───────
  // ISSUE-044 回归：pi 的事件顺序是**先 message_end**（权威终稿重建整条消息的块，
  // runningTool 归 false、output 清空）**再 tool_execution_end**。
  // 旧实现要求 `runningTool == true` 才回填 → 永远配不上 → 工具卡永久显示
  // 「（运行中）」、看不到任何输出（内置 bash 链接失败因此长期没被发现）。
  {
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'toolcall_start', 'contentIndex': 0, 'id': 'call_1', 'toolName': 'bash',
      },
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'toolcall_delta', 'contentIndex': 0, 'delta': '{"command":"echo hi"}',
      },
    });
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {
        'type': 'toolcall_end', 'contentIndex': 0,
        'toolCall': {
          'type': 'toolCall', 'id': 'call_1', 'name': 'bash',
          'arguments': {'command': 'echo hi'},
        },
      },
    });
    // 关键一步：终稿重建（此后 runningTool=false、output 为空 —— 复现条件）
    r.handleEvent({
      'type': 'message_end',
      'message': {
        'role': 'assistant',
        'content': [
          {
            'type': 'toolCall', 'id': 'call_1', 'name': 'bash',
            'arguments': {'command': 'echo hi'},
          },
        ],
        'stopReason': 'stop',
      },
    });
    check(r.msgs[0].blocks[0].output.isEmpty, 'message_end 重建后工具卡暂无输出（复现条件成立）');

    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'call_1',
      'toolName': 'bash',
      'isError': false,
      'result': {'content': [
        {'type': 'text', 'text': 'hello-pocket-99'},
      ]},
    });
    check(r.msgs[0].blocks[0].output == 'hello-pocket-99',
        'message_end 之后 tool_execution_end 仍按 id 回填输出（ISSUE-044 回归）');
    check(!r.msgs[0].blocks[0].runningTool, '回填后 runningTool=false');

    final oSettled = r.handleEvent({'type': 'agent_settled'});
    check(oSettled.streamEnded, 'agent_settled → streamEnded（页面刷新统计）');
  }

  // ── 7. reset ────────────────────────────────────────────────────────
  {
    final r = ChatReducer();
    r.absorbMessage({'role': 'user', 'content': 'x'});
    r.reset();
    check(r.msgs.isEmpty && r.curAssistant == null, 'reset 清空消息与进行中状态');
  }

  // ── 8. ISSUE-085（F5）：图片块（此前被静默丢弃）────────────────────
  {
    const png1x1 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8AAAwAB/AL+3wAAAABJRU5ErkJggg==';
    final r = ChatReducer();
    r.absorbMessage({'role': 'user', 'content': '看看这张图'});
    r.absorbMessage({
      'role': 'assistant',
      'content': [
        {'type': 'text', 'text': '我读一下。'},
        {'type': 'toolCall', 'id': 'tc1', 'name': 'read', 'arguments': {'path': '/sdcard/a.png'}},
      ],
    });
    r.absorbMessage({
      'role': 'toolResult',
      'toolCallId': 'tc1',
      'toolName': 'read',
      'isError': false,
      'content': [
        {'type': 'image', 'data': png1x1, 'mimeType': 'image/png', 'note': '/sdcard/a.png'},
      ],
    });
    final card = r.msgs.last.blocks.last;
    check(card.kind == 'tool', '工具卡仍在');
    check(card.images.length == 1, '工具结果里的图片挂到同一张卡', '实际 ${card.images.length}');
    check(card.images.first.mime == 'image/png' && card.images.first.note == '/sdcard/a.png',
        '图片 mime/note 解析');
    check(card.images.first.data == png1x1, 'base64 逐字保留');
    check(!card.images.first.tooLarge && card.images.first.approxBytes > 0, '尺寸护栏与估算');
    check(card.output.isEmpty, '纯图片结果没有文本（渲染层改为看图，不再像空输出）');

    // 独立 image 块（消息 content 里的图片）：用户附图被 pi 规范化进 content
    final r2 = ChatReducer();
    r2.absorbMessage({
      'role': 'user',
      'content': [
        {'type': 'text', 'text': '这张'},
        {'type': 'image', 'data': png1x1, 'mimeType': 'image/jpeg'},
      ],
    });
    final ub = r2.msgs.first.blocks;
    check(ub.length == 2 && ub[1].kind == 'image', 'content 里的 image 块独立成块', '实际 ${ub.length}');
    check(ub[1].images.single.mime == 'image/jpeg', '独立块 mime');
    check(
        r2.contentText([
              {'type': 'text', 'text': '这张'},
              {'type': 'image', 'data': png1x1, 'mimeType': 'image/jpeg'},
            ]) ==
            '这张',
        'contentText 语义**不变**（不加 [图片] 占位：它参与回显去重）');

    // 实时路径：tool_execution_end 也要带图
    final r3 = ChatReducer();
    r3.absorbMessage({
      'role': 'assistant',
      'content': [
        {'type': 'toolCall', 'id': 'tc9', 'name': 'read', 'arguments': <String, dynamic>{}},
      ],
    });
    r3.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': 'tc9',
      'toolName': 'read',
      'isError': false,
      'result': {
        'content': [
          {'type': 'text', 'text': 'ok'},
          {'type': 'image', 'data': png1x1, 'mimeType': 'image/webp'},
        ],
      },
    });
    final live = r3.msgs.last.blocks.last;
    check(live.output == 'ok' && live.images.length == 1, '实时路径文本+图片并存',
        'out=${live.output} imgs=${live.images.length}');
    check(live.images.single.mime == 'image/webp', '实时路径 mime');
    check(!live.runningTool, '实时路径回填后结束运行态');

    // 坏数据：无 data / 空 data 的 image 块被跳过（不崩、不空块）
    final r4 = ChatReducer();
    r4.absorbMessage({
      'role': 'assistant',
      'content': [
        {'type': 'image', 'mimeType': 'image/png'},
        {'type': 'image', 'data': '', 'mimeType': 'image/png'},
        {'type': 'text', 'text': '仍然有文本'},
      ],
    });
    check(r4.msgs.first.blocks.length == 1 && r4.msgs.first.blocks.first.kind == 'text',
        '无 data / 空 data 的 image 块被跳过');

    // 超限护栏
    final huge = PiImagePart(data: 'A' * (12 * 1024 * 1024), mime: 'image/png');
    check(huge.tooLarge, '>8MB 估算 ⇒ tooLarge（渲染层只说明，不解码）');
    check(!PiImagePart(data: png1x1, mime: 'image/png').tooLarge, '小图不拦');
    check(PiImagePart.fromContent({'type': 'text', 'text': 'x'}) == null, '非图片块 ⇒ null');
  }

  // ── 9. ISSUE-088：带附图消息的回显去重（pi 追加 [Image: …] 注记）──────
  {
    const pend = '（附件：图片 a12c.png，已作为视觉输入）\n\nTranscribe the exact text of the top tool card.';
    const note =
        '\n\n[Image: original 2136x3200, displayed at 1335x2000. Multiply coordinates by 1.60 to map to original image.]';

    // ① 精确匹配仍然有效（回归）
    final a = ChatReducer();
    a.pendingUserEcho.add({'text': pend, 'mode': 'local'});
    final oa = a.handleEvent({
      'type': 'message_start',
      'message': {'role': 'user', 'content': pend},
    });
    check(a.msgs.isEmpty && !oa.structural, '精确匹配仍被跳过（不回归）');

    // ② 带附件：引擎回显 = 本地文本 + pi 的图片注记 ⇒ 必须认作同一条（否则两条气泡）
    final b = ChatReducer();
    b.pendingUserEcho.add({'text': pend, 'mode': 'local'});
    final ob = b.handleEvent({
      'type': 'message_start',
      'message': {'role': 'user', 'content': '$pend$note'},
    });
    check(b.msgs.isEmpty && !ob.structural, 'ISSUE-088：附图消息的引擎回显被认作同一条（无重复气泡）');
    check(b.pendingUserEcho.isEmpty, 'ISSUE-088：匹配后待抑制项被消费');

    // ③ absorb 模式（steer/followUp）带注记同样要吸收
    final c = ChatReducer();
    c.pendingUserEcho.add({'text': pend, 'mode': 'absorb'});
    final oc = c.handleEvent({
      'type': 'message_start',
      'message': {'role': 'user', 'content': '$pend$note'},
    });
    check(c.msgs.length == 1 && oc.structural && oc.scroll, 'ISSUE-088：absorb 模式带注记仍被吸收');

    // ④ 负例：只是「以旧文本开头」的**新**消息不得被吞掉
    final d = ChatReducer();
    d.pendingUserEcho.add({'text': 'hi', 'mode': 'local'});
    final od = d.handleEvent({
      'type': 'message_start',
      'message': {'role': 'user', 'content': 'hi there'},
    });
    check(d.msgs.length == 1 && od.structural, '负例：前缀相同但非图片注记 ⇒ 当作新消息吸收（不误吞）');
    check(d.pendingUserEcho.length == 1, '负例：未消费待抑制项（留给真正的那条回显）');

    final e2 = ChatReducer();
    e2.pendingUserEcho.add({'text': 'hi', 'mode': 'local'});
    e2.handleEvent({
      'type': 'message_start',
      'message': {'role': 'user', 'content': 'hi\nno image note here'},
    });
    check(e2.msgs.length == 1, '负例：换行后不是 [Image: …] ⇒ 也当新消息');
  }

  // ── 10. friendlyError 映射表 ─────────────────────────────────────────
  check(friendlyError(null).contains('未给出具体原因'), '空错误兜底文案');
  check(friendlyError('').contains('未给出具体原因'), '空串兜底');
  check(friendlyError('402 insufficient balance').contains('充值'), '402 → 充值指引');
  check(friendlyError('429 rate limited').contains('限流'), '429 → 限流指引');
  check(friendlyError('503 overloaded').contains('稍后重试'), '5xx → 服务端异常指引');
  check(friendlyError('ETIMEDOUT').contains('网络不可达'), '网络错误 → 网络指引');
  check(friendlyError('某种未知错误 XYZ').startsWith('请求失败。'), '未知错误也有兜底且不吞原文');

  if (failures > 0) {
    print('\nchat_reducer_test: $failures 项失败');
    exit(1);
  }

  // ── N. 用户中止 ⇒ 工具卡显示「已中止」（不被 pi 的 error 上报覆盖）───────
  // 真机依据（v1.2.41）：停止后台运行后 pi 把该工具调用上报为 error，工具卡显示
  // `执行失败 ✗`；设计稿要求灰「已中止」⇒ markRunningToolsAborted 置 flag，
  // 本轮内把 isError 的工具终态改写为 aborted。
  {
    final r = ChatReducer();
    r.handleEvent({'type': 'agent_start'});
    r.handleEvent({
      'type': 'message_update',
      'assistantMessageEvent': {'type': 'toolcall_start', 'contentIndex': 0, 'toolName': 'subagent'},
    });
    final a = r.msgs.last;
    check(a.blocks[0].runningTool, '中止前工具卡在运行');
    r.markRunningToolsAborted();
    check(a.blocks[0].aborted && !a.blocks[0].runningTool, '按停止 ⇒ 立即标记已中止');
    // pi 随后上报 error（真实顺序）
    r.handleEvent({
      'type': 'tool_execution_end',
      'toolCallId': '',
      'toolName': 'subagent',
      'isError': true,
      'result': {'content': 'Request was aborted'},
    });
    check(a.blocks[0].aborted && !a.blocks[0].isError,
        '中止后 pi 报 error ⇒ 仍显示已中止（不显示失败）');
    // 新一轮（先 message_end 收掉本轮 ⇒ 真实轮次边界）⇒ 覆盖失效，普通错误照常显示失败
    r.handleEvent({
      'type': 'message_end',
      'message': {'role': 'assistant', 'content': <Object>[]},
    });
    r.handleEvent({'type': 'agent_settled'});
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
    check(b.isError && !b.aborted, '新轮次的普通错误仍显示失败');
  }
  print('\nchat_reducer_test: 全部通过');
}
