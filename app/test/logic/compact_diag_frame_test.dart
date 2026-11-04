// ISSUE-061 Phase-4 诊断面回归测试：受 flag 门控的 compact 帧落盘。
//
// 原定义：临时落 `compaction_start` / compact response 帧与时间戳，用来区分
// 「请求已到 provider 但无响应」vs「请求发不出去」。phase-84 的教训就是诊断包里
// **一行 compact/abort 都没有**（客户端中止与 provider stall 因此不可分辨）。
//
// 两部分：
//  A. 行为断言：`EngineLog.diagFrameLine` 是纯函数（engine_log.dart 只依赖
//     dart:convert / dart:io）→ 可以直接 import 跑真逻辑：方向 + ISO 时间戳 +
//     type + 原始帧文本 + 时间差，且**先脱敏再落盘**。
//  B. 源码契约：engine_service.dart 里 flag 默认关、从 engine_args.json 读、
//     出帧在 rpc() 落、入帧在 _onLine() 落并带 elapsedMs（传递依赖 flutter，
//     纯 dart VM 不能 import，只能做结构化断言）。
//
// 运行：dart run app/test/logic/compact_diag_frame_test.dart（或 tools/run-logic-tests.ps1）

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

/// 取 [signature] 之后第一个 `{...}` 块（按花括号配平）——即函数体。
/// 先按圆括号配平跳过**参数列表**（`rpc()` 的参数里有 `{Duration timeout = ...}`
/// 这类可选命名参数，直接取第一个 `{` 会拿到参数块而不是函数体）。
String bodyAfter(String src, String signature) {
  final i = src.indexOf(signature);
  if (i < 0) return '';
  final p = src.indexOf('(', i);
  var start = -1;
  if (p >= 0) {
    var d = 0;
    var j = p;
    for (; j < src.length; j++) {
      if (src[j] == '(') {
        d++;
      } else if (src[j] == ')') {
        d--;
        if (d == 0) break;
      }
    }
    start = src.indexOf('{', j);
  } else {
    start = src.indexOf('{', i);
  }
  if (start < 0) return '';
  var depth = 0;
  for (var j = start; j < src.length; j++) {
    final c = src[j];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return src.substring(start, j + 1);
    }
  }
  return '';
}

String readLib(String name) {
  final here = File.fromUri(Platform.script).parent; // app/test/logic
  final cwd = Directory.current.path;
  final candidates = <String>[
    '${here.parent.parent.path}/lib/$name', // app/lib
    '$cwd/app/lib/$name',
    '$cwd/lib/$name',
    '$cwd/pipocket/app/lib/$name',
  ];
  for (final p in candidates) {
    final f = File(p);
    if (f.existsSync()) return f.readAsStringSync();
  }
  failures++;
  print('  FAIL  找不到 lib/$name，尝试过：');
  for (final p in candidates) {
    print('          $p');
  }
  return '';
}

void main() {
  // ── A. 诊断帧行（真逻辑）────────────────────────────────────────────
  // 变异点：把 diagFrameLine 里的 `redactLine(frame)` 换成 `frame`
  // （= 原文落盘）应让下面两项"不落 key"的断言 FAIL。
  final out = EngineLog.diagFrameLine(
    dir: '→',
    at: DateTime.utc(2026, 9, 29, 12, 34, 56, 789),
    type: 'compact',
    frame: '{"type":"compact","customInstructions":"x","apiKey":"topsecret-value"}',
  );
  check(out.startsWith('[diag →]'), '出帧行带方向', out);
  check(out.contains('t=2026-09-29T12:34:56.789Z'), 'ISO 时间戳（毫秒精度）', out);
  check(out.contains('type=compact'), '带 type', out);
  check(out.contains('"type":"compact"'), 'compact 原始帧文本落盘', out);
  check(!out.contains('topsecret-value'), '凭证不落盘（走既有脱敏）', out);
  check(out.contains('"apiKey":"***"'), 'apiKey 值被打码', out);

  final resp = EngineLog.diagFrameLine(
    dir: '←',
    at: DateTime.utc(2026, 9, 29, 12, 35, 45, 12),
    type: 'response',
    frame: '{"success":false,"error":"sk-abcdefghijklmnop"}',
    elapsedMs: 48199,
  );
  check(resp.startsWith('[diag ←]'), '入帧行带方向', resp);
  check(resp.contains('type=response'), '响应帧 type 落盘', resp);
  check(resp.contains('elapsedMs=48199'), '响应行带时间差（elapsedMs）', resp);
  check(!resp.contains('abcdefghijklmnop'), 'sk- token 被打码', resp);
  check(resp.contains('sk-abcd***'), 'sk- token 保留前 5 位便于辨认', resp);

  // ── A2. ISSUE-089：非 sk- 前缀的密钥标识 / 平台标识符也必须脱敏 ─────────
  //
  // 真机样本（2026-10-10，引擎日志实采）：
  //   Moonshot/Kimi 429:  "... org-038d9cf6df854204a9fef58f9e9bd55f <ak-fcqugx8chnc111cfmhd1> is suspended ..."
  //   opencode-go 429:    "... \"metadata\":{\"workspace\":\"wrk_01M2MQTFGAC70S4F1DNB016XFA\", ...}"
  final iss089 = EngineLog.diagFrameLine(
    dir: '←',
    at: DateTime.utc(2026, 10, 10, 3, 0, 38),
    type: 'response',
    frame: '{"error":"Your account org-038d9cf6df854204a9fef58f9e9bd55f '
        '<ak-fcqugx8chnc111cfmhd1> is suspended; workspace wrk_01M2MQTFGAC70S4F1DNB016XFA"}',
  );
  check(!iss089.contains('ak-fcqugx8chnc111cfmhd1'), 'ISSUE-089：ak- 密钥标识被打码', iss089);
  check(iss089.contains('ak-fcqu***'), 'ISSUE-089：ak- 保留前缀+4 位便于辨认', iss089);
  check(!iss089.contains('org-038d9cf6df854204a9fef58f9e9bd55f'), 'ISSUE-089：org- 账号标识被打码', iss089);
  check(iss089.contains('org-***'), 'ISSUE-089：org- 只留前缀', iss089);
  check(!iss089.contains('wrk_01M2MQTFGAC70S4F1DNB016XFA'), 'ISSUE-089：wrk_ 工作区标识被打码', iss089);
  check(iss089.contains('wrk-***'), 'ISSUE-089：wrk_ 只留前缀', iss089);
  // `<id>` 形态：密钥类已在上面被打码（保留前缀）；**裸 id** 走 `<***>`
  final angle = EngineLog.diagFrameLine(
    dir: '←', at: DateTime.utc(2026, 10, 10, 3, 0, 38), type: 'response',
    frame: '{"error":"tenant <abcdef1234567890> rejected"}',
  );
  check(!angle.contains('abcdef1234567890'), 'ISSUE-089：<裸 id> 被打码', angle);
  check(angle.contains('<***>'), 'ISSUE-089：<裸 id> 归一为 <***>', angle);

  // 负例：正常文本不得被误伤（避免把日志打得读不出）
  final neg = EngineLog.diagFrameLine(
    dir: '←',
    at: DateTime.utc(2026, 10, 10, 3, 0, 38),
    type: 'response',
    frame: '{"message":"compaction_start reason=manual user-agent pi/1.0.4 key-value pairs ok"}',
  );
  check(neg.contains('compaction_start'), '负例：普通字段名不被误伤', neg);
  check(neg.contains('user-agent'), '负例：user-agent 这类短词不误伤', neg);
  check(neg.contains('key-value pairs ok'), '负例：短 key-value 不误伤', neg);

  // 无帧文本时不留空壳字段（最小集原则）
  final bare = EngineLog.diagFrameLine(
      dir: '←', at: DateTime.utc(2026, 9, 29, 1, 2, 3), type: 'compaction_start');
  check(!bare.contains('frame='), '无帧文本时不写 frame 字段', bare);
  check(!bare.contains('elapsedMs='), '无时间差时不写 elapsedMs 字段', bare);

  // ── B. 接线（源码契约）──────────────────────────────────────────────
  final es = readLib('engine_service.dart');
  if (es.isEmpty) {
    print('\ncompact_diag_frame_test: 源文件缺失，无法断言');
    exit(1);
  }
  check(es.contains("diagFrames: extra['diagCompactFrames'] == true"), 'flag 默认关（不污染正常日志）');
  check(es.contains("diagFrames: extra['diagCompactFrames'] == true"),
      'flag 从 engine_args.json 读（既有 App 侧机制）');
  check(es.contains('EngineLog.diagFrameLine('), '落盘走 EngineLog.diagFrameLine（含脱敏）');
  check(es.contains("_diagFrameTypes = {'compact', 'abort'}"),
      '门控的帧类型 = compact / abort');

  final rpcBody = bodyAfter(es, 'Future<Map<String, dynamic>> _rpc(');
  check(rpcBody.isNotEmpty, '本代 _rpc() 可定位');
  check(rpcBody.contains('_diagFrame('), '出帧：rpc() 落「请求已发出」这一刻');
  check(rpcBody.contains('diagSentAt[id] = DateTime.now()'), '出帧：记发出时刻供时间差');

  final onLineBody = bodyAfter(es, 'void _onLine(');
  check(onLineBody.isNotEmpty, '_onLine() 可定位');
  check(onLineBody.contains("_diagFrame('←', 'response'"), '入帧：compact/abort 响应帧落盘');
  check(onLineBody.contains('elapsedMs'), '入帧：响应帧带 elapsedMs（与出帧的时间差）');
  check(onLineBody.contains("contains('compact')"),
      '入帧：pi 侧 compaction 事件帧也落（如 compaction_start）');

  if (failures > 0) {
    print('\ncompact_diag_frame_test: $failures 项失败');
    exit(1);
  }
  print('\ncompact_diag_frame_test: 全部通过');
}
