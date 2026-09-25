/// P3 聊天页（ISSUE-019 接线）：由引擎事件流驱动，流式组装思考/正文/工具卡。
/// 事件语义依据 docs/rpc-probe.md 实测：message_update 的 delta 覆盖式组装，
/// message_end 为权威终稿；agent_settled 表示一轮结束并刷新统计。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';

import 'attach.dart';
import 'chat_reducer.dart';
import 'compact_receipt.dart';
import 'dir_picker.dart';
import 'engine_service.dart';
import 'extension_ui.dart';
import 'local_commands.dart';
import 'markdown_view.dart';
import 'scroll_follow.dart';
import 'session_manager.dart';
import 'settings_manager.dart';
import 'theme.dart';
import 'widgets.dart';
import 'workspace_manager.dart';

/// 本地命令回显（ISSUE-029 阶段 2）。故意做得比用户/助手消息弱：
/// 居中小字 + 淡背景 —— 它是 App 的提示，不是对话内容。
class _SystemNote extends StatelessWidget {
  const _SystemNote({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SelectableText(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, height: 1.6, color: p.onSurfaceDim),
        ),
      ),
    );
  }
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

class _ChatPageState extends State<ChatPage>
    with SingleTickerProviderStateMixin {
  final _svc = EngineService.instance;
  final _sess = SessionManager.instance;
  final _input = TextEditingController();
  final _listCtrl = ScrollController();
  StreamSubscription<Map<String, dynamic>>? _sub;
  StreamSubscription<ExtUiRequest>? _extSub;

  /// 事件状态机（ISSUE-033）：消息/块的组装与错误翻译归它，UI 副作用留在本页。
  final ChatReducer _reducer = ChatReducer();

  /// 本地命令回显（ISSUE-029 阶段 2）。**独立于 [_reducer.msgs]**：
  /// 引擎消息会被 `_refreshState` 整体重建，
  /// 这两者在渲染时拼接（见 [build] 里的 `items`）。
  ///
  /// 为什么不把 note 直接塞进引擎消息列表就完事：`_refreshState` 会 `clear()` 再重建，
  /// 刚看到的"已进入工作区 X"会被刷没。而如果只在 `_refreshState` 里补回，
  /// 又会出现"引擎没跑、没走 refresh 路径时提示根本不显示"的反例 —— 真机上各踩过一次。
  /// 分开存、渲染时拼，两个问题一起消失。上限 [_noticesMax] 条，避免无限增长。
  final List<ChatMessage> _notices = [];
  static const _noticesMax = 12;

  /// 渲染用的消息序列 = 引擎消息 + 本地命令回显。
  /// ISSUE-038：脏标记缓存 —— 流式中 Ticker 每帧 setState，getter 若每次都
  /// 展开 `[...msgs, ...notices]` 就是每帧一次列表分配。所有变更点置位
  /// [_itemsDirty]（_onEvent/_note/_refreshState/_send/_selfTest）。
  bool _itemsDirty = true;
  List<ChatMessage> _itemsCache = const [];
  List<ChatMessage> get _items {
    if (_itemsDirty) {
      _itemsCache = [..._reducer.msgs, ..._notices];
      _itemsDirty = false;
    }
    return _itemsCache;
  }

  // ── ISSUE-028：待发送附件 ─────────────────────────────────────────────
  // 选取时就把文本内容/图片 base64 读好（contentResolver 一次性授权会失效，
  // 且 engine 的 read 工具能读私有 uploads 路径），发送时只做纯组装。
  static const _picker = MethodChannel('pipocket/picker');
  final List<PendingAttachment> _pending = [];
  bool _picking = false;

  /// `/` 命令模式的补全提示（可发现性：不提示用户不会知道有这些命令）。
  String _cmdQuery = '';
  /// 是否处于 `/` 命令态。
  ///
  /// 为什么不用 `_cmdQuery.isNotEmpty` 一个变量判断：用户从空串打到 `/` 时，
  /// query 前后都是空串 —— 靠它比较会**认为界面没变化而不重建**，
  /// 补全条就永远不出现（真机上实测踩到）。
  bool _cmdMode = false;
  bool _streaming = false;
  String _modelId = '…';
  String _thinking = '…';
  List<Map<String, dynamic>> _models = const [];
  String _stats = '';
  String _sessionId = '';

  // ── ISSUE-025：打字机渲染 + 平滑跟随滚动 ───────────────────────────────
  //
  // 原来的做法是每个 pi 事件里 `setState` + `jumpTo(maxScrollExtent)`：
  // delta 是成批到的，于是"一批文字突然出现 + 整屏瞬间跳"交替发生，
  // 看起来就是每行字往上蹦、根本来不及读。
  //
  // 现在把 UI 更新从"事件驱动"改成"帧驱动"：事件只负责把内容塞进缓冲区，
  // 一个 Ticker 每帧做两件事 —— 揭示几个字符 + 把滚动位置往底部推一小步。
  // 于是文字是连续打出来的、滚动是平滑下滑的。

  /// 逐帧驱动揭示与滚动；只在有活干时运行（见 [_maybeStopTicker]）。
  Ticker? _ticker;

  /// 是否自动跟随到底部。用户手动往上翻会自动置 false，翻回底部恢复。
  bool _follow = true;

  /// 用户手指是否正按在列表上拖动（拖动期间禁止自动跟随作为兜底）。
  bool _userDragging = false;

  /// 当前是否正由 [_followScroll] 的 jumpTo 驱动滚动（用于忽略自发通知）。
  bool _selfScrolling = false;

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

  /// 用户消息回显抑制（ISSUE-012）在 [ChatReducer.pendingUserEcho] 里
  /// （ISSUE-033 起随状态机走）：本地已渲染的消息在 message_start 回显时跳过；
  /// 流式中 steer/followUp 排队的消息则在回显时正式吸收进列表。

  @override
  void initState() {
    super.initState();
    _sub = _svc.events.listen(_onEvent);
    // ISSUE-056：扩展的 set_editor_text 直接落到输入框（其余 fire-and-forget 上引擎页卡）。
    _extSub = _svc.extensionUi.listen((r) {
      if (r is SetEditorTextRequest && mounted) _input.text = r.text;
    });
    _sess.sessionChanged.addListener(_onSessionChanged);
    _svc.status.addListener(_onEngineRunningChanged);
    _input.addListener(_onInputChanged); // ISSUE-029：/ 命令补全提示
    // ISSUE-056（E17）：get_commands 缓存更新时重画补全条。
    _svc.commandsVersion.addListener(_onCommandsChanged);
    if (_svc.isRunning) _refreshState();
  }

  void _onCommandsChanged() {
    if (mounted) setState(() {});
  }

  void _onSessionChanged() {
    if (_svc.isRunning) _refreshState();
    // ISSUE-056（E17）：会话换了，pi 侧命令表可能随项目不同而不同 —— 重拉一次。
    _svc.refreshCommands();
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
    _ticker?.dispose();
    _sess.sessionChanged.removeListener(_onSessionChanged);
    _svc.status.removeListener(_onEngineRunningChanged);
    _input.removeListener(_onInputChanged);
    _svc.commandsVersion.removeListener(_onCommandsChanged);
    _sub?.cancel();
    _extSub?.cancel();
    _input.dispose();
    _listCtrl.dispose();
    super.dispose();
  }

  // ── ISSUE-025：帧驱动引擎 ──────────────────────────────────────────────

  void _startTicker() {
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) _ticker!.start();
  }

  /// 每帧做两件事：推进打字机揭示进度、平滑跟随到底部。
  void _onTick(Duration _) {
    var revealed = false;
    final a = _reducer.curAssistant;
    if (a != null) {
      for (final b in a.blocks) {
        // 工具卡/已定稿的块不参与揭示
        if (b.kind == 'tool' || b.reveal < 0) continue;
        final target = b.text.length;
        if (b.reveal >= target) continue;
        b.reveal = (b.reveal + revealStep(target - b.reveal)).clamp(0, target);
        revealed = true;
      }
    }
    if (revealed && mounted) setState(() {});

    final scrolled = _followScroll();
    if (!revealed && !scrolled && !_streaming) _ticker?.stop();
  }

  /// 逐帧揭示多少字符的公式移至 `chat_reducer.dart` 的 [revealStep]
  /// （ISSUE-033，纯函数可测：`app/test/logic/reveal_test.dart` 断言节奏性质）。
  /// 原实现里"不能跳（下限 6 字符/帧）+ 不能落后（对数级追平）"两条约束的
  /// 推导也搬过去了，节奏性质由正式测试断言。

  /// 返回是否真正滚动了（用于判断能否停表）。
  bool _followScroll() {
    if (_userDragging || !_follow || !_listCtrl.hasClients) return false;
    final pos = _listCtrl.position;
    final delta = pos.maxScrollExtent - pos.pixels;
    if (delta.abs() < 0.5) return false;
    // 每帧只走 28%：视觉上是平滑下滑，而不是瞬移。
    // jumpTo 会同步派发 Start/Update/End 通知 —— 必须打标记让监听器忽略，
    // 否则跟随自己的滚动会被判成"用户停止滚动"，跟随会自己把自己关掉。
    _selfScrolling = true;
    try {
      _listCtrl.jumpTo(pos.pixels + delta * 0.28);
    } finally {
      _selfScrolling = false;
    }
    return true;
  }

  /// 用户手动滚动 → 决定是否继续自动跟随。
  ///
  /// 判据用 `dragDetails != null` 区分"用户拖的"和"我们 jumpTo 的"，
  /// 否则自动滚动会把自己判成用户操作、把跟随关掉。
  ///
  /// 具体规则（含为什么这样写）已抽到 [ScrollFollow.nextFollow]，纯函数 + 测试锁住。
  bool _onScrollNotification(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _userDragging = true;
      _applyFollow(ScrollFollow.nextFollow(
        kind: ScrollKind.dragStart,
        hasDragDetails: true,
        scrollDelta: 0,
        remaining: _remaining(n.metrics),
        selfInitiated: _selfScrolling,
      ));
      return false;
    }
    if (n is ScrollUpdateNotification && n.dragDetails != null) {
      _applyFollow(ScrollFollow.nextFollow(
        kind: ScrollKind.dragUpdate,
        hasDragDetails: true,
        scrollDelta: n.scrollDelta ?? 0,
        remaining: _remaining(n.metrics),
        selfInitiated: _selfScrolling,
      ));
      return false;
    }
    if (n is ScrollEndNotification) {
      // 任何 End 都意味着手指已抬起（或无拖动），先解除拖动态。
      // 不这么写的话，一旦某次 End 的 dragDetails 意外为 null，
      // _userDragging 会永久卡 true 把自动跟随彻底锁死。
      _userDragging = false;
      _applyFollow(ScrollFollow.nextFollow(
        kind: ScrollKind.end,
        hasDragDetails: n.dragDetails != null,
        scrollDelta: 0,
        remaining: _remaining(n.metrics),
        selfInitiated: _selfScrolling,
      ));
      return false;
    }
    return false;
  }

  double _remaining(ScrollMetrics m) => m.maxScrollExtent - m.pixels;

  void _applyFollow(bool? next) {
    if (next == null) return;
    if (next != _follow && mounted) {
      setState(() => _follow = next);
    } else {
      _follow = next;
    }
    if (_follow) _startTicker();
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
      _reducer.reset();
      _itemsDirty = true; // ISSUE-038
      for (final e in entries) {
        if (e is Map && e['type'] == 'message') {
          _reducer.absorbMessage((e['message'] as Map?)?.cast<String, dynamic>());
        }
      }
      await _refreshStats();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  /// 拉取会话统计并刷新用量条；返回本次 `contextUsage.tokens`（拿不到返回 null）。
  /// ISSUE-060：compact 回执要用它算压缩前后差值。
  Future<int?> _refreshStats() async {
    try {
      final s = await _svc.rpc({'type': 'get_session_stats'});
      final d = s['data'] as Map<String, dynamic>? ?? {};
      final cu = d['contextUsage'] as Map<String, dynamic>?;
      // 实测修正（ISSUE-018 复测）：percent 已是百分数单位（如 0.15 = 0.15%），勿再 ×100
      final pct = cu == null ? null : (cu['percent'] as num?)?.toDouble();
      // ISSUE-060 #3：compact 刚结束那一刻 get_session_stats 可能不返 contextUsage，
      // 原来 `if (pct != null)` 直接省略整段 → 用量条宽度跳变 + 上下文信息消失。
      // 拿不到就显示占位，绝不整段消失。
      setState(() => _stats = [
            pct != null ? '上下文 ${pct.toStringAsFixed(2)}%' : '上下文 —',
            if (d['cost'] != null) '本会话 \$${(d['cost'] as num).toStringAsFixed(4)}',
            if (d['totalMessages'] != null) '${d['totalMessages']} 条',
          ].join(' · '));
      return (cu?['tokens'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  /// 引擎事件 → UI。状态变更全部在 [ChatReducer.handleEvent] 里完成
  /// （ISSUE-033，可被纯 dart 测试覆盖），本方法只负责 UI 副作用：
  /// setState 时机、Ticker、滚动、统计刷新。
  void _onEvent(Map<String, dynamic> e) {
    _itemsDirty = true; // ISSUE-038：reducer 状态可能变了，渲染序列标记待重建
    final o = _reducer.handleEvent(e);
    if (o.streamStarted) {
      setState(() => _streaming = true);
    }
    if (o.streamEnded) {
      setState(() => _streaming = false);
      _refreshStats();
    }
    if (o.ticker) _startTicker();
    if (o.structural && mounted) setState(() {});
    if (o.scroll) _scrollDown();
  }

  /// 模型选择：数据源 get_available_models，选择后 set_model 即时生效
  Future<void> _pickModel() async {
    if (!_svc.isRunning) return;
    List<Map<String, dynamic>> models = _models;
    if (models.isEmpty) {
      try {
        final r = await _svc.rpc({'type': 'get_available_models'});
        models = ((r['data']?['models'] as List?) ?? const [])
            .whereType<Map<dynamic, dynamic>>()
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
      final m = ChatMessage('user')..blocks.add(ChatBlock('text')..text = text);
      _reducer.msgs.add(m);
      _itemsDirty = true; // ISSUE-038
      _streaming = true;
    });
    _scrollDown();
    try {
      await _svc.rpc({'type': 'prompt', 'message': text});
    } catch (e) {
      if (mounted) setState(() => _streaming = false);
    }
  }

  // ── ISSUE-029 阶段 2：本地命令（零模型调用）──────────────────────────
  //
  // 约定见 local_commands.dart：`/` 开头的输入**永不发给模型**。
  // 这是"命令不花钱"的实现保证 —— 不是"省钱"，是根本没有这条代码路径。

  /// 往对话流末尾插一条本地提示（不参与 `_refreshState` 清理）。
  void _note(String text) {
    _notices.add(ChatMessage('system')..blocks.add(ChatBlock('text')..text = text));
    _itemsDirty = true; // ISSUE-038
    while (_notices.length > _noticesMax) {
      _notices.removeAt(0);
    }
    if (mounted) setState(() {});
    _scrollDown();
  }

  /// 处理本地命令。返回 true 表示已接管（调用方**必须直接 return**，不要走 RPC）。
  Future<bool> _handleLocalCommand(ParsedCommand cmd) async {
    switch (cmd.name) {
      case 'help':
        _note(helpText());
        return true;

      case 'pwd':
        final cur = await WorkspaceManager.instance.currentPath() ??
            await WorkspaceManager.instance.defaultPath();
        _note('当前工作区：$cur\n'
            '（引擎${_svc.isRunning ? '正在运行' : '未运行'}；'
            '会话按目录分组保存，工具的相对路径也以它为准。）');
        return true;

      case 'ws':
        final list = await WorkspaceManager.instance.recentPaths();
        if (list.isEmpty) {
          _note('还没有用过其他工作区。用 `/cd <目录>` 或 `/cd` 选一个。');
        } else {
          _note('最近的工作区：\n${list.map((e) => '  • $e').join('\n')}\n\n'
              '用 `/cd <上面的某个目录>` 进去。');
        }
        return true;

      case 'cd':
        return _cmdCd(cmd.arg);

      case '':
        final extCmds = _svc.piCommands
            .where((c) => c['source'] != null)
            .map((c) => '/${c['name']}')
            .join('、');
        _note('单独一个 `/` 想做什么？下面是可用的本地命令：\n\n${helpText()}'
            '${extCmds.isEmpty ? '' : '\n\npi 侧可用命令（直接输入即可转发执行，会产生一次调用）：\n$extCmds'}');
        return true;

      default:
        // ISSUE-056（E17/E18）：先查 pi 命令表（extension/prompt/skill 三类来源）。
        // 命中 → 以 prompt 帧原样转发，由 pi 解析执行；扩展命令在 pi 进程内跑，
        // 不必然产生模型调用（如 /uidemo 只弹对话框）。
        // 不命中 → 维持原政策：不发模型，回本地帮助（未知命令发出去才是静默烧钱）。
        final hit = _svc.piCommands.any((c) => c['name'] == cmd.name);
        if (hit) {
          final msg = '/${cmd.name}${cmd.arg.isNotEmpty ? ' ${cmd.arg}' : ''}';
          // 不 await 响应：扩展命令的 response 要等它所有对话框被答完才回，
          // 同步等会把"用户还没选"误报成"命令超时"（OPPO 真机实测）。
          // 失败改由响应帧的 onDone 兜底检出并回显。
          _svc.rpcNoWait({'type': 'prompt', 'message': msg}, onDone: (r) {
            if (r['success'] != true && mounted) {
              _note('转发 `$msg` 失败：${r['error'] ?? '未知错误'}');
            }
          });
          return true;
        }
        // 关键：未知命令**不发模型**。发了既没效果又花钱，是最坏的一种"静默失败"。
        final near = commandsMatching(cmd.name);
        _note('未知命令 `/${cmd.name}`。\n'
            '${near.isEmpty ? '' : '你是不是想用：${near.map((c) => '/${c.name}').join('、')}？\n'}'
            '\n${helpText()}');
        return true;
    }
  }

  Future<bool> _cmdCd(String arg) async {
    // 流式输出中不能切：switch_session 会把 engine 的 runtime 整个换掉，
    // 正在流的那一轮就断了。宁可拒绝并说明，也不要让用户看到半截回答。
    if (_streaming) {
      _note('引擎正在输出，暂时不能切换工作区。\n'
          '先点停止（或等这一轮结束）再 `/cd`。');
      return true;
    }
    final ws = WorkspaceManager.instance;
    String target;
    if (arg.isEmpty) {
      // 无参数 → 打开目录选择器（GUI 与命令共用一个入口）
      final cur = await ws.currentPath() ?? await ws.defaultPath();
      if (!mounted) return true;
      final picked = await pickDirectory(context, initial: cur);
      if (picked == null) {
        _note('已取消，工作区未改变。');
        return true;
      }
      target = picked;
    } else {
      final cur = await ws.currentPath() ?? await ws.defaultPath();
      target = resolveToAbsolute(arg, cur);
    }

    _note('正在进入工作区：$target');
    final r = await _sess.enterWorkspace(target);
    // 成功时 enterWorkspace 会触发 sessionChanged → 本页 _refreshState 重建消息列表
    _note(r.ok
        ? '✔ ${r.message}\n当前工作区：$target'
        : '✘ 没能进入该工作区：${r.message}');
    return true;
  }

  /// 输入框内容变化：只维护 `/` 命令补全提示，避免每键都重建整页。
  void _onInputChanged() {
    final raw = _input.text;
    final inCmd = raw.startsWith('/') && !raw.contains(' ');
    final q = inCmd ? raw.substring(1).toLowerCase() : '';
    if (inCmd != _cmdMode || q != _cmdQuery) {
      if (mounted) {
        setState(() {
          _cmdMode = inCmd;
          _cmdQuery = q;
        });
      }
    }
  }

  Future<void> _send() async {
    final rawInput = _input.text;
    final text = rawInput.trim();
    final hasFiles = _pending.isNotEmpty;
    if (text.isEmpty && !hasFiles) return;

    // ISSUE-029 阶段 2：`/` 开头 = 跟 App 说话，不是跟模型说话 → 本地处理，
    // **绝不落到下面的 rpc(prompt)**。留一个转义：行首多一个空格则当普通文本发。
    // 带附件时不拦截（"发这个文件 /etc/hosts 看看"是合法诉求，当普通文本+附件发）。
    if (text.startsWith('/') && !hasFiles &&
        !rawInput.startsWith(' ') && !rawInput.startsWith('\t')) {
      final cmd = parseLocalCommand(text);
      if (cmd != null) {
        _input.clear();
        await _handleLocalCommand(cmd);
        return; // ← 零 token
      }
    }

    if (!_svc.isRunning) {
      if (hasFiles) _toast('启动引擎后才能发送附件');
      return;
    }

    // ISSUE-028：附件组装（纯函数，见 attach.dart）
    final composed = composePrompt(text, _pending);

    if (_streaming) {
      await _sendDuringStream(composed.message, images: composed.images);
      _clearPending();
      return;
    }
    _input.clear();
    // 本地回显必须与发出的 message **逐字一致**：message_start 回显去重按文本
    // 匹配（ISSUE-012），不一致就会出现"自己渲染的 + 引擎回显的"两份。
    _reducer.pendingUserEcho.add({'text': composed.message, 'mode': 'local'});
    final images = composed.images;
    setState(() {
      final m =
          ChatMessage('user')..blocks.add(ChatBlock('text')..text = composed.message);
      _reducer.msgs.add(m);
      _itemsDirty = true;
      _streaming = true;
    });
    _clearPending();
    _scrollDown();
    try {
      await _svc.rpc({
        'type': 'prompt',
        'message': composed.message,
        if (images.isNotEmpty) 'images': images,
      });
    } catch (e) {
      setState(() => _streaming = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('发送失败: $e')));
      }
    }
  }

  // ── ISSUE-028：附件选取与清理 ─────────────────────────────────────────

  void _clearPending() {
    if (_pending.isNotEmpty) {
      _pending.clear();
      _itemsDirty = false;
      if (mounted) setState(() {});
    }
  }

  /// SAF 选文件 → 闸口校验 → 读取内容 → 进待发送列表。
  Future<void> _pickAndAttach() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final r = await _picker.invokeMethod<Map<dynamic, dynamic>>('pickFile');
      if (!mounted) return;
      if (r == null) return; // 用户取消
      final name = (r['name'] as String?) ?? 'file';
      final path = (r['path'] as String?) ?? '';
      final mime = (r['mime'] as String?) ?? '';
      final size = (r['size'] as num?)?.toInt() ?? 0;
      final base64 = r['base64'] as String?;
      final err = validateAttachment(mime, name, size);
      if (err != null) {
        _toast(err);
        return;
      }
      String? textContent;
      if (base64 == null) {
        try {
          textContent = await File(path).readAsString();
        } catch (e) {
          _toast('读取文件内容失败：$e');
          return;
        }
      }
      setState(() {
        _pending.add(PendingAttachment(
            name: name, path: path, mime: mime, size: size,
            textContent: textContent, base64: base64));
      });
    } catch (e) {
      _toast('选择文件失败：$e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  // ── ISSUE-037：复制助手消息 ───────────────────────────────────────────

  /// 复制一条消息的文本（text/error 块拼接；思考/工具卡不掺入）。
  Future<void> _copyMessage(ChatMessage m) async {
    final text = m.blocks
        .where((b) => b.kind == 'text' || b.kind == 'error')
        .map((b) => b.text)
        .join('\n\n')
        .trim();
    if (text.isEmpty) {
      _toast('这条消息没有可复制的文本');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _toast('已复制全文');
  }

  /// 流式中发送（ISSUE-012 / PRD §2 发送模式询问）：
  /// steer = 当前工具调用结束后、下一次 LLM 调用前介入；
  /// followUp = 本轮完全结束后排队发送。pi 要求流式中 prompt 必须带 streamingBehavior。
  /// ISSUE-028：images 随消息一起投递（两个命令都接受该字段，ISSUE-026 实测）。
  Future<void> _sendDuringStream(String text,
      {List<Map<String, String>> images = const []}) async {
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
    _reducer.pendingUserEcho.add({'text': text, 'mode': 'absorb'});
    try {
      await _svc.rpc({
        'type': 'prompt',
        'message': text,
        'streamingBehavior': mode,
        if (images.isNotEmpty) 'images': images,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mode == 'steer' ? '已排队（steer，尽快介入）' : '已排队（followUp，等本轮完成）')));
      }
    } catch (e) {
      _reducer.pendingUserEcho.removeWhere((r) => r['text'] == text);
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
      case 'copyLast':
        // ISSUE-037：一键复制最后一条有正文的回复。
        // 为什么不放在"长按正文"上：正文是 SelectableText，长按会被系统的
        // 文本选择菜单消费（真机实测），App 层手势抢不到 —— 菜单入口无冲突。
        ChatMessage? last;
        for (final m in _reducer.msgs.reversed) {
          if (m.role == 'assistant' &&
              m.blocks.any((b) => b.kind == 'text' || b.kind == 'error')) {
            last = m;
            break;
          }
        }
        if (last == null) {
          _toast('还没有可复制的回复');
        } else {
          await _copyMessage(last);
        }
        return;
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
          // ISSUE-060：0.87.1 的 compact 响应不返 tokensBefore/estimatedTokensAfter
          // （读了也永远走兜底）。改为压缩前后各取一次会话统计自己算差值 ——
          // 数据源与用量条一致，零新增 RPC、零额外 token。
          final beforeTokens = await _refreshStats();
          // ISSUE-060 实测（v1.0.5）：~30k tokens 的会话一次 compact 要数分钟，
          // 180s 会在 pi 实际已成功并计费后才超时 —— App 报"压缩失败"、回执永远
          // 看不到（真机：$0.0287→$0.0307 已扣费但 toast 只有超时错误）。
          final r = await _svc.rpc(cmd, timeout: const Duration(minutes: 10));
          // ISSUE-061：compact 失败时 pi 也回一个 response（success=false）——
          // 此前只看 r.data，会把 "Nothing to compact" / provider 报错一律显示成
          // "压缩完成：~X → ~X"（真机小会话实测就是假成功）。先判 success。
          if (r['success'] == false) {
            final err = '${r['error'] ?? '未知错误'}';
            _toast(err.contains('Nothing to compact')
                ? '会话太小，无需压缩（未调用模型）'
                : '压缩失败: $err');
            return;
          }
          final afterTokens = await _refreshStats();
          _toast(compactReceipt(before: beforeTokens, after: afterTokens));
        } catch (e) {
          _toast('压缩失败: $e');
        }
    }
  }

  /// 长按用户消息分叉（ISSUE-012 / PRD #10）：
  /// get_fork_messages 按文本匹配 entryId → 确认 → fork 切到新分支。
  Future<void> _forkFromMessage(ChatMessage m) async {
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

  /// 请求平滑滚到底部（ISSUE-025）。
  ///
  /// 不再在这里 `jumpTo` —— 原来的瞬移正是"每行字快速上跳"的成因：
  /// 每批 delta 到达都整屏跳一次。这里只立起 follow 标志并唤醒帧驱动，
  /// 真正的滚动交给 [_followScroll] 每帧推进一小步。
  void _scrollDown() {
    // 用户正拖着列表看旧内容时，流式事件不许把跟随重新立起来——
    // 否则每来一批 delta 就把人拽回底部（ISSUE-025 要修的同一个病）。
    if (_userDragging) return;
    _follow = true;
    _startTicker();
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 窄屏（手机）下 chip + 用量放不下：用 Wrap 折行，
          // 右侧 ⋯ 菜单固定不被挤出屏幕。
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                ModelChip(
                  label: _modelChipLabel,
                  selected: !_modelUnknown,
                  onTap: _pickModel,
                ),
                ModelChip(label: '思考:$_thinking ▾', onTap: _pickThinking),
                Text(_stats, style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
                if (!_svc.isRunning)
                  GestureDetector(onTap: _refreshState, child: Text('启动引擎后可用', style: TextStyle(fontSize: 12, color: p.danger))),
              ],
            ),
          ),
          // 会话操作菜单（ISSUE-012）：重命名/克隆/导出/立即压缩
          SizedBox(
            width: 34,
            height: 34,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              icon: Icon(Icons.more_vert, size: 19, color: p.onSurfaceDim),
              onSelected: _onMenu,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'copyLast', height: 42, child: Text('复制最后回复', style: TextStyle(fontSize: 13.5))),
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
        ]),
      ),
      Expanded(
        child: _items.isEmpty
            ? Center(child: Text('引擎已就绪：$_modelId · $_thinking\n输入问题开始对话。', textAlign: TextAlign.center, style: TextStyle(color: p.onSurfaceDim, fontSize: 13, height: 1.8)))
            : NotificationListener<ScrollNotification>(
                // ISSUE-025：用户往上翻就停止自动跟随，别跟用户抢滚动条
                onNotification: _onScrollNotification,
                child: ListView.builder(
                  controller: _listCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  itemCount: _items.length,
                  // ISSUE-038：ObjectKey（消息对象身份稳定）让 ListView 复用时可对位，
                  // 避免"某条消息更新 → 整行重建"。
                  itemBuilder: (context, i) {
                    final m = _items[i];
                    return KeyedSubtree(key: ObjectKey(m), child: _render(context, m));
                  },
                ),
              ),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // ISSUE-028：待发送附件 chip（名称 + 体积 + 可删除）
            if (_pending.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final f in _pending)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InputChip(
                            avatar: Icon(
                                f.isImage ? Icons.image_outlined : Icons.description_outlined,
                                size: 17, color: p.accent),
                            label: Text('${f.name} · ${f.sizeLabel}',
                                style: const TextStyle(fontSize: 12)),
                            onDeleted: () {
                              setState(() => _pending.remove(f));
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            // ISSUE-029 阶段 2：`/` 命令补全提示。
            // 打字命令的最大弱点是"不提示就没人知道有命令"，这条就是补它的。
            if (_cmdMode) _cmdHint(p),
            Row(children: [
              // ISSUE-028：插入文件（图片走 prompt.images / 文本内联）
              IconButton(
                tooltip: '插入文件（图片/文本；PDF、Office 做不到）',
                icon: _picking
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.add_circle_outline, color: p.accent, size: 22),
                onPressed: _picking ? null : _pickAndAttach,
              ),
              Expanded(
                child: TextField(
                  controller: _input,
                  enabled: true, // 本地命令（/cd）在引擎没跑时也要能用
                  style: TextStyle(color: p.onSurface, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: _streaming ? '引擎输出中…可直接再发（将询问介入/排队）' : '发送消息…（/ 开头是本地命令，不花钱）',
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
              // ISSUE-025：手动翻上去后给一个明确的一键回底入口，
              // 否则"自动跟随被关掉"看起来像卡住了。
              if (!_follow && _items.isNotEmpty)
                IconButton(
                  tooltip: '回到底部（恢复自动跟随）',
                  icon: Icon(Icons.arrow_downward, color: p.accent, size: 20),
                  onPressed: () {
                    setState(() => _follow = true);
                    _startTicker();
                  },
                ),
              if (_streaming)
                IconButton.filled(
                  tooltip: '停止本轮输出',
                  icon: const Icon(Icons.stop),
                  color: p.scaffold,
                  onPressed: _stop,
                ),
              if (_streaming) const SizedBox(width: 6),
              IconButton.filled(
                tooltip: '发送',
                icon: const Icon(Icons.send),
                color: p.scaffold,
                onPressed: _send,
              ),
            ]),
          ]),
        ),
      ),
    ]);
  }

    /// `/` 命令补全条：本地命令 + pi 侧命令（get_commands 缓存，ISSUE-056 E 段）
  /// 横向列出匹配项，点一下补全。pi 命令用次级色底区分（它们会转发执行）。
  Widget _cmdHint(Palette p) {
    final local = commandsMatching(_cmdQuery);
    final pi = _svc.piCommands
        .where((c) => (c['name'] as String? ?? '').toLowerCase().startsWith(_cmdQuery))
        .toList();
    if (local.isEmpty && pi.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SizedBox(
        height: 34,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final c in local)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text('/${c.name}${c.args.isEmpty ? '' : ' ${c.args}'}',
                      style: const TextStyle(fontSize: 12)),
                  onPressed: () {
                    _input.text = '/${c.name}${c.args.isEmpty ? '' : ' '}';
                    _input.selection = TextSelection.collapsed(offset: _input.text.length);
                  },
                ),
              ),
            for (final c in pi)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  backgroundColor: p.surfaceAlt,
                  // 描述截断，来源放 tooltip（user/project/extension/skill 语义在 description 里）
                  label: Text('/${c['name']}',
                      style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
                  tooltip: c['description'] as String?,
                  onPressed: () {
                    _input.text = '/${c['name']} ';
                    _input.selection = TextSelection.collapsed(offset: _input.text.length);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _render(BuildContext context, ChatMessage m) {
    final p = PaletteScope.of(context);
    // ISSUE-029：本地命令回显（App 自己的提示，不是对话内容）
    if (m.role == 'system') {
      return _SystemNote(text: m.blocks.first.text);
    }
    if (m.role == 'user') {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 6),
          decoration: BoxDecoration(
            color: p.accentSoft,
            borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(22), topRight: Radius.circular(22),
                bottomLeft: Radius.circular(22), bottomRight: Radius.circular(4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // ISSUE-057：用户消息改 SelectableText 自由选取复制；
              // 原长按分叉（ISSUE-012）迁到尾部图标，避免与选区长按手势互抢。
              Flexible(
                child: SelectableText(m.blocks.first.text,
                    style: TextStyle(fontSize: 14.5, color: p.onSurface, height: 1.6)),
              ),
              IconButton(
                icon: const Icon(Icons.content_copy, size: 15),
                tooltip: '复制全文',
                color: p.onSurfaceDim,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: () => _copyMessage(m),
              ),
              IconButton(
                icon: const Icon(Icons.call_split, size: 15),
                tooltip: '从此处分叉',
                color: p.onSurfaceDim,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: () => _forkFromMessage(m),
              ),
            ],
          ),
        ),
      );
    }
    // ISSUE-037：长按助手消息 → 复制全文（用户消息的复制/分叉见上，ISSUE-057）
    return GestureDetector(
      onLongPress: () => _copyMessage(m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final b in m.blocks)
            switch (b.kind) {
              'thinking' => ThinkingCard(text: b.visible.trim()),
              'error' => _ErrorCard(text: b.text),
              'tool' => ToolCallCard(
                  toolName: b.toolName.isEmpty ? 'tool' : b.toolName,
                  args: b.args.isEmpty ? '…' : b.args.replaceAll('\n', ' '),
                  output: b.output.isEmpty ? '（运行中）' : b.output,
                  running: b.runningTool,
                ),
              // ISSUE-025：正文用 visible —— 打字机揭示到哪就渲染到哪。
              // 渲染层一期：markdown 子集本地渲染（零 token，对齐桌面 TUI）。
              _ => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: MarkdownView(
                      source: b.visible,
                      base: TextStyle(fontSize: 15, height: 1.75, color: p.onSurface)),
                ),
            },
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
