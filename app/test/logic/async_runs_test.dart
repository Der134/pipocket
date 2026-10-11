// 后台运行数据面测试（D26 后续）：async_runs.dart 的解析/状态/排序/汇总。
// 运行：`pipocket/tools/run-logic-tests.ps1`（枚举 app/test/logic/*_test.dart）。
import '../../lib/async_runs.dart';

int _pass = 0;
int _fail = 0;

void _check(bool ok, String label, [String extra = '']) {
  if (ok) {
    _pass++;
    print('  PASS  $label');
  } else {
    _fail++;
    print('  FAIL  $label${extra.isEmpty ? '' : '  → $extra'}');
  }
}

const _log = '''
# Subagent run a1b3ef95-986f-4752-a0a5-1d0a75a42de7

- **Mode:** single
- **CWD:** /storage/emulated/0/pi agent/default
- **Started:** 2026-10-11T03:46:22.523Z
- **Ended:** 2026-10-11T03:46:29.871Z
- **Duration:** 7.3s
- **Session:** /data/user/0/com.pipocket.pipoc/files/pihome/sessions/x.jsonl
''';

const _terminalDone = '{"version":1,"state":"observed","runId":"a1b3ef95","observedAt":1791690389912}';
const _terminalUnknown = '{"version":1,"state":"unknown","reason":"runner-candidate-missing"}';

const _output = '''
Task: Read-only reconnaissance of ./fx6 directory. Read the 2 files.
---
**Output:**
bg1.txt -> FX6-MARKER-BG-ONE-4141
bg2.txt -> FX6-MARKER-BG-TWO-5252
''';

/// 运行中的日志形态：扩展刚起就写了 Mode/CWD/Started，**还没有 Ended/Duration**。
const _logRunning = '''
# Subagent run r1

- **Mode:** single
- **CWD:** /storage/emulated/0/pi agent/default
- **Started:** 2026-10-11T04:09:00.000Z
- **Session:** /data/user/0/com.pipocket.pipoc/files/pihome/sessions/x.jsonl
''';

void main() {
  print('async_runs_test:');

  // ① 三个文件全空 ⇒ null
  _check(parseAsyncRun(runId: 'x') == null, '全空 ⇒ null');

  // ② 已完成的运行：字段解析
  final done = parseAsyncRun(
    runId: 'a1b3ef95-986f-4752-a0a5-1d0a75a42de7',
    logText: _log,
    terminalText: _terminalDone,
    outputText: _output,
  )!;
  _check(done.mode == 'single', 'mode 解析', done.mode);
  _check(done.started == '2026-10-11T03:46:22.523Z', 'started 解析', done.started);
  _check(done.ended == '2026-10-11T03:46:29.871Z', 'ended 解析', done.ended);
  _check(done.duration == '7.3s', 'duration 解析', done.duration);
  _check(done.state == '已完成', 'terminal observed ⇒ 已完成', done.state);
  _check(!done.running, '已完成不是 running');
  _check(done.task.startsWith('Read-only reconnaissance'), 'task 解析', done.task);
  _check(done.output.contains('FX6-MARKER-BG-ONE-4141'), 'output 含标记');
  _check(done.title == 'a1b3ef95 · single', '标题=短id · mode', done.title);
  _check(done.subtitle.contains('已完成') && done.subtitle.contains('7.3s'), '副标题含状态与时长', done.subtitle);
  _check(shortId('abc') == 'abc', '短 id 不截断短串');

  // ③ 运行中：日志里**只有 Started、没有 Ended/Duration**，且 terminal 文件还不在
  final running = parseAsyncRun(runId: 'r1', logText: _logRunning, outputText: _output)!;
  _check(running.state == '运行中', 'log 无 Ended + terminal 缺失 ⇒ 运行中', running.state);
  _check(running.running, 'running 标记');

  // ④ terminal unknown ⇒ 运行中（真机修正：unknown 是早期中间态，不代表失败；
  //    判成异常会让「运行中」行永不出现 ⇒ 停止/steer 按钮不可达）
  final bad = parseAsyncRun(runId: 'r2', logText: _log, terminalText: _terminalUnknown)!;
  _check(bad.state == '已完成', 'log 有 Ended ⇒ 已完成（优先于 terminal）', bad.state);
  final unknownNoLog = parseAsyncRun(runId: 'r2b', terminalText: _terminalUnknown)!;
  _check(unknownNoLog.state == '状态未知', 'terminal unknown 且无 log ⇒ 状态未知', unknownNoLog.state);

  // ④b observed + 非零退出码 ⇒ 异常
  // ④d pending ⇒ 启动中；超过阈值 ⇒ 已失效；unknown ⇒ 状态未知（真机僵尸 run 修正）
  final pend = parseAsyncRun(runId: 'r2e', terminalText: '{"state":"pending"}')!;
  _check(pend.state == '启动中', 'pending ⇒ 启动中', pend.state);
  _check(pend.live, '启动中也算 live（可能还活着，给停止/steer）');
  final stale = parseAsyncRun(runId: 'r2f', terminalText: '{"state":"pending"}', ageSeconds: 3600)!;
  _check(stale.state == '已失效', 'pending 超时 ⇒ 已失效', stale.state);
  _check(!stale.live, '已失效不给停止/steer');
  final unknown = parseAsyncRun(runId: 'r2g', terminalText: _terminalUnknown)!;
  _check(unknown.state == '状态未知', 'unknown ⇒ 状态未知（不再冒充运行中）', unknown.state);
  _check(!unknown.live, '状态未知不算 live');

  // ④e unknown + 有 log 的 Ended ⇒ 仍按已完成（日志优先）
  final unknownDone = parseAsyncRun(runId: 'r2h', logText: _log, terminalText: _terminalUnknown)!;
  _check(unknownDone.state == '已完成', 'log Ended 优先于 terminal unknown', unknownDone.state);
  final crash = parseAsyncRun(
    runId: 'r2c',
    terminalText: '{"state":"observed","instances":[{"kind":"runner","exitCode":2}]}',
  )!;
  _check(crash.state == '异常', 'observed + exitCode!=0 ⇒ 异常', crash.state);

  // ④c observed + exitCode 0 ⇒ 已完成
  final ok0 = parseAsyncRun(
    runId: 'r2d',
    terminalText: '{"state":"observed","instances":[{"kind":"runner","exitCode":0}]}',
  )!;
  _check(ok0.state == '已完成', 'observed + exitCode 0 ⇒ 已完成', ok0.state);

  // ⑤ terminal 半写入（坏 JSON）⇒ 当作运行中（下一轮刷新给终态）
  final half = parseAsyncRun(runId: 'r3', terminalText: '{"version":1,"state":"obs')!;
  _check(half.state == '状态未知', '坏 JSON ⇒ 状态未知', half.state);

  // ⑥ 只有 output 也能成行（日志缺失）
  final onlyOut = parseAsyncRun(runId: 'r4', outputText: _output)!;
  _check(onlyOut.task.startsWith('Read-only'), '仅 output：task 仍解析');
  _check(onlyOut.mode.isEmpty && onlyOut.duration.isEmpty, '仅 output：其余字段为空');

  // ⑦ 排序：运行中置顶；其余按 started 倒序（running 的 Started 最新，但置顶规则优先）
  final sorted = sortAsyncRuns([done, running, bad]);
  _check(sorted.first.running, '运行中置顶', sorted.map((r) => r.state).join(' | '));
  final sorted2 = sortAsyncRuns([done, bad]);
  _check(sorted2.first.started == done.started && sorted2[1].started == bad.started,
      '无运行时按 started 倒序', sorted2.map((r) => r.started).join(' | '));

  // ⑧ 汇总（done=已完成、unknownNoLog=运行中、bad=已完成 ⇒ 1 运行中 · 2 已完成）
  _check(asyncRunSummary(const []).contains('暂无'), '空汇总文案');
  _check(asyncRunSummary([done, unknownNoLog, bad]) == '2 已完成 · 1 状态未知',
      '汇总计数', asyncRunSummary([done, unknownNoLog, bad]));

  // ⑨ 输出超长截断
  final big = parseAsyncRun(runId: 'r5', outputText: 'Task: t\n${'x' * (asyncOutputMaxChars + 500)}')!;
  _check(big.output.length <= asyncOutputMaxChars + 20 && big.output.contains('已截断'),
      '输出超长截断', '${big.output.length}');

  print('async_runs_test: $_pass 通过 / $_fail 失败');
  if (_fail > 0) throw StateError('async_runs_test 有 $_fail 条断言失败');
}
