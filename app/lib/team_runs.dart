/// 团队页的纯逻辑（D26 阶段 3）：从会话消息里提取**委派运行**并归纳状态。
///
/// **本文件不 import flutter**（同 `chat_reducer.dart` 的硬约束，见 ISSUE-033）：
/// 本机 `flutter test` 起不来，自动化断言走 `app/test/logic/*_test.dart` 纯 dart 脚本。
///
/// 数据来源（全部是 App 已持有的真实帧）：
/// - `subagent` 工具卡：`ChatBlock(kind: 'tool', toolName: 'subagent')`，其 `args` 是工具入参 JSON、
///   `output` 是子代理返回文本、`seconds` 是时长、`runningTool`/`isError`/`aborted` 是状态位；
/// - 成本/上下文：页面已有的 `get_session_stats` 快照（不在本文件内，由 UI 直接读）。
///
/// 为什么不从扩展的 run artifacts 取：pi 1.0.4 的 RPC **不回吐扩展命令的文本输出**，
/// 而 run 目录在 App 私有路径、格式随扩展版本变化（阶段 1/2 实测，见 RESEARCH R18）。
/// 工具卡是 App 侧唯一稳定、逐帧可靠的数据面。
library;

import 'dart:convert';

import 'chat_reducer.dart';

/// 一次委派运行的可渲染快照。
class TeamRun {
  const TeamRun({
    required this.agent,
    required this.task,
    required this.status,
    required this.seconds,
    required this.output,
    required this.isAsync,
    required this.hasOutput,
  });

  /// 子代理名（`args.agent`）；解析不到时为空串，UI 显示「子代理」。
  final String agent;

  /// 任务摘要（`args.task`，已压平空白并截断）。
  final String task;

  /// 运行态文案：`运行中` / `成功` / `失败` / `已中止`。
  final String status;

  /// 时长（如 `1.2s`）；未知为空串。
  final String seconds;

  /// 子代理返回文本（可能为空）。
  final String output;

  /// 入参里 `async: true`（Android 上这类调用必然失败，UI 需要标注）。
  final bool isAsync;

  /// 是否有可展示的结果文本。
  final bool hasOutput;

  /// 状态是否为失败类（UI 取色用）。
  bool get failed => status == '失败';
  bool get running => status == '运行中';
  bool get aborted => status == '已中止';

  /// 列表副标题：`async（后台运行） · 任务 · 时长`（空段自动省略）。
  ///
  /// 标注**前置**：任务文本很长时 ListTile 会截断，若把 async 放在末尾，真机几乎看不到（v1.2.47 实测）。
  String get subtitle {
    final parts = <String>[
      if (isAsync) 'async（后台运行）',
      if (task.isNotEmpty) task,
      if (seconds.isNotEmpty) seconds,
    ];
    return parts.isEmpty ? '（无任务描述）' : parts.join(' · ');
  }
}

/// 任务摘要截断长度（列表一行放得下；完整任务在结果弹窗里不再重复）。
const int teamTaskMaxChars = 80;

/// 从消息序列里按时间顺序提取全部 `subagent` 运行。
List<TeamRun> teamRuns(List<ChatMessage> msgs) {
  final out = <TeamRun>[];
  for (final m in msgs) {
    for (final b in m.blocks) {
      if (b.kind != 'tool' || b.toolName != 'subagent') continue;
      final args = _parseArgs(b.args);
      final agent = (args['agent'] ?? '').toString().trim();
      final task = _oneLine((args['task'] ?? '').toString());
      final isAsync = args['async'] == true;
      out.add(TeamRun(
        agent: agent,
        task: task.length > teamTaskMaxChars
            ? '${task.substring(0, teamTaskMaxChars)}…'
            : task,
        status: b.runningTool
            ? '运行中'
            : b.aborted
                ? '已中止'
                : b.isError
                    ? '失败'
                    : '成功',
        seconds: (b.seconds ?? '').trim(),
        output: b.output,
        isAsync: isAsync,
        hasOutput: b.output.trim().isNotEmpty,
      ));
    }
  }
  return out;
}

/// 归纳计数：`成功 n · 失败 n · 运行中 n`（只列非零项；全零给「本次会话暂无委派」）。
String teamRunSummary(List<TeamRun> runs) {
  if (runs.isEmpty) return '本次会话暂无委派';
  final ok = runs.where((r) => r.status == '成功').length;
  final fail = runs.where((r) => r.status == '失败').length;
  final run = runs.where((r) => r.status == '运行中').length;
  final abort = runs.where((r) => r.status == '已中止').length;
  final parts = <String>[
    if (ok > 0) '成功 $ok',
    if (fail > 0) '失败 $fail',
    if (abort > 0) '已中止 $abort',
    if (run > 0) '运行中 $run',
  ];
  return parts.isEmpty ? '本次会话暂无委派' : parts.join(' · ');
}

/// 单次运行的标题：`scout` → `scout`；解析不到 agent ⇒ 「子代理」。
String teamRunTitle(TeamRun r) => r.agent.isEmpty ? '子代理' : r.agent;

Map<String, dynamic> _parseArgs(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return const {};
  try {
    final v = jsonDecode(s);
    if (v is Map) return v.cast<String, dynamic>();
    return const {};
  } catch (_) {
    // 工具卡的 args 可能是被截断的预览文本 ⇒ 解析失败按「无入参」处理（UI 用兜底标题）。
    return const {};
  }
}

String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
