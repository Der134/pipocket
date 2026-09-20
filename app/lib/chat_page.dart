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
  _Msg? _curAssistant;

  @override
  void initState() {
    super.initState();
    _sub = _svc.events.listen(_onEvent);
    _sess.sessionChanged.addListener(_onSessionChanged);
    if (_svc.isRunning) _refreshState();
  }

  void _onSessionChanged() {
    if (_svc.isRunning) _refreshState();
  }

  @override
  void dispose() {
    _sess.sessionChanged.removeListener(_onSessionChanged);
    _sub?.cancel();
    _input.dispose();
    _listCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshState() async {
    try {
      final st = await _svc.rpc({'type': 'get_state'}, timeout: const Duration(seconds: 8));
      final data = st['data'] as Map<String, dynamic>? ?? {};
      setState(() {
        _modelId = (data['model']?['id'] ?? '—') as String;
        _thinking = (data['thinkingLevel'] ?? '—') as String;
      });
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
        _absorbMessage(m);
        if (mounted) setState(() {});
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
    if (text.isEmpty || !_svc.isRunning || _streaming) return;
    _input.clear();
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

  Future<void> _stop() async {
    try {
      await _svc.rpc({'type': 'abort'});
    } catch (_) {}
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
          ModelChip(label: '$_modelId ▾', selected: true, onTap: _pickModel),
          const SizedBox(width: 8),
          ModelChip(label: '思考:$_thinking ▾', onTap: _pickThinking),
          const SizedBox(width: 8),
          Text(_stats, style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
          const Spacer(),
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
            ? Center(child: Text('引擎已就绪：deepseek-v4-flash · off\n输入问题开始对话。', textAlign: TextAlign.center, style: TextStyle(color: p.onSurfaceDim, fontSize: 13, height: 1.8)))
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
                enabled: !_streaming,
                style: TextStyle(color: p.onSurface, fontSize: 14),
                decoration: InputDecoration(
                  hintText: _streaming ? '正在思考/执行中…（可点停止）' : '发送消息…',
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
            _streaming
                ? IconButton.filled(
                    icon: const Icon(Icons.stop),
                    color: p.scaffold,
                    onPressed: _stop,
                  )
                : IconButton.filled(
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
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in m.blocks)
          switch (b.kind) {
            'thinking' => ThinkingCard(text: b.text.trim()),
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
