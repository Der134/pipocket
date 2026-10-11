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

  bool get running => state == '运行中';

  /// 列表标题：短 id + mode（`a1b3ef95 · single`）。
  String get title => '${shortId(runId)}${mode.isEmpty ? '' : ' · $mode'}';

  /// 副标题：状态 · 时长 · 任务摘要。
  String get subtitle {
    final parts = <String>[
      state,
      if (duration.isNotEmpty) duration,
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
AsyncRun? parseAsyncRun({
  required String runId,
  String? logText,
  String? terminalText,
  String? outputText,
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
  final state = _state(logText, terminalText);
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
  );
}

/// 按开始时间倒序（新的在前）；无时间的排最后仍保持稳定顺序。
List<AsyncRun> sortAsyncRuns(List<AsyncRun> runs) {
  final copy = [...runs];
  copy.sort((a, b) {
    final ka = a.started.isEmpty ? '' : a.started;
    final kb = b.started.isEmpty ? '' : b.started;
    return kb.compareTo(ka);
  });
  return copy;
}

/// 汇总文案：`2 运行中 · 5 已完成`。
String asyncRunSummary(List<AsyncRun> runs) {
  if (runs.isEmpty) return '暂无后台运行';
  final running = runs.where((r) => r.state == '运行中').length;
  final done = runs.where((r) => r.state == '已完成').length;
  final bad = runs.where((r) => r.state == '异常').length;
  final parts = <String>[
    if (running > 0) '$running 运行中',
    if (done > 0) '$done 已完成',
    if (bad > 0) '$bad 异常',
  ];
  return parts.isEmpty ? '暂无后台运行' : parts.join(' · ');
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

/// 运行状态判定（2026-10-11 真机修正）。
///
/// 为什么不能只看 `process-terminal.json`（真机踩过）：该文件**在运行早期就会写出**
/// `{"state":"unknown","reason":"runner-candidate-missing"}` 之类的中间态，若把 unknown 判成「异常」，
/// 正在跑的后台运行就永远显示不出「运行中」行 ⇒ 停止/steer 按钮不可达（本轮真机实测）。
///
/// 判据顺序：
/// 1. `subagent-log-<id>.md` 有 `Ended:`/`Duration:` ⇒ **已完成**（扩展在收尾时写这份人类可读摘要）；
/// 2. `process-terminal.json` = `observed` ⇒ 结束：`exitCode != 0` 记 **异常**，否则 **已完成**；
/// 3. 其余（文件缺失、`unknown`、半写入 JSON）⇒ **运行中**（收尾后会自动转成终态）。
String _state(String? logText, String? terminalText) {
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
      return '运行中';
    }
  } catch (_) {
    return '运行中';
  }
  return '运行中';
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
