// 团队页纯逻辑测试（D26 阶段 3）：team_runs.dart 的解析/状态/归纳。
//
// 运行：`pipocket/tools/run-logic-tests.ps1`（枚举 app/test/logic/*_test.dart）。
import '../../lib/chat_reducer.dart';
import '../../lib/team_runs.dart';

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

ChatMessage _msgWithTool({
  required String name,
  String args = '',
  String output = '',
  String? seconds,
  bool running = false,
  bool error = false,
  bool aborted = false,
}) {
  final m = ChatMessage('assistant');
  final b = ChatBlock('tool')
    ..toolName = name
    ..args = args
    ..output = output
    ..runningTool = running
    ..isError = error
    ..aborted = aborted
    ..seconds = seconds;
  m.blocks.add(b);
  return m;
}

void main() {
  print('team_runs_test:');

  // ① 无委派
  _check(teamRuns(<ChatMessage>[]).isEmpty, '空消息 → 无运行');
  _check(teamRunSummary(const []).contains('暂无委派'), '空摘要文案');

  // ② 成功运行：agent/task/状态/时长
  final ok = _msgWithTool(
    name: 'subagent',
    args: '{"agent":"scout","task":"Recon ./fx2 read-only","async":false}',
    output: 'FX2-MARKER-ONE-1122',
    seconds: '1.2s',
  );
  final runs = teamRuns([ok]);
  _check(runs.length == 1, '提取 1 条运行', '${runs.length}');
  _check(runs.first.agent == 'scout', 'agent 解析', runs.first.agent);
  _check(runs.first.task == 'Recon ./fx2 read-only', 'task 解析', runs.first.task);
  _check(runs.first.status == '成功', '状态=成功', runs.first.status);
  _check(runs.first.seconds == '1.2s', '时长', runs.first.seconds);
  _check(runs.first.hasOutput, '有结果文本');
  _check(!runs.first.isAsync, 'async=false 不标记');
  _check(teamRunTitle(runs.first) == 'scout', '标题=scout');
  _check(runs.first.subtitle.contains('1.2s'), '副标题带时长', runs.first.subtitle);

  // ③ 运行中 / 失败 / 已中止三态
  final running = teamRuns([_msgWithTool(name: 'subagent', args: '{"agent":"worker"}', running: true)]);
  _check(running.first.status == '运行中', '运行中状态', running.first.status);
  final failed = teamRuns([_msgWithTool(name: 'subagent', args: '{"agent":"worker"}', error: true)]);
  _check(failed.first.status == '失败', '失败状态', failed.first.status);
  final aborted = teamRuns([_msgWithTool(name: 'subagent', args: '{"agent":"worker"}', aborted: true)]);
  _check(aborted.first.status == '已中止', '已中止状态', aborted.first.status);

  // ④ async:true 标注（Android 上必然失败，UI 要提示）
  final async = teamRuns([_msgWithTool(name: 'subagent', args: '{"agent":"scout","async":true}')]);
  _check(async.first.isAsync, 'async=true 标记');
  _check(async.first.subtitle.contains('async'), '副标题标注 async', async.first.subtitle);

  // ⑤ 坏 args（截断预览）→ 兜底而不抛异常
  final bad = teamRuns([_msgWithTool(name: 'subagent', args: '{"agent":"scout","task":"x', output: 'r')]);
  _check(bad.length == 1, '坏 args 仍产生 1 条');
  _check(bad.first.agent.isEmpty, '坏 args ⇒ agent 空（UI 兜底「子代理」）', bad.first.agent);
  _check(teamRunTitle(bad.first) == '子代理', '兜底标题');

  // ⑥ 非 subagent 工具被忽略；同消息多块按顺序
  final mixed = ChatMessage('assistant');
  mixed.blocks.add(ChatBlock('tool')..toolName = 'bash'..output = 'x');
  mixed.blocks.add(ChatBlock('tool')..toolName = 'subagent'..args = '{"agent":"a"}'..output = '1');
  mixed.blocks.add(ChatBlock('text')..text = 'hello');
  mixed.blocks.add(ChatBlock('tool')..toolName = 'subagent'..args = '{"agent":"b"}'..output = '2');
  final mixedRuns = teamRuns([mixed]);
  _check(mixedRuns.length == 2, '仅提取 subagent（2 条）', '${mixedRuns.length}');
  _check(mixedRuns[0].agent == 'a' && mixedRuns[1].agent == 'b', '保持消息内顺序');

  // ⑦ 任务摘要截断
  final longTask = 'x' * (teamTaskMaxChars + 40);
  final cut = teamRuns([_msgWithTool(name: 'subagent', args: '{"agent":"s","task":"$longTask"}')]);
  _check(cut.first.task.length == teamTaskMaxChars + 1 && cut.first.task.endsWith('…'),
      '超长任务截断到 $teamTaskMaxChars+…', '${cut.first.task.length}');

  // ⑧ 归纳计数
  final sum = teamRunSummary([
    ...teamRuns([ok]),
    ...failed,
    ...running,
    ...aborted,
  ]);
  _check(sum.contains('成功 1') && sum.contains('失败 1') && sum.contains('运行中 1') && sum.contains('已中止 1'),
      '归纳计数四态齐全', sum);

  print('team_runs_test: $_pass 通过 / $_fail 失败');
  if (_fail > 0) throw StateError('team_runs_test 有 $_fail 条断言失败');
}
