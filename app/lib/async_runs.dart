/// 后台（异步）子代理运行的数据面（D26 后续）：解析 pi-subagents 的 run 目录。
///
/// **本文件不 import flutter**（同 `chat_reducer.dart` 的硬约束，见 ISSUE-033）。
///
/// 数据来源（FACT，2026-10-11 引擎进程内探针实测）：run 产物落在 App 私有 cache
/// `<cache>/pi-subagents-uid-<uid>/async-subagent-runs/<runId>/`，其中
/// - `subagent-log-<runId>.md`：Mode / CWD / Started / Ended / Duration（人类可读摘要）；
/// - `process-terminal.json`：`{state:"observed"|"unknown", reason?}`（进程是否已终结）；
/// - `output-0.log`：子代理任务与输出正文。
/// App 与扩展同 uid ⇒ 这些文件**可直接读**（不需要 adb、不花 token）。
library;

import 'dart:convert';

/// 一次后台运行的渲染快照。
class AsyncRun {
  const AsyncRun({
    required this.runId,
    required this.mode,
    required this.started,
    required this.ended,
    required this.duration,
    required this.state,
    required this.task,
    required this.output,
    this.cost = 0,
    this.hasCost = false,
    this.dirPath = '',
    this.sessionPath = '',
  });

  /// run id（= 目录名，UUID）。
  final String runId;

  /// `single` / `parallel` / `chain` 等。
  final String mode;

  /// ISO 起始时间（可能为空串）。
  final String started;

  /// ISO 结束时间（可能为空串）。
  final String ended;

  /// 人类可读时长（如 `7.3s`；可能为空串）。
  final String duration;

  /// 状态文案：`运行中` / `已完成` / `异常`。
  final String state;

  /// 子代理任务首行（来自 `output-0.log` 的 `Task:` 行；可能为空）。
  final String task;

  /// 子代理输出正文（可能为空）。
  final String output;

  /// 该 run 的子会话费用（美元）；[hasCost] = false 时不可用。
  final double cost;
  final bool hasCost;

  /// run 目录绝对路径（清理入口用）。
  final String dirPath;

  /// 子会话 JSONL 路径（费用扫描用；可能为空）。
  final String sessionPath;

  bool get running => state == '运行中';

  /// 是否「可能还活着」——只有这类行才给停止/steer（僵尸 run 上点停止毫无作用，真机踩过）。
  bool get live => state == '运行中' || state == '启动中';

  /// 是否可清理：既不活着、也不是正常完成的 run（僵尸/状态未知）。
  bool get cleanable => !live && (state == '已失效' || state == '状态未知');

  /// 费用文案（复用 [formatCost] 口径：`< $0.01` / `$0.42` / `—`）。
  String get costText {
    if (!hasCost) return '';
    if (cost <= 0) return '\$0.00';
    if (cost < 0.01) return '<\$0.01';
    return '\$${cost.toStringAsFixed(2)}';
  }

  /// 列表标题：短 id + mode（`a1b3ef95 · single`）。
  String get title => '${shortId(runId)}${mode.isEmpty ? '' : ' · $mode'}';

  /// 副标题：状态 · 时长 · 费用 · 任务摘要。
  String get subtitle {
    final parts = <String>[
      state,
      if (duration.isNotEmpty) duration,
      if (costText.isNotEmpty) costText,
      if (task.isNotEmpty) task,
    ];
    return parts.isEmpty ? '（无信息）' : parts.join(' · ');
  }
}

/// run id 前 8 位（列表里够用；完整 id 在结果弹窗/停止命令里用）。
String shortId(String runId) =>
    runId.length > 8 ? runId.substring(0, 8) : runId;

/// 输出正文的渲染上限（列表 + 弹窗都不至于卡）。
const int asyncOutputMaxChars = 6000;

/// 从三个文件的原文解析一次运行；三者都拿不到 ⇒ null。
///
/// [ageSeconds] = 该 run 目录的年龄（秒），用于把长期停在「启动中」的僵尸 run 判为「已失效」。
AsyncRun? parseAsyncRun({
  required String runId,
  String? logText,
  String? terminalText,
  String? outputText,
  int? ageSeconds,
  double cost = 0,
  bool hasCost = false,
  String dirPath = '',
}) {
  if ((logText ?? '').isEmpty &&
      (terminalText ?? '').isEmpty &&
      (outputText ?? '').isEmpty) {
    return null;
  }
  final mode = _field(logText, 'Mode');
  final started = _field(logText, 'Started');
  final ended = _field(logText, 'Ended');
  final duration = _field(logText, 'Duration');
  final state = _state(logText, terminalText, ageSeconds: ageSeconds);
  final (task, output) = _taskAndOutput(outputText ?? '');
  return AsyncRun(
    runId: runId,
    mode: mode,
    started: started,
    ended: ended,
    duration: duration,
    state: state,
    task: task,
    output: output,
    cost: cost,
    hasCost: hasCost,
    dirPath: dirPath,
    sessionPath: _field(logText, 'Session'),
  );
}

/// 排序：**运行中置顶**，其余按开始时间倒序（新的在前）；无时间的排最后。
///
/// 为什么运行中必须置顶（真机踩过）：运行中的 run 还没写 `subagent-log`（没有 Started），
/// 若只按 started 排序它会被排到**列表末位**——面板是滚动列表，uiautomator 只暴露可视节点，
/// 结果「运行中的行」连自动化都看不见，用户也要滚到底才能找到最该操作的那一行。
List<AsyncRun> sortAsyncRuns(List<AsyncRun> runs) {
  final copy = [...runs];
  copy.sort((a, b) {
    if (a.live != b.live) return a.live ? -1 : 1;
    final ka = a.started.isEmpty ? '' : a.started;
    final kb = b.started.isEmpty ? '' : b.started;
    return kb.compareTo(ka);
  });
  return copy;
}

/// 汇总文案：`2 运行中 · 1 启动中 · 5 已完成 · 3 已失效`（另附可用的后台总花费）。
String asyncRunSummary(List<AsyncRun> runs) {
  if (runs.isEmpty) return '暂无后台运行';
  int n(String s) => runs.where((r) => r.state == s).length;
  final parts = <String>[
    if (n('运行中') > 0) '${n('运行中')} 运行中',
    if (n('启动中') > 0) '${n('启动中')} 启动中',
    if (n('已完成') > 0) '${n('已完成')} 已完成',
    if (n('异常') > 0) '${n('异常')} 异常',
    if (n('已失效') > 0) '${n('已失效')} 已失效',
    if (n('状态未知') > 0) '${n('状态未知')} 状态未知',
  ];
  final cost = asyncRunCostText(runs);
  final head = parts.isEmpty ? '暂无后台运行' : parts.join(' · ');
  return cost.isEmpty ? head : '$head · 合计 $cost';
}

/// 后台运行费用合计（只统计有 cost 的 run）；无数据 ⇒ 空串。
String asyncRunCostText(List<AsyncRun> runs) {
  final withCost = runs.where((r) => r.hasCost).toList();
  if (withCost.isEmpty) return '';
  final sum = withCost.fold<double>(0, (a, r) => a + r.cost);
  if (sum <= 0) return '\$0.00';
  if (sum < 0.01) return '<\$0.01';
  return '\$${sum.toStringAsFixed(2)}';
}

/// 一次**跨会话历史委派**（来源：`async-subagent-results/foreground-history.json`）。
class HistoryRun {
  const HistoryRun({
    required this.agent,
    required this.task,
    required this.status,
    required this.durationText,
    required this.whenText,
  });

  final String agent;
  final String task;

  /// `成功` / `失败` / `已停止` / `已超时` / `已中断`。
  final String status;
  final String durationText;
  final String whenText;

  String get title => agent.isEmpty ? '子代理' : agent;
}

/// 解析历史委派文件（**宽松**：字段缺失/形状变化都不抛异常）。
///
/// 真实形状（回源 `src/runs/shared/run-history.d.ts` 的 `RunEntry` + 真机文件头）：
/// `{version, runs:[{agent, task, ts, status:"ok"|"error", outcome?, duration, exit}]}`；
/// 真机文件里还混有 `{runId, mode, cwd, sessionId}` 形状的条目 —— 两者都接受。
List<HistoryRun> parseForegroundHistory(String? jsonText, {int limit = 12}) {
  final text = (jsonText ?? '').trim();
  if (text.isEmpty) return const [];
  dynamic decoded;
  try {
    decoded = jsonDecode(text);
  } catch (_) {
    return const [];
  }
  if (decoded is! Map) return const [];
  final rawRuns = decoded['runs'];
  if (rawRuns is! List) return const [];
  final out = <HistoryRun>[];
  for (final raw in rawRuns) {
    if (raw is! Map) continue;
    final agent = '${raw['agent'] ?? ''}'.trim();
    final task = _oneLine('${raw['task'] ?? ''}');
    final durationMs = raw['duration'];
    final ts = raw['ts'];
    final status = _historyStatus('${raw['status'] ?? ''}', '${raw['outcome'] ?? ''}');
    if (agent.isEmpty && task.isEmpty && raw['runId'] == null) continue;
    out.add(HistoryRun(
      agent: agent.isEmpty && raw['runId'] != null ? 'run ${shortId('${raw['runId']}')}' : agent,
      task: task.length > 90 ? '${task.substring(0, 90)}…' : task,
      status: status,
      durationText: durationMs is num
          ? '${(durationMs / 1000).toStringAsFixed(1)}s'
          : '',
      whenText: ts is num
          ? DateTime.fromMillisecondsSinceEpoch(ts.toInt()).toLocal().toString().substring(5, 16)
          : '',
    ));
    if (out.length >= limit) break;
  }
  return out;
}

/// 压平空白（历史条目的任务文本可能多行）。
String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

String _historyStatus(String status, String outcome) {
  if (outcome == 'stopped') return '已停止';
  if (outcome == 'timed_out') return '已超时';
  if (outcome == 'interrupted') return '已中断';
  if (status == 'ok' || outcome == 'completed') return '成功';
  if (status == 'error' || outcome == 'failed') return '失败';
  return status.isEmpty ? '未知' : status;
}

/// `- **Field:** value` → `value`。
String _field(String? text, String name) {
  if (text == null || text.isEmpty) return '';
  for (final line in const LineSplitter().convert(text)) {
    final t = line.trim();
    final prefix = '- **$name:**';
    if (t.startsWith(prefix)) return t.substring(prefix.length).trim();
  }
  return '';
}

/// 运行状态判定（2026-10-11 真机修正 ×2）。
///
/// 为什么不能只看 `process-terminal.json`（真机踩过两次）：
/// ① 该文件**在运行早期就会写出** `{"state":"unknown","reason":"runner-candidate-missing"}`
///    或 `{"state":"pending"}`——把它们一律判成「运行中」，会让**从未启动起来的僵尸 run**
///    永久显示为「运行中」（真机：点击停止对它毫无作用，因为根本没有进程可停）；
/// ② 反过来只凭它就判失败，又会让真正在跑的 run 显示成「异常」。
///
/// 判据顺序：
/// 1. `subagent-log-<id>.md` 有 `Ended:`/`Duration:` ⇒ **已完成**（扩展收尾才写这份摘要）；
/// 2. 没有 terminal 文件 ⇒ **运行中**（运行器还没写终结标记）；
/// 3. `observed` ⇒ `exitCode != 0` 记 **异常**，否则 **已完成**；
/// 4. `pending` ⇒ **启动中**；超过 [staleAfterSeconds] 仍未前进 ⇒ **已失效**（僵尸）；
/// 5. 其它（`unknown`/半写入）⇒ **状态未知**。
String _state(String? logText, String? terminalText,
    {int? ageSeconds, int staleAfterSeconds = 300}) {
  final ended = _field(logText, 'Ended');
  final duration = _field(logText, 'Duration');
  if (ended.isNotEmpty || duration.isNotEmpty) return '已完成';
  final t = (terminalText ?? '').trim();
  if (t.isEmpty) return '运行中';
  try {
    final m = jsonDecode(t);
    if (m is Map) {
      final s = '${m['state'] ?? ''}';
      if (s == 'observed') {
        final inst = m['instances'];
        if (inst is List && inst.isNotEmpty && inst.first is Map) {
          final code = (inst.first as Map)['exitCode'];
          if (code is int && code != 0) return '异常';
        }
        return '已完成';
      }
      if (s == 'pending') {
        if (ageSeconds != null && ageSeconds > staleAfterSeconds) return '已失效';
        return '启动中';
      }
      return '状态未知';
    }
  } catch (_) {
    return '状态未知';
  }
  return '状态未知';
}

/// `output-0.log` ⇒（任务首行, 输出正文）。
(String, String) _taskAndOutput(String text) {
  if (text.trim().isEmpty) return ('', '');
  final lines = const LineSplitter().convert(text);
  var task = '';
  var bodyStart = 0;
  for (var i = 0; i < lines.length; i++) {
    final t = lines[i].trim();
    if (t.startsWith('Task:')) {
      task = t.substring(5).trim();
      bodyStart = i + 1;
      break;
    }
  }
  final body = lines.sublist(bodyStart).join('\n').trim();
  return (
    task.length > 120 ? '${task.substring(0, 120)}…' : task,
    body.length > asyncOutputMaxChars
        ? '${body.substring(0, asyncOutputMaxChars)}\n…（已截断）'
        : body,
  );
}
