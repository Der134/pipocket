/// P3 聊天页（ISSUE-019 接线）：由引擎事件流驱动，流式组装思考/正文/工具卡。
/// 事件语义依据 docs/rpc-probe.md 实测：message_update 的 delta 覆盖式组装，
/// message_end 为权威终稿；agent_settled 表示一轮结束并刷新统计。
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import 'engine_service.dart';
import 'session_manager.dart';
import 'settings_manager.dart';
import 'widgets.dart';

/// 一条渲染块（与 pi 的 content 块一一对应）
class _Blk {
  String kind; // text | thinking | tool
  String text = '';
  String toolName = '';
  String args = '';
  String output = '';
  String? seconds;
  bool runningTool = false;
  bool isError = false;
  _Blk(this.kind);
}

class _Msg {
  final String role; // user | assistant
  final List<_Blk> blocks = [];
  _Msg(this.role);
}

/// 错误卡（ISSUE-022）：pi 的请求失败原本被静默丢弃，这里明确渲染出来。
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.danger.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.danger.withValues(alpha: .45)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, size: 18, color: p.danger),
        const SizedBox(width: 9),
        Expanded(
          child: SelectableText(text,
              style: TextStyle(fontSize: 13.5, height: 1.65, color: p.onSurface)),
        ),
      ]),
    );
  }
}
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _svc = EngineService.instance;
  final _sess = SessionManager.instance;
  final _input = TextEditingController();
  final _listCtrl = ScrollController();
  StreamSubscription<Map<String, dynamic>>? _sub;

  final List<_Msg> _msgs = [];
  bool _streaming = false;
  String _modelId = '…';
  String _thinking = '…';
  List<Map<String, dynamic>> _models = const [];
  String _stats = '';
  String _sessionId = '';
  _Msg? _curAssistant;

  /// ISSUE-022：pi 在无有效凭证时会把 model.id 报成 'unknown'。
  /// 直接甩 'unknown' 给用户等于没信息，这里换成可读的 chip 文案。
  /// 保留 _modelId 原值，供模型选择列表比对 check 标记。
  bool _modelUnknown = false;
  String _modelFallback = '';

  String get _modelChipLabel {
    if (!_modelUnknown) return '$_modelId ▾';
    if (_modelFallback.isNotEmpty) return '$_modelFallback（未生效）▾';
    return '未配置模型 ▾';
  }

  /// 用户消息回显抑制（ISSUE-012）：本地已渲染的消息在 message_start 回显时跳过；
  /// 流式中 steer/followUp 排队的消息则在回显时正式吸收进列表。
  final List<Map<String, String>> _pendingUserEcho = [];

  @override
  void initState() {
    super.initState();
    _sub = _svc.events.listen(_onEvent);
    _sess.sessionChanged.addListener(_onSessionChanged);
    _svc.status.addListener(_onEngineRunningChanged);
    if (_svc.isRunning) _refreshState();
  }

  void _onSessionChanged() {
    if (_svc.isRunning) _refreshState();
  }

  /// ISSUE-024：引擎启停会改变「哪些供应商的模型可用」（凭证在启动时读入），
  /// 所以引擎一变就作废模型列表缓存，避免换完供应商重启后列表还是旧的。
  void _onEngineRunningChanged() {
    if (!mounted) return;
    setState(() => _models = const []);
    if (_svc.isRunning) _refreshState();
  }

  @override
  void dispose() {
    _sess.sessionChanged.removeListener(_onSessionChanged);
    _svc.status.removeListener(_onEngineRunningChanged);
    _sub?.cancel();
    _input.dispose();
    _listCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshState() async {
    try {
      final st = await _svc.rpc({'type': 'get_state'}, timeout: const Duration(seconds: 8));
      final data = st['data'] as Map<String, dynamic>? ?? {};
      final rawModel = (data['model']?['id'] ?? '—') as String;
      final isUnknown = rawModel.isEmpty || rawModel == 'unknown' || rawModel == '—';
      setState(() {
        _modelId = rawModel;
        _modelUnknown = isUnknown;
        _thinking = (data['thinkingLevel'] ?? '—') as String;
        _sessionId = (data['sessionId'] ?? '') as String;
        // ISSUE-024：模型列表必须随引擎重启失效。可用模型由「当前已配凭证的
        // 供应商」决定，用户在引擎页新增/更换供应商并重启引擎后，旧缓存会让
        // 新供应商的模型根本不出现在列表里 —— 看起来就像「录了 key 没用」。
        // 这里每次状态刷新都作废缓存，由 _pickModel 按需重取。
        _models = const [];
      });
      // ISSUE-022：unknown 时回读 settings.json 期望的模型，让用户知道
      // "本该用什么"而不是只看到 unknown。不阻塞主流程。
      if (isUnknown) {
        try {
          final s = await SettingsManager.instance.readSettings();
          final prov = s['defaultProvider'] as String?;
          final model = s['defaultModel'] as String?;
          final label = (model == null || model.isEmpty)
              ? ''
              : (prov == null || prov.isEmpty ? model : '$prov/$model');
          if (mounted) setState(() => _modelFallback = label);
        } catch (_) {}
      } else if (_modelFallback.isNotEmpty) {
        if (mounted) setState(() => _modelFallback = '');
      }
      final hist = await _svc.rpc({'type': 'get_entries'}, timeout: const Duration(seconds: 15));
      final entries = (hist['data']?['entries'] as List?) ?? const [];
      _msgs.clear();
      for (final e in entries) {
        if (e is Map && e['type'] == 'message') _absorbMessage((e['message'] as Map?)?.cast<String, dynamic>());
      }
      await _refreshStats();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _refreshStats() async {
    try {
      final s = await _svc.rpc({'type': 'get_session_stats'});
      final d = s['data'] as Map<String, dynamic>? ?? {};
      final cu = d['contextUsage'] as Map<String, dynamic>?;
      // 实测修正（ISSUE-018 复测）：percent 已是百分数单位（如 0.15 = 0.15%），勿再 ×100
      final pct = cu == null ? null : (cu['percent'] as num?)?.toDouble();
      setState(() => _stats = [
            if (pct != null) '上下文 ${pct.toStringAsFixed(2)}%',
            if (d['cost'] != null) '本会话 \$${(d['cost'] as num).toStringAsFixed(4)}',
            if (d['totalMessages'] != null) '${d['totalMessages']} 条',
          ].join(' · '));
    } catch (_) {}
  }

  /// 把一条 pi message（get_entries 或 message_end）转换为渲染消息
  void _absorbMessage(Map<String, dynamic>? m) {
    if (m == null) return;
    final role = m['role'] as String? ?? '';
    final content = m['content'];
    final msg = _Msg(role == 'user' ? 'user' : 'assistant');
    if (role == 'toolResult') {
      final b = _Blk('tool')
        ..toolName = (m['toolName'] as String?) ?? 'tool'
        ..isError = (m['isError'] as bool?) ?? false
        ..output = _contentText(content);
      msg.blocks.add(b);
    } else if (content is String) {
      msg.blocks.add(_Blk('text')..text = content);
    } else if (content is List) {
      for (final c in content) {
        final cm = (c as Map).cast<String, dynamic>();
        switch (cm['type']) {
          case 'text':
            msg.blocks.add(_Blk('text')..text = cm['text'] ?? '');
          case 'thinking':
            msg.blocks.add(_Blk('thinking')..text = cm['thinking'] ?? '');
          case 'toolCall':
            msg.blocks.add(_Blk('tool')
              ..toolName = cm['name'] ?? ''
              ..args = const JsonEncoder.withIndent('  ').convert(cm['arguments'] ?? {}));
        }
      }
    }
    if (msg.blocks.isNotEmpty) _msgs.add(msg);
  }

  String _contentText(dynamic content) {
    if (content is List) {
      return content.whereType<Map>().map((c) => c['text'] ?? '').join();
    }
    return content?.toString() ?? '';
  }

  void _onEvent(Map<String, dynamic> e) {
    final type = e['type'] as String?;
    if (type == 'message_start') {
      // 用户消息回显（ISSUE-012）：本地已加的跳过；steer/followUp 排队的正式吸收
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] == 'user') {
        final txt = _contentText(m?['content']);
        final i = _pendingUserEcho.indexWhere((r) => r['text'] == txt);
        if (i >= 0) {
          final mode = _pendingUserEcho.removeAt(i)['mode'];
          if (mode == 'local') return;
        }
        _absorbMessage(m);
        if (mounted) setState(() {});
        _scrollDown();
      }
      return;
    }
    if (type == 'message_update') {
      final ev = (e['assistantMessageEvent'] as Map?)?.cast<String, dynamic>();
      if (ev == null) return;
      _ensureAssistant();
      final idx = (ev['contentIndex'] as num?)?.toInt() ?? 0;
      switch (ev['type']) {
        case 'thinking_start':
          _blockAt(idx).kind = 'thinking';
        case 'thinking_delta':
          _blockAt(idx).text += (ev['delta'] ?? '') as String;
        case 'text_start':
          _blockAt(idx).kind = 'text';
        case 'text_delta':
          _blockAt(idx).text += (ev['delta'] ?? '') as String;
        case 'toolcall_start':
          final b = _blockAt(idx)
            ..kind = 'tool'
            ..toolName = (ev['toolName'] ?? '') as String
            ..runningTool = true;
          b.text = '';
        case 'toolcall_delta':
          _blockAt(idx).args += (ev['delta'] ?? '') as String;
        case 'toolcall_end':
          final tc = (ev['toolCall'] as Map?)?.cast<String, dynamic>();
          _blockAt(idx)
            ..args = const JsonEncoder.withIndent('  ').convert(tc?['arguments'] ?? {})
            ..toolName = (tc?['name'] ?? _blockAt(idx).toolName) as String;
      }
      if (mounted) setState(() {});
      _scrollDown();
    } else if (type == 'message_end') {
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] == 'assistant') {
        // message_end 为权威终稿：丢弃增量，直接吸收
        _curAssistant = null;
        final last = _msgs.isNotEmpty && _msgs.last.role == 'assistant' ? _msgs.last : null;
        if (last != null) _msgs.removeLast();
        // ISSUE-022：pi 请求失败时 content 是空数组，错误放在 errorMessage、
        // stopReason=error 里。直接 _absorbMessage 会因 blocks 为空而整条丢弃
        // ——用户看到的就是"发出去了、没反应"，这是本 App 最严重的静默失败。
        final err = m?['errorMessage'] as String?;
        final failed = err != null || m?['stopReason'] == 'error';
        if (failed) {
          final msg = _Msg('assistant');
          msg.blocks.add(_Blk('error')..text = _friendlyError(err));
          _msgs.add(msg);
        } else {
          _absorbMessage(m);
        }
        if (mounted) setState(() {});
        _scrollDown();
      }
    } else if (type == 'tool_execution_end') {
      for (final msg in _msgs.reversed) {
        for (final b in msg.blocks) {
          if (b.kind == 'tool' && b.toolName.isNotEmpty && b.output.isEmpty && b.runningTool) {
            b.runningTool = false;
            b.output = _contentText((e['result'] as Map?)?['content']);
            b.isError = (e['isError'] as bool?) ?? false;
          }
        }
      }
      if (mounted) setState(() {});
    } else if (type == 'agent_settled') {
      setState(() => _streaming = false);
      _refreshStats();
    } else if (type == 'agent_start') {
      setState(() => _streaming = true);
    }
  }

  /// 把 pi 的原始报错翻译成"下一步该做什么"，原始文本附在后面不吞掉。
  ///
  /// 为什么必须翻译：pi 返回的是裸 HTTP 错误（401/402/429…），直接甩给用户
  /// 等于没信息；而这类错误的处理动作是固定的，可以明确指引。
  /// 原始错误一律保留在末尾——它是排查依据，不能只留友好文案。
  String _friendlyError(String? raw) {
    final r = raw?.trim() ?? '';
    if (r.isEmpty) return '请求失败，但 pi 未给出具体原因（stopReason=error）。';
    String action;
    if (r.contains('401') || r.contains('403') ||
        r.contains('invalid_authentication') || r.contains('API Key') ||
        r.contains('Unauthorized')) {
      action = 'API Key 无效或已过期 → 到「引擎」页重新录入 Key，然后停止并重启引擎使其生效。';
    } else if (r.contains('402') || r.contains('insufficient') ||
        r.contains('balance') || r.contains('quota')) {
      action = '账户余额不足或额度用尽 → 充值后重试。';
    } else if (r.contains('429') || r.contains('rate') || r.contains('Rate')) {
      action = '请求过于频繁被限流 → 稍等片刻再试。';
    } else if (r.contains('500') || r.contains('502') ||
        r.contains('503') || r.contains('overloaded')) {
      action = '供应商服务端异常 → 稍后重试，或换一个供应商/模型。';
    } else if (r.contains('timeout') || r.contains('ETIMEDOUT') ||
        r.contains('ECONNREFUSED') || r.contains('ENOTFOUND')) {
      action = '网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。';
    } else {
      action = '请求失败。';
    }
    return '$action\n\n原始错误：$r';
  }

  void _ensureAssistant() {
    if (_curAssistant == null) {
      _curAssistant = _Msg('assistant');
      _msgs.add(_curAssistant!);
    }
  }

  _Blk _blockAt(int index) {
    final a = _curAssistant!;
    while (a.blocks.length <= index) {
      a.blocks.add(_Blk('text'));
    }
    return a.blocks[index];
  }


  /// 模型选择：数据源 get_available_models，选择后 set_model 即时生效
  Future<void> _pickModel() async {
    if (!_svc.isRunning) return;
    List<Map<String, dynamic>> models = _models;
    if (models.isEmpty) {
      try {
        final r = await _svc.rpc({'type': 'get_available_models'});
        models = ((r['data']?['models'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => m.cast<String, dynamic>())
            .toList();
        _models = models;
      } catch (_) {}
    }
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('选择模型')),
          // ISSUE-022：无有效凭证时 pi 不给可用模型列表，这里要说明白原因
          if (models.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(
                _modelUnknown
                    ? 'pi 未返回可用模型——通常是因为还没有有效凭证。\n'
                      '请到「引擎」页录入 API Key，然后停止并重新启动引擎。'
                    : '没有取到模型列表，请确认引擎正在运行。',
                style: TextStyle(fontSize: 12.5, height: 1.7, color: PaletteScope.of(ctx).onSurfaceDim),
              ),
            ),
          for (final m in models)
            ListTile(
              dense: true,
              title: Text('${m['provider']}/${m['id']}', style: const TextStyle(fontSize: 13.5)),
              subtitle: m['name'] == null ? null : Text('${m['name']}', style: const TextStyle(fontSize: 11.5)),
              trailing: m['id'] == _modelId ? const Icon(Icons.check, size: 18) : null,
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await _svc.rpc({'type': 'set_model', 'provider': m['provider'], 'modelId': m['id']});
                  final st = await _svc.rpc({'type': 'get_state'}, timeout: const Duration(seconds: 8));
                  final data = st['data'] as Map<String, dynamic>? ?? {};
                  if (mounted) {
                    setState(() {
                      _modelId = (data['model']?['id'] ?? _modelId) as String;
                      _thinking = (data['thinkingLevel'] ?? _thinking) as String;
                    });
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('切换失败: $e')));
                  }
                }
              },
            ),
        ]),
      ),
    );
  }

  /// 思考档位选择：数据源 get_available_thinking_levels（受模型 thinkingLevelMap 限制）
  Future<void> _pickThinking() async {
    if (!_svc.isRunning) return;
    List<String> levels = const ['off'];
    try {
      final r = await _svc.rpc({'type': 'get_available_thinking_levels'});
      levels = ((r['data']?['levels'] as List?) ?? const ['off']).map((e) => e.toString()).toList();
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('思考档位（仅当前模型支持的档位）')),
          for (final lv in levels)
            ListTile(
              dense: true,
              title: Text(lv),
              trailing: lv == _thinking ? const Icon(Icons.check, size: 18) : null,
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await _svc.rpc({'type': 'set_thinking_level', 'level': lv});
                  if (mounted) setState(() => _thinking = lv);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('设置失败: $e')));
                  }
                }
              },
            ),
        ]),
      ),
    );
  }

  /// debug 自检：程序化发送英文提示，验证 bash 工具链（绕过 adb 输入法乱码问题）
  Future<void> _selfTest() async {
    const text = 'Use your bash tool to run: echo hello-pocket-99 then report its output.';
    setState(() {
      final m = _Msg('user')..blocks.add(_Blk('text')..text = text);
      _msgs.add(m);
      _streaming = true;
    });
    _scrollDown();
    try {
      await _svc.rpc({'type': 'prompt', 'message': text});
    } catch (e) {
      if (mounted) setState(() => _streaming = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || !_svc.isRunning) return;
    if (_streaming) {
      await _sendDuringStream(text);
      return;
    }
    _input.clear();
    _pendingUserEcho.add({'text': text, 'mode': 'local'});
    setState(() {
      final m = _Msg('user')..blocks.add(_Blk('text')..text = text);
      _msgs.add(m);
      _streaming = true;
    });
    _scrollDown();
    try {
      await _svc.rpc({'type': 'prompt', 'message': text});
    } catch (e) {
      setState(() => _streaming = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('发送失败: $e')));
      }
    }
  }

  /// 流式中发送（ISSUE-012 / PRD §2 发送模式询问）：
  /// steer = 当前工具调用结束后、下一次 LLM 调用前介入；
  /// followUp = 本轮完全结束后排队发送。pi 要求流式中 prompt 必须带 streamingBehavior。
  Future<void> _sendDuringStream(String text) async {
    final mode = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text('引擎正在输出，这条消息怎么发？')),
          ListTile(
            leading: const Icon(Icons.bolt_outlined),
            title: const Text('steer · 尽快介入', style: TextStyle(fontSize: 14.5)),
            subtitle: const Text('当前工具调用结束后、下一次模型调用前投递',
                style: TextStyle(fontSize: 12)),
            onTap: () => Navigator.pop(ctx, 'steer'),
          ),
          ListTile(
            leading: const Icon(Icons.queue_outlined),
            title: const Text('followUp · 排队等完', style: TextStyle(fontSize: 14.5)),
            subtitle: const Text('本轮完全结束后再发送', style: TextStyle(fontSize: 12)),
            onTap: () => Navigator.pop(ctx, 'followUp'),
          ),
        ]),
      ),
    );
    if (mode == null) return;
    _input.clear();
    _pendingUserEcho.add({'text': text, 'mode': 'absorb'});
    try {
      await _svc.rpc(
          {'type': 'prompt', 'message': text, 'streamingBehavior': mode});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mode == 'steer' ? '已排队（steer，尽快介入）' : '已排队（followUp，等本轮完成）')));
      }
    } catch (e) {
      _pendingUserEcho.removeWhere((r) => r['text'] == text);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('发送失败: $e')));
      }
    }
  }

  Future<void> _stop() async {
    try {
      await _svc.rpc({'type': 'abort'});
    } catch (_) {}
  }

  // ---------- 会话操作（ISSUE-012：聊天页菜单 + 长按分叉） ----------

  void _toast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  /// 聊天页右上角菜单：重命名 / 克隆 / 导出 HTML / 立即压缩
  Future<void> _onMenu(String action) async {
    if (!_svc.isRunning) {
      _toast('请先启动引擎');
      return;
    }
    switch (action) {
      case 'rename':
        final ctrl = TextEditingController();
        final name = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('重命名当前会话', style: TextStyle(fontSize: 16)),
            content: TextField(controller: ctrl, autofocus: true, maxLength: 40),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  child: const Text('保存')),
            ],
          ),
        );
        if (name == null || name.isEmpty) return;
        try {
          await _sess.renameCurrent(name);
          _toast('已重命名');
        } catch (e) {
          _toast('失败: $e');
        }
      case 'clone':
        try {
          await _sess.cloneSession();
          _toast('已克隆为新会话');
        } catch (e) {
          _toast('失败: $e');
        }
      case 'export':
        try {
          if (_sessionId.isEmpty) {
            _toast('当前会话还没有内容');
            return;
          }
          final path = await _sess.exportHtml(_sessionId);
          _toast('已导出：$path');
        } catch (e) {
          _toast('失败: $e');
        }
      case 'compact':
        final ctrl = TextEditingController();
        final instructions = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('立即压缩上下文', style: TextStyle(fontSize: 16)),
            content: TextField(
                controller: ctrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    hintText: '自定义摘要指令（可留空），如：重点保留代码改动')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  child: const Text('压缩')),
            ],
          ),
        );
        if (instructions == null) return;
        _toast('压缩中…（会消耗一次模型调用）');
        try {
          final cmd = <String, dynamic>{'type': 'compact'};
          if (instructions.isNotEmpty) {
            cmd['customInstructions'] = instructions;
          }
          final r = await _svc.rpc(cmd, timeout: const Duration(seconds: 180));
          final d = r['data'] as Map<String, dynamic>? ?? {};
          final before = d['tokensBefore'];
          final after = d['estimatedTokensAfter'];
          _toast(before != null
              ? '压缩完成：$before → ~$after tokens'
              : '压缩完成');
          await _refreshStats();
        } catch (e) {
          _toast('压缩失败: $e');
        }
    }
  }

  /// 长按用户消息分叉（ISSUE-012 / PRD #10）：
  /// get_fork_messages 按文本匹配 entryId → 确认 → fork 切到新分支。
  Future<void> _forkFromMessage(_Msg m) async {
    if (!_svc.isRunning || _streaming) return;
    final text = m.blocks.isEmpty ? '' : m.blocks.first.text;
    List<Map<String, dynamic>> points;
    try {
      points = await _sess.forkPoints();
    } catch (e) {
      _toast('读取分叉点失败: $e');
      return;
    }
    final matches = points.where((p) => p['text'] == text).toList();
    if (matches.isEmpty) {
      _toast('这条消息不可分叉（可能不在当前分支）');
      return;
    }
    final entryId = matches.last['entryId'] as String;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从这里分叉？', style: TextStyle(fontSize: 16)),
        content: Text(
            '将以「${text.length > 40 ? '${text.substring(0, 40)}…' : text}」为起点创建新分支，当前分支保留。',
            style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('分叉')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _sess.forkFrom(entryId);
      _toast('已分叉到新会话');
    } catch (e) {
      _toast('分叉失败: $e');
    }
  }

  void _scrollDown() {
    if (_listCtrl.hasClients) {
      _listCtrl.jumpTo(_listCtrl.position.maxScrollExtent + 120);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        child: Row(children: [
          ModelChip(
            label: _modelChipLabel,
            selected: !_modelUnknown,
            onTap: _pickModel,
          ),
          const SizedBox(width: 8),
          ModelChip(label: '思考:$_thinking ▾', onTap: _pickThinking),
          const SizedBox(width: 8),
          Text(_stats, style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
          const Spacer(),
          // 会话操作菜单（ISSUE-012）：重命名/克隆/导出/立即压缩
          SizedBox(
            width: 34,
            height: 34,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              icon: Icon(Icons.more_vert, size: 19, color: p.onSurfaceDim),
              onSelected: _onMenu,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', height: 42, child: Text('重命名会话', style: TextStyle(fontSize: 13.5))),
                PopupMenuItem(value: 'clone', height: 42, child: Text('克隆会话', style: TextStyle(fontSize: 13.5))),
                PopupMenuItem(value: 'export', height: 42, child: Text('导出 HTML', style: TextStyle(fontSize: 13.5))),
                PopupMenuItem(value: 'compact', height: 42, child: Text('立即压缩上下文', style: TextStyle(fontSize: 13.5))),
              ],
            ),
          ),
          // 仅 debug 构建提供自动化测试入口（release 不渲染）
          if (kDebugMode)
            IconButton(
              tooltip: '工具链自检（debug）',
              icon: Icon(Icons.science_outlined, size: 20, color: p.onSurfaceDim),
              onPressed: _streaming || !_svc.isRunning ? null : _selfTest,
            ),
          if (!_svc.isRunning) GestureDetector(onTap: _refreshState, child: Text('启动引擎后可用', style: TextStyle(fontSize: 12, color: p.danger))),
        ]),
      ),
      Expanded(
        child: _msgs.isEmpty
            ? Center(child: Text('引擎已就绪：$_modelId · $_thinking\n输入问题开始对话。', textAlign: TextAlign.center, style: TextStyle(color: p.onSurfaceDim, fontSize: 13, height: 1.8)))
            : ListView.builder(
                controller: _listCtrl,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                itemCount: _msgs.length,
                itemBuilder: (context, i) => _render(context, _msgs[i]),
              ),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                enabled: _svc.isRunning,
                style: TextStyle(color: p.onSurface, fontSize: 14),
                decoration: InputDecoration(
                  hintText: _streaming ? '引擎输出中…可直接再发（将询问介入/排队）' : '发送消息…',
                  hintStyle: TextStyle(color: p.onSurfaceDim, fontSize: 13),
                  filled: true,
                  fillColor: p.surfaceAlt,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 10),
            if (_streaming)
              IconButton.filled(
                icon: const Icon(Icons.stop),
                color: p.scaffold,
                onPressed: _stop,
              ),
            if (_streaming) const SizedBox(width: 6),
            IconButton.filled(
              icon: const Icon(Icons.send),
              color: p.scaffold,
              onPressed: _send,
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _render(BuildContext context, _Msg m) {
    final p = PaletteScope.of(context);
    if (m.role == 'user') {
      return Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          // 长按分叉（ISSUE-012）：从这条用户消息创建新分支
          onLongPress: () => _forkFromMessage(m),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520),
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(22), topRight: Radius.circular(22),
                  bottomLeft: Radius.circular(22), bottomRight: Radius.circular(4)),
            ),
            child: Text(m.blocks.first.text, style: TextStyle(fontSize: 14.5, color: p.onSurface, height: 1.6)),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in m.blocks)
          switch (b.kind) {
            'thinking' => ThinkingCard(text: b.text.trim()),
            'error' => _ErrorCard(text: b.text),
            'tool' => ToolCallCard(
                toolName: b.toolName.isEmpty ? 'tool' : b.toolName,
                args: b.args.isEmpty ? '…' : b.args.replaceAll('\n', ' '),
                output: b.output.isEmpty ? '（运行中）' : b.output,
                running: b.runningTool,
              ),
            _ => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SelectableText(b.text, style: TextStyle(fontSize: 15, height: 1.75, color: p.onSurface)),
              ),
          },
        const SizedBox(height: 8),
      ],
    );
  }
}
