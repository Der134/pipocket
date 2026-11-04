/// P3 聊天页（ISSUE-019 接线）：由引擎事件流驱动，流式组装思考/正文/工具卡。
/// 事件语义依据 docs/rpc-probe.md 实测：message_update 的 delta 覆盖式组装，
/// message_end 为权威终稿；agent_settled 表示一轮结束并刷新统计。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'attach.dart';
import 'async_runs.dart';
import 'context_stats.dart';
import 'engine_setup.dart';
import 'usage_metrics.dart';
import 'chat_reducer.dart';
import 'compact_receipt.dart';
import 'dir_picker.dart';
import 'engine_service.dart';
import 'ui/run_recovery.dart';
import 'engine_log.dart';
import 'error_attribution.dart';
import 'extension_ui.dart';
import 'local_commands.dart';
import 'markdown_view.dart';
import 'model_default.dart';
import 'model_picker.dart';
import 'scroll_follow.dart';
import 'session_manager.dart';
import 'session_stats.dart';
import 'settings_manager.dart';
import 'shell_state.dart';
import 'team_runs.dart';
import 'ui/chat.dart';
import 'ui/engine_page.dart'; // F3（ISSUE-072）：统计条改订阅共享的 engineSelfTestReceipt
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
  final _inputFocus = FocusNode();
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

  /// ISSUE-064：「更多」按钮的锚点（见 [_showSessionMenu]）。
  final GlobalKey _moreBtnKey = GlobalKey();

  /// `/` 命令模式的补全提示（可发现性：不提示用户不会知道有这些命令）。
  String _cmdQuery = '';
  /// 是否处于 `/` 命令态。
  ///
  /// 为什么不用 `_cmdQuery.isNotEmpty` 一个变量判断：用户从空串打到 `/` 时，
  /// query 前后都是空串 —— 靠它比较会**认为界面没变化而不重建**，
  /// 补全条就永远不出现（真机上实测踩到）。
  bool _cmdMode = false;
  /// 输入框是否有可发送内容；PiComposer 的发送键使能状态依赖它。
  /// 不监听则普通打字不触发重建 → 发送键永远禁用（phase-74 真机抓到）。
  bool _canSend = false;
  bool _streaming = false;
  bool _stoppingRun = false;
  bool _abortNoticeShown = false;
  late final Object _runConsumer;
  /// A3 残余（2026-10-10 用户拍板「现在就做」）：手动压缩进行中 —— 压紧期间输入区
  /// 显示「停止」（走同一个 `abort` 链路：pi 的 `abort` → `session.abort()` →
  /// `abortCompaction()`，见 `dist/modes/rpc/rpc-mode.js:327`），避免 10 分钟超时前无法中止。
  bool _compacting = false;
  String _modelId = '…';
  String _modelProvider = '';
  String _thinking = '…';
  /// 会话名（ISSUE-095：`get_state.sessionName`；重命名后顶栏/列表立刻反映）
  String _sessionName = '';
  List<Map<String, dynamic>> _models = const [];
  String _sessionId = '';

  // ── v2 统计条（结构化字段；percent 为 0~1 小数口径转换后的值）─────────
  double? _ctxPercent;
  String _costText = '—';
  String _countText = '—';

  /// `get_session_stats` 原文（上下文/金额气泡展示完整统计用；真实数据，缺字段显示 `—`）。
  Map<String, dynamic> _statsDetail = const {};

  /// 上下文/金额胶囊的锚点（悬浮气泡贴着胶囊弹）。
  final GlobalKey _ctxChipKey = GlobalKey();
  final GlobalKey _costChipKey = GlobalKey();

  /// 连通性自检回执（显示在统计条右侧）。来源 = 跨页共享的 engineSelfTestReceipt
  /// （与引擎页 hero 同源）；冷启动那一帧由 SP 的 `engine.lastSelfTestSec` 初始化。
  String? _selfTestText;

  /// `/` 命令补全条键盘选中项（-1 = 无）。
  int _cmdIndex = -1;

  /// 会话标题（ISSUE-095：重命名后的 `sessionName` 优先，其次首条用户消息），顶栏显示用。
  String get _sessionTitle {
    if (_sessionName.isNotEmpty) return _sessionName;
    for (final m in _items) {
      if (m.role == 'user' && m.blocks.isNotEmpty) {
        final s = m.blocks.first.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (s.isNotEmpty) return s;
      }
    }
    return '新会话';
  }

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
    // 设计顶栏 chip：`DeepSeek · deepseek-v4-flash`（provider 已知时带前缀）
    if (!_modelUnknown) {
      return _modelProvider.isEmpty ? _modelId : '$_modelProvider · $_modelId';
    }
    if (_modelFallback.isNotEmpty) return '$_modelFallback（未生效）';
    return '未配置模型';
  }

  /// 手机窄屏（360dp）用**短模型名**：设计稿手机版显示的是 provider 短名（如 `deepseek`）。
  /// 用户硬要求五项同行且都要看得见 ⇒ 窄屏必须短写。
  String get _modelChipLabelProvider {
    if (!_modelUnknown && _modelProvider.isNotEmpty) return _modelProvider;
    final src = _modelUnknown
        ? (_modelFallback.isNotEmpty ? _modelFallback : '未配置模型')
        : _modelId;
    final seg = src.split('/').last.split('-');
    if (seg.length >= 2) return seg.sublist(seg.length - 2).join('-');
    return src;
  }

  /// 用户消息回显抑制（ISSUE-012）在 [ChatReducer.pendingUserEcho] 里
  /// （ISSUE-033 起随状态机走）：本地已渲染的消息在 message_start 回显时跳过；
  /// 流式中 steer/followUp 排队的消息则在回显时正式吸收进列表。

  /// 命令条键盘导航（设计 §3.8）：全局硬件键拦截。
  ///
  /// 为什么不用 Shortcuts/CallbackShortcuts：单行 TextField 会把 ↑/↓（Home/End）
  /// 与 Tab（焦点遍历）在自身 focus 节点消费掉，祖先 Shortcuts 根本收不到
  /// （手机横屏外接/模拟键盘实测）。`HardwareKeyboard.addHandler` 在焦点分发
  /// 之前调用，命中命令条时返回 true 截断，其余键原样放行。
  bool _onHardwareKey(KeyEvent e) {
    if (e is! KeyDownEvent || !_cmdMode) return false;
    if (_cmdItems.isEmpty) return false;
    if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
      _moveCmd(1);
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
      _moveCmd(-1);
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.tab) {
      _completeCmd();
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      setState(() => _cmdIndex = -1);
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    _runConsumer = _sess.attachConsumer();
    _sub = _svc.events.listen(_onEvent);
    // ISSUE-056：扩展的 set_editor_text 直接落到输入框（其余 fire-and-forget 上引擎页卡）。
    _extSub = _svc.extensionUi.listen((r) {
      if (r is SetEditorTextRequest && mounted) _input.text = r.text;
    });
    _sess.sessionChanged.addListener(_onSessionChanged);
    _svc.runBarrierVersion.addListener(_onRunBarrierChanged);
    _svc.status.addListener(_onEngineRunningChanged);
    _input.addListener(_onInputChanged); // ISSUE-029：/ 命令补全提示
    // ISSUE-056（E17）：get_commands 缓存更新时重画补全条。
    _svc.commandsVersion.addListener(_onCommandsChanged);
    if (_svc.isRunning) _refreshState();
    // F3（ISSUE-072）：统计条此前只读一次 SP、不订阅共享回执 —— 引擎页已变成失败态
    // （或更新的成功值）时，统计条仍停在旧的「上次自检 Ns ✓」。改为订阅同源 notifier。
    engineSelfTestReceipt.addListener(_onEngineSelfTestReceipt);
    _loadSelfTestReceipt();
    // 后台运行完成通知：每 12s 扫一次 run 目录（纯文件读，零 token），发现 live→终态就提示。
    _asyncWatch = Timer.periodic(const Duration(seconds: 12), (_) => _watchAsyncRuns());
  }

  void _onCommandsChanged() {
    if (mounted) setState(() {});
  }

  void _onRunBarrierChanged() {
    if (mounted) setState(() { if (!_svc.hasRunBarrier) _stoppingRun = false; });
    if (!_svc.runUnknown) _abortNoticeShown = false;
    if (mounted && _svc.runUnknown && !_abortNoticeShown) {
      _abortNoticeShown = true;
      final token = _svc.sessionToken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _svc.runUnknown && token == _svc.sessionToken) {
          showRunRecovery(context, _svc);
        }
      });
    }
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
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
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _ticker?.dispose();
    _sess.sessionChanged.removeListener(_onSessionChanged);
    _svc.runBarrierVersion.removeListener(_onRunBarrierChanged);
    _svc.status.removeListener(_onEngineRunningChanged);
    _input.removeListener(_onInputChanged);
    _svc.commandsVersion.removeListener(_onCommandsChanged);
    engineSelfTestReceipt.removeListener(_onEngineSelfTestReceipt);
    _sub?.cancel();
    _sess.detachConsumer(_runConsumer);
    _extSub?.cancel();
    _asyncWatch?.cancel();
    _input.dispose();
    _inputFocus.dispose();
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

  int _refreshSerial = 0;
  Future<void> _refreshState() async {
    final serial = ++_refreshSerial;
    final ticket = _sess.captureRead();
    if (ticket == null) return;
    bool valid() => mounted && serial == _refreshSerial && _sess.accepts(ticket);
    try {
      final st = await _sess.readRpc(ticket, {'type': 'get_state'}, timeout: const Duration(seconds: 8));
      final data = st['data'] as Map<String, dynamic>? ?? {};
      // ISSUE-094：冷启动后 `currentSessionFile` 无人写入 ⇒ 引擎栏「导出 HTML」报
      // `Bad state: 当前没有会话文件`、会话列表也没有「当前会话」高亮。这里用**已有**回执补齐（零额外 RPC）。
      if (!valid() || !_sess.applyState(data, ticket)) return;
      final rawModel = (data['model']?['id'] ?? '—') as String;
      final isUnknown = rawModel.isEmpty || rawModel == 'unknown' || rawModel == '—';
      setState(() {
        _modelId = rawModel;
        _modelProvider = (data['model']?['provider'] as String?) ?? _modelProvider;
        _modelUnknown = isUnknown;
        _thinking = (data['thinkingLevel'] ?? '—') as String;
        _sessionId = (data['sessionId'] ?? '') as String;
        // ISSUE-095：pi 的 get_state 本来就回 `sessionName`，之前完全没用 ⇒ 重命名无可见效果
        _sessionName = ((data['sessionName'] as String?) ?? '').trim();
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
          final label = defaultModelLabel(s);
          if (valid()) setState(() => _modelFallback = label);
        } catch (_) {}
      } else if (_modelFallback.isNotEmpty) {
        if (valid()) setState(() => _modelFallback = '');
      }
      if (!valid()) return;
      final hist = await _sess.readRpc(ticket, {'type': 'get_entries'}, timeout: const Duration(seconds: 15));
      if (!valid()) return;
      final entries = (hist['data']?['entries'] as List?) ?? const [];
      _reducer.reset();
      _itemsDirty = true; // ISSUE-038
      for (final e in entries) {
        if (e is Map && e['type'] == 'message') {
          _reducer.absorbMessage((e['message'] as Map?)?.cast<String, dynamic>(),
              notifyFailure: true);
        }
      }
      await _refreshStats(ticket: ticket, refreshSerial: serial);
      if (valid()) setState(() {});
    } catch (_) {}
  }

  /// 上下文/金额胶囊 → **贴键悬浮气泡**，内容取 `get_session_stats` 原文（真实值，缺字段 `—`）。
  /// 上下文额外按需取 `get_state.model.contextWindow`（只在打开气泡时取一次，不做轮询）。
  Future<void> _showStatsBubble(String title, GlobalKey anchorKey) async {
    final t = PiTokens.of(context);
    final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final d = _statsDetail;
    final tok = (d['tokens'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final rows = <(String, String)>[];
    if (title.startsWith('上下文')) {
      var window = '—';
      try {
        final st = await _svc.rpc({'type': 'get_state'});
        final sd = st['data'] as Map<String, dynamic>? ?? const {};
        final model = sd['model'] as Map<String, dynamic>?;
        final cw = (model?['contextWindow'] as num?)?.toInt();
        if (cw != null && cw > 0) window = '$cw tokens';
      } catch (_) {}
      rows.addAll([
        ('上下文占用', _ctxPercent == null ? '—' : '${(_ctxPercent! * 100).toStringAsFixed(2)}%'),
        ('上下文窗口', window),
        ('已用 tokens', tok['total']?.toString() ?? '—'),
        if (tok['input'] != null) ('输入 tokens', '${tok['input']}'),
        if (tok['output'] != null) ('输出 tokens', '${tok['output']}'),
        if (tok['cached'] != null) ('缓存 tokens', '${tok['cached']}'),
        ('消息条数', d['totalMessages']?.toString() ?? '—'),
      ]);
    } else {
      rows.addAll([
        ('本会话花费', d['cost'] == null ? '—' : '\$${(d['cost'] as num).toStringAsFixed(4)}'),
        ('消息条数', d['totalMessages']?.toString() ?? '—'),
        ('累计 tokens', tok['total']?.toString() ?? '—'),
        if (tok['input'] != null) ('输入 tokens', '${tok['input']}'),
        if (tok['output'] != null) ('输出 tokens', '${tok['output']}'),
        if (tok['cached'] != null) ('缓存 tokens', '${tok['cached']}'),
      ]);
    }
    if (!mounted) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final pos = RelativeRect.fromLTRB(
      topLeft.dx,
      topLeft.dy + box.size.height + 4,
      overlay.size.width - topLeft.dx - box.size.width,
      0,
    );
    await showMenu<void>(
      context: context,
      position: pos,
      color: t.floatBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: t.borderStrong),
      ),
      items: [
        PopupMenuItem<void>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: piText(t, size: 12, weight: FontWeight.w700, color: t.text)),
              const SizedBox(height: 8),
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(children: [
                    Text(r.$1, style: piText(t, size: 11, color: t.text2)),
                    const Spacer(),
                    Text(r.$2,
                        style: piText(t, size: 11, mono: true, weight: FontWeight.w600, color: t.text)),
                  ]),
                ),
            ]),
          ),
        ),
      ],
    );
  }

  /// 拉取会话统计并刷新用量条；返回本次 `contextUsage.tokens`（拿不到返回 null）。
  /// ISSUE-060：compact 回执要用它算压缩前后差值。
  int _statsSerial = 0;
  Future<int?> _refreshStats({SessionReadTicket? ticket, int? refreshSerial}) async {
    ticket ??= _sess.captureRead();
    if (ticket == null) return null;
    final serial = ++_statsSerial;
    bool valid() => mounted && serial == _statsSerial && _sess.accepts(ticket!) &&
        (refreshSerial == null || refreshSerial == _refreshSerial);
    try {
      final s = await _sess.readRpc(ticket, {'type': 'get_session_stats'});
      final d = s['data'] as Map<String, dynamic>? ?? {};
      // 实测修正（ISSUE-018 复测）：percent 已是百分数单位（如 0.15 = 0.15%），
      // 进度条需要 0~1 小数，这里换算（占位时置 null，整条不消失，ISSUE-060）。
      // pi 1.3.0：contextUsage 键存在即权威；压缩后为 null 时不回落累计 tokens.total。
      final rawPct = await _svc.percentFromStats(d, expected: ticket.engine);
      if (!valid()) return null;
      final tokens = contextTokensFromStats(d);
      setState(() {
        _statsDetail = d;
        _ctxPercent = rawPct == null ? null : (rawPct / 100).clamp(0.0, 1.0);
        _costText = d['cost'] == null ? '—' : '\$${(d['cost'] as num).toStringAsFixed(2)}';
        _countText = d['totalMessages'] == null ? '—' : '${d['totalMessages']} 条';
      });
      return tokens;
    } catch (_) {
      return null;
    }
  }

  /// 引擎事件 → UI。状态变更全部在 [ChatReducer.handleEvent] 里完成
  /// （ISSUE-033，可被纯 dart 测试覆盖），本方法只负责 UI 副作用：
  /// setState 时机、Ticker、滚动、统计刷新。
  void _onEvent(Map<String, dynamic> e) {
    if (!mounted) return;
    _itemsDirty = true; // Reducer state may change before a malformed event throws.
    final EventOutcome? o;
    try {
      // Acknowledges reducer consumption only, not rendering or asynchronous work.
      o = _sess.consumeRunEvent(e, _runConsumer, () => _reducer.handleEvent(e));
    } catch (error) {
      _toast('事件处理失败：${redactForUi(error)}');
      return;
    }
    if (o == null) return;
    if (o.streamStarted) {
      setState(() => _streaming = true);
    }
    if (o.streamEnded) {
      setState(() { _streaming = false; _stoppingRun = false; });
      _refreshStats();
    }
    if (o.ticker) _startTicker();
    if (o.structural && mounted) setState(() {});
    if (o.scroll) _scrollDown();
  }

  /// 模型选择：数据源 get_available_models，选择后 set_model 即时生效
  Future<void> _pickModel() async {
    if (!_svc.isRunning) return;
    final ticket = _sess.captureRead();
    if (ticket == null) return;
    List<Map<String, dynamic>> models = _models;
    if (models.isEmpty) {
      try {
        final r = await _sess.readRpc(ticket, {'type': 'get_available_models'});
        if (!mounted || !_sess.accepts(ticket)) return;
        models = ((r['data']?['models'] as List?) ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((m) => m.cast<String, dynamic>())
            .toList();
        _models = models;
      } catch (_) {}
    }
    if (!mounted) return;
    // 2C-C1：按 pi 条目的 `type` 分组 —— 对话模型可点；分类器 · 决策模型单列只读
    // （它们走 codemode 的 models.classify() / Decisions API，set_model 只设聊天模型）。
    // pi 1.3.0 / OpenRouter 按 key 列表：同一分组内加搜索，避免上百条模型翻找。
    final t = PiTokens.of(context);
    final searchCtrl = TextEditingController();
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            final groups = groupModels(filterModels(models, searchCtrl.text));
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
                child: ListView(shrinkWrap: true, children: [
                  const Padding(padding: EdgeInsets.all(12), child: Text('选择模型')),
                  if (models.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: t.fieldBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.border, width: t.cardBorderWidth),
                          boxShadow: t.fieldShadow.isEmpty ? null : t.fieldShadow,
                        ),
                        child: Row(children: [
                          const SizedBox(width: 10),
                          Icon(Icons.search, size: 15, color: t.text3),
                          const SizedBox(width: 7),
                          Expanded(
                            child: TextField(
                              controller: searchCtrl,
                              onChanged: (_) => setSheetState(() {}),
                              style: piText(t, size: 12.5, color: t.text),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 9),
                                hintText: '搜索模型 / 供应商（空格分词）',
                                hintStyle: piText(t, size: 12.5, color: t.text3),
                              ),
                            ),
                          ),
                          if (searchCtrl.text.isNotEmpty)
                            IconButton(
                              icon: Icon(Icons.close, size: 16, color: t.text3),
                              onPressed: () {
                                searchCtrl.clear();
                                setSheetState(() {});
                              },
                            ),
                        ]),
                      ),
                    ),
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
          if (models.isNotEmpty &&
              searchCtrl.text.trim().isNotEmpty &&
              groups.every((g) => g.rows.isEmpty))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text('没有匹配的模型，换个关键词试试。',
                  style: piText(t, size: 12.5, color: t.text3, height: 1.7)),
            ),
          for (final g in groups)
            if (g.rows.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                child: Text(g.title,
                    style: piText(t, size: 11.5, weight: FontWeight.w600, color: t.text2)),
              ),
              if (g.note != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Text(g.note!, style: piText(t, size: 11, height: 1.5, color: t.text3)),
                ),
              for (final row in g.rows)
                ListTile(
                  dense: true,
                  enabled: row.selectable,
                  title: Row(children: [
                    Flexible(
                      child: Text('${row.model['provider']}/${row.model['id']}',
                          overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
                    ),
                    // 3B：pi 1.1.0 新增模型（claude-haiku-5-5 / gpt-6-luna）打 NEW
                    if (row.isNew) ...[
                      const SizedBox(width: 6),
                      PiBadge(label: 'NEW', fg: t.accent, mono: false, fontSize: 10),
                    ],
                  ]),
                  subtitle: row.model['name'] == null
                      ? null
                      : Text('${row.model['name']}', style: const TextStyle(fontSize: 11.5)),
                  trailing: row.selectable && row.model['id'] == _modelId
                      ? const Icon(Icons.check, size: 18)
                      : null,
                  onTap: row.selectable
                      ? () async {
                          Navigator.pop(ctx);
                          try {
                            await _sess.setModel('${row.model['provider']}', '${row.model['id']}');
                            // 固化默认模型（真机 v1.2.48：pi 的 RPC set_model 不带 persist ⇒ 默认模型不落盘，
                            // 引擎/App 重启后回到旧默认）。这里按 pi 的 settings.json 键名合并写回。
                            try {
                              await SettingsManager.instance.writeSettings(defaultModelPatch(
                                  '${row.model['provider']}', '${row.model['id']}'));
                            } catch (_) {}
                            final ticket = _sess.captureRead();
                            if (ticket == null) return;
                            final st = await _sess.readRpc(ticket, {'type': 'get_state'}, timeout: const Duration(seconds: 8));
                            final data = st['data'] as Map<String, dynamic>? ?? {};
                            if (mounted && _sess.accepts(ticket)) {
                              setState(() {
                                _modelId = (data['model']?['id'] ?? _modelId) as String;
                                _modelProvider =
                                    (data['model']?['provider'] as String?) ?? _modelProvider;
                                _thinking = (data['thinkingLevel'] ?? _thinking) as String;
                              });
                              final label = _modelProvider.isEmpty ? _modelId : '$_modelProvider · $_modelId';
                              _toast('已切换并设为默认模型：$label（重启后仍生效）');
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('切换失败: ${redactForUi(e)}')));
                            }
                          }
                        }
                      : null,
                ),
            ],
                ]),
              ),
            );
          },
        ),
      );
    } finally {
      searchCtrl.dispose();
    }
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
                  await _sess.setThinking(lv);
                  await _refreshState();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('设置失败: ${redactForUi(e)}')));
                  }
                }
              },
            ),
        ]),
      ),
    );
  }

  /// debug 自检：程序化发送英文提示，验证 bash 工具链（绕过 adb 输入法乱码问题）。
  /// v2：记录耗时回执（统计条右侧「上次自检 Ns ✓」，持久化）。
  Future<void> _selfTest() async {
    if (_sess.isBusy) { _toast('正在切换会话/请稍候'); return; }
    const text = 'Use your bash tool to run: echo hello-pocket-99 then report its output.';
    late final Future<Map<String, dynamic>> sending;
    try {
      sending = _sess.runPrompt({'type': 'prompt', 'message': text});
    } catch (e) { _toast(redactForUi(e)); return; }
    setState(() {
      final m = ChatMessage('user')..blocks.add(ChatBlock('text')..text = text);
      _reducer.msgs.add(m);
      _itemsDirty = true; // ISSUE-038
      _streaming = true;
    });
    _scrollDown();
    final sw = Stopwatch()..start();
    try {
      final r = await sending;
      if (_handledNoRun(r)) {
        if (mounted) setState(() => _streaming = false);
        return;
      }
      sw.stop();
      final secs = sw.elapsedMilliseconds / 1000;
      // F3 同源：写共享 notifier 让引擎页 hero 即时刷新；赋同值不通知，本地也同步一次。
      final receipt = '上次自检 ${secs.toStringAsFixed(1)}s ✓';
      engineSelfTestReceipt.value = receipt;
      if (mounted) setState(() => _selfTestText = receipt);
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble('engine.lastSelfTestSec', secs);
    } catch (e) {
      if (mounted) setState(() => _streaming = false);
    }
  }

  /// F3（ISSUE-072）：自检回执改为**跨页同源** —— 订阅引擎页写出的
  /// [engineSelfTestReceipt]，与 hero 副标题/引擎面板用同一个值。
  void _onEngineSelfTestReceipt() {
    final v = engineSelfTestReceipt.value;
    if (!mounted || v == null || v == _selfTestText) return;
    setState(() => _selfTestText = v);
  }

  /// 冷启动/进程内还没有回执时，仍从 SP 初始化一次（SP 只存**成功**值；失败态只在内存里）。
  Future<void> _loadSelfTestReceipt() async {
    // 本进程内已跑过自检 → 共享值最新（含失败态），别用 SP 旧成功回执覆盖它
    // （与 engine_page._loadReceipt 的 F1 守卫同一条规则）。
    final shared = engineSelfTestReceipt.value;
    if (shared != null) {
      _selfTestText = shared; // initState 期间同步取到，首帧即显示；后续变化由监听刷新
      return;
    }
    try {
      final sp = await SharedPreferences.getInstance();
      final secs = sp.getDouble('engine.lastSelfTestSec');
      if (secs != null && mounted && engineSelfTestReceipt.value == null) {
        setState(() => _selfTestText = '上次自检 ${secs.toStringAsFixed(1)}s ✓');
      }
    } catch (_) {}
  }

  /// 统计条右侧是**一行裸 Text**（ui/chat.dart:590 无 Flexible/maxLines/ellipsis）：
  /// F2a 起失败回执带「（原始错误：…）」、最长约 260 字符，直接塞进去会横向溢出，
  /// 这里限长显示；**完整**回执在引擎页 hero 副标题上。
  String? get _selfTestBarText {
    final s = _selfTestText;
    if (s == null || s.length <= 32) return s;
    return '${s.substring(0, 32)}…';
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
        final desired = await WorkspaceManager.instance.currentPath() ??
            await WorkspaceManager.instance.defaultPath();
        final effective = _sess.effectiveWorkspace;
        _note('运行工作区：${_svc.isRunning ? effective ?? "未知，等待同步" : "未运行"}\n'
            '已保存工作区（下次启动）：$desired');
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

      // ISSUE-083（F3）：/import 与 /tree —— 都是本地执行，零模型调用。
      case 'import':
        return _cmdImport(cmd.arg);

      case 'tree':
        return _cmdTree();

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
          try {
            final sending = _sess.runPrompt({'type': 'prompt', 'message': msg}, timeout: null);
            _input.clear();
            unawaited(sending.then<void>((r) {
              if (r['success'] != true && mounted) _note('转发 `$msg` 失败：${r['error'] ?? '未知错误'}');
            }, onError: (Object e) { if (mounted) _note('转发失败：${redactForUi(e)}'); }));
          } catch (e) { _toast('转发失败：${redactForUi(e)}'); }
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

  /// `/import <文件路径>`（ISSUE-083 F3）：导入 pi 会话 JSONL 并切过去。零模型调用。
  ///
  /// 与 `/cd` 同口径：流式输出中拒绝（`switch_session` 会把引擎 runtime 整个换掉）。
  Future<bool> _cmdImport(String arg) async {
    if (arg.isEmpty) {
      final cur = await WorkspaceManager.instance.currentPath() ??
          await WorkspaceManager.instance.defaultPath();
      _note('用法：`/import <会话文件.jsonl>`\n'
          '例如：`/import /sdcard/Download/2026-10-09T13-15-29-232143Z_xxx.jsonl`\n'
          '也支持相对路径（相对当前工作区 $cur）。\n'
          '导入会把文件复制到会话目录并按文件里的工作区切过去，过程中不调用模型。');
      return true;
    }
    if (_streaming || _svc.hasRunBarrier) {
      _note('引擎正在输出，暂时不能导入会话。\n'
          '先点停止（或等这一轮结束）再 `/import`。');
      return true;
    }
    final cur = _svc.isRunning ? _sess.effectiveWorkspace :
        await WorkspaceManager.instance.currentPath() ?? await WorkspaceManager.instance.defaultPath();
    if (cur == null && !arg.startsWith('/')) {
      _note('运行工作区未知，请使用绝对路径');
      return true;
    }
    final target = resolveToAbsolute(arg, cur ?? '/');
    _note('正在导入：$target');
    try {
      final r = await _sess.importSessionFile(target);
      _note(r.ok ? '✔ ${r.message}' : '✘ 导入失败：${r.message}');
    } catch (e) {
      _note('✘ 导入失败：${redactForUi(e)}');
    }
    return true;
  }

  /// `/tree`（ISSUE-083 F3）：会话树只读概览。零模型调用。
  Future<bool> _cmdTree() async {
    if (!_svc.isRunning) {
      _note('引擎未运行，读不到会话树。先启动引擎。');
      return true;
    }
    try {
      _note(await _sess.treeOverview());
    } catch (e) {
      _note('✘ 读会话树失败：${redactForUi(e)}');
    }
    return true;
  }

  Future<bool> _cmdCd(String arg) async {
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
      final cur = _svc.isRunning ? _sess.effectiveWorkspace :
          await ws.currentPath() ?? await ws.defaultPath();
      if (cur == null && !arg.startsWith('/')) {
        _note('运行工作区未知，请使用绝对路径');
        return true;
      }
      target = resolveToAbsolute(arg, cur ?? '/');
    }

    _note('正在进入工作区：$target');
    WorkspaceEnterResult r;
    try {
      if (_svc.hasRunBarrier) {
        if (!mounted || !await confirmStopAndSwitch(context) || !mounted) return true;
        r = await _sess.stopAndEnterWorkspace(target);
      } else {
        r = await _sess.enterWorkspace(target);
      }
    }
    catch (e) { _note('✘ 没能进入该工作区：${redactForUi(e)}'); return true; }
    // 成功时 enterWorkspace 会触发 sessionChanged → 本页 _refreshState 重建消息列表
    _note(r.ok
        ? '✔ ${r.message}\n已选择：$target'
        : '✘ 没能进入该工作区：${r.message}');
    return true;
  }

  /// 输入框内容变化：维护 `/` 命令补全提示与发送键使能，避免每键都重建整页。
  void _onInputChanged() {
    final raw = _input.text;
    final canSend = raw.trim().isNotEmpty;
    final inCmd = raw.startsWith('/') && !raw.contains(' ');
    final q = inCmd ? raw.substring(1).toLowerCase() : '';
    if (inCmd != _cmdMode || q != _cmdQuery || canSend != _canSend) {
      if (mounted) {
        setState(() {
          _cmdMode = inCmd;
          _cmdQuery = q;
          _canSend = canSend;
        });
      }
    }
  }

  Future<void> _send() async {
    if (_sess.isBusy) { _toast('正在切换会话/请稍候'); return; }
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
        if (cmd.known || !_svc.piCommands.any((c) => c['name'] == cmd.name)) _input.clear();
        await _handleLocalCommand(cmd);
        return; // ← 零 token
      }
    }

    if (!_svc.isRunning) {
      if (hasFiles) _toast('启动引擎后才能发送附件');
      return;
    }

    // ISSUE-028：附件组装（纯函数，见 attach.dart）
    // ISSUE-093：把「当前模型是否支持图像」传进去 ⇒ 回显文案与事实一致
    final composed = composePrompt(text, _pending,
        imagesSupported: _currentModelSupportsImages());

    if (_streaming) {
      if (await _sendDuringStream(composed.message, images: composed.images)) _clearPending();
      return;
    }
    final images = composed.images;
    late final Future<Map<String, dynamic>> sending;
    try {
      sending = _sess.runPrompt({'type': 'prompt', 'message': composed.message,
        if (images.isNotEmpty) 'images': images});
    } catch (e) { _toast('发送失败: ${redactForUi(e)}'); return; }
    _input.clear();
    // 本地回显必须与发出的 message **逐字一致**：message_start 回显去重按文本
    // 匹配（ISSUE-012），不一致就会出现"自己渲染的 + 引擎回显的"两份。
    _reducer.pendingUserEcho.add({'text': composed.message, 'mode': 'local'});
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
      final r = await sending;
      // ISSUE-079（pi 1.0.4）：disposition=handled ⇒ 输入被扩展命令/处理器消费，**本轮不起 run**，
      // 不能等 agent_settled（永不到来，UI 会一直转圈）。见 1.0.4 rpc-client.js 注释。
      if (_handledNoRun(r) && mounted) {
        setState(() => _streaming = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('该输入已由扩展处理（本轮不调用模型）')));
      }
    } catch (e) {
      setState(() => _streaming = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('发送失败: ${redactForUi(e)}')));
      }
    }
  }

  /// ISSUE-079：pi 1.0.4 的 `prompt`/`steer`/`follow_up` 响应带 `data.disposition`；
  /// `handled` = 被扩展命令/处理器消费、不会起 run ⇒ 不得等 `agent_settled`。
  static bool _handledNoRun(Map<String, dynamic> r) =>
      (r['data'] as Map<String, dynamic>?)?['disposition'] == 'handled';

  // ── ISSUE-028：附件选取与清理 ─────────────────────────────────────────

  void _clearPending() {
    if (_pending.isNotEmpty) {
      _pending.clear();
      _itemsDirty = false;
      if (mounted) setState(() {});
    }
  }

  /// SAF 选文件 → 闸口校验 → 读取内容 → 进待发送列表。
  ///
  /// ISSUE-093（2026-10-10，用户拍板方案 A）：**图片附件在「当前模型不支持图像输入」时必须提示**，
  /// 并给出「一键切到支持图像的模型」。真机实测：`deepseek-v4-pro`（`input:["text"]`）下附图，
  /// 模型只会回「I can't read the image」——图根本没送达，而旧文案还写「已作为视觉输入」。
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
      // ISSUE-093：图片 + 当前模型不支持图像 ⇒ 先问（切换/仍然添加/取消）
      if (base64 != null) {
        final act = await _guardImageCapability(name);
        if (act == 'cancel') return;
        if (act == 'switched') _toast('已切换到支持图像的模型');
      }
      String? textContent;
      if (base64 == null) {
        try {
          textContent = await File(path).readAsString();
        } catch (e) {
          _toast('读取文件内容失败：${redactForUi(e)}');
          return;
        }
      }
      setState(() {
        _pending.add(PendingAttachment(
            name: name, path: path, mime: mime, size: size,
            textContent: textContent, base64: base64));
      });
    } catch (e) {
      _toast('选择文件失败：${redactForUi(e)}');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// 当前模型是否支持图像输入（目录未知时**不**打扰用户：返回 true，保持既有行为）。
  bool _currentModelSupportsImages() {
    if (_models.isEmpty) return true;
    final m = findModel(_models, _modelProvider, _modelId);
    return m == null ? true : modelSupportsImages(m);
  }

  /// ISSUE-093：图片能力闸口。返回 `'ok'`（模型本就支持）/`'kept'`（用户坚持添加）/
  /// `'switched'`（已切到支持图像的模型）/`'cancel'`。
  Future<String> _guardImageCapability(String fileName) async {
    if (!_svc.isRunning) return 'ok';
    final ticket = _sess.captureRead();
    if (ticket == null) return 'cancel';
    if (_models.isEmpty) {
      try {
        final r = await _sess.readRpc(ticket, {'type': 'get_available_models'});
        if (!mounted || !_sess.accepts(ticket)) return 'cancel';
        _models = ((r['data']?['models'] as List?) ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((m) => m.cast<String, dynamic>())
            .toList();
      } catch (_) {}
    }
    if (_models.isEmpty) return 'ok';
    final cur = findModel(_models, _modelProvider, _modelId);
    if (cur == null || modelSupportsImages(cur)) return 'ok';

    final vision = visionModels(_models, preferProvider: _modelProvider);
    final first = vision.isEmpty ? null : vision.first;
    if (!mounted) return 'ok';
    final t = PiTokens.of(context);
    final pick = await piSheet<String>(
      context,
      Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Text(
              '当前模型不支持图像输入',
              style: piText(t, size: 14, weight: FontWeight.w700, color: t.text),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              '「${_modelProvider.isEmpty ? '' : '$_modelProvider · '}$_modelId」只接受文本输入。'
              '附图仍会发出，但**模型看不到图**（真机实测只会回「读不到图片」）。\n'
              '「$fileName」已选好，切模型后会继续添加。',
              style: piText(t, size: 12, height: 1.6, color: t.text2),
            ),
          ),
          if (first != null)
            ListTile(
              dense: true,
              leading: Icon(Icons.image_outlined, size: 18, color: t.accent),
              title: Text('切换到 ${first['provider']}/${first['id']}（支持图像）',
                  style: piText(t, size: 13, color: t.text)),
              onTap: () => Navigator.of(context).pop('switch'),
            ),
          ListTile(
            dense: true,
            leading: Icon(Icons.attachment_outlined, size: 18, color: t.text2),
            title: Text('仍然添加（模型可能读不到）', style: piText(t, size: 13, color: t.text)),
            onTap: () => Navigator.of(context).pop('keep'),
          ),
          ListTile(
            dense: true,
            leading: Icon(Icons.close, size: 18, color: t.text3),
            title: Text('取消', style: piText(t, size: 13, color: t.text3)),
            onTap: () => Navigator.of(context).pop('cancel'),
          ),
        ]),
      ),
    );
    if (pick == 'switch' && first != null) {
      try {
        await _sess.setModel('${first['provider']}', '${first['id']}');
        final ticket = _sess.captureRead();
        if (ticket == null) return 'ok';
        final st = await _sess.readRpc(ticket, {'type': 'get_state'});
        if (!mounted || !_sess.accepts(ticket)) return 'ok';
        setState(() {
          _modelProvider = (st['data']?['model']?['provider'] ?? first['provider']) as String;
          _modelId = (st['data']?['model']?['id'] ?? first['id']) as String;
        });
        return 'switched';
      } catch (e) {
        _toast('切换模型失败：${redactForUi(e)}');
        return 'ok';
      }
    }
    return pick == 'cancel' ? 'cancel' : 'ok';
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
  Future<bool> _sendDuringStream(String text,
      {List<Map<String, String>> images = const []}) async {
    // v2（设计 D.4）：记忆优先（设置「消息队列」可改回每次询问）；
    // 未记忆时弹居中单选卡片，选择后写入记忆。
    final sp = await SharedPreferences.getInstance();
    final remembered = sp.getString('streamingBehavior');
    String? mode;
    if (remembered == 'steer' || remembered == 'followUp') {
      mode = remembered;
    } else {
      mode = await _askStreamingBehavior();
      if (mode == null) return false;
      await sp.setString('streamingBehavior', mode);
    }
    if (mode == null) return false;
    return _sendQueued(text, mode, images);
  }

  Future<String?> _askStreamingBehavior() {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) {
        var selected = 'steer';
        final t = PiTokens.of(ctx);
        Widget option(String value, String title, String desc, {bool recommended = false}) {
          final sel = selected == value;
          return InkWell(
            onTap: () => setSt(() => selected = value),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              margin: const EdgeInsets.only(top: 9),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              decoration: BoxDecoration(
                color: sel ? t.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: sel ? t.accentStrong : t.border, width: sel ? 1.5 : 1),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 17,
                  height: 17,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sel ? t.accent : Colors.transparent,
                    border: Border.all(color: sel ? t.accent : t.borderStrong, width: 1.5),
                  ),
                  child: sel
                      ? Center(
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle, color: Colors.white),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(title,
                          style: piText(t, size: 14, weight: FontWeight.w600, color: t.text)),
                      if (recommended) ...[
                        const SizedBox(width: 6),
                        PiBadge(label: '推荐', fg: t.ok, mono: false, fontSize: 10),
                      ],
                    ]),
                    const SizedBox(height: 3),
                    Text(desc, style: piText(t, size: 12, height: 1.5, color: t.text2)),
                  ]),
                ),
              ]),
            ),
          );
        }

        return AlertDialog(
          title: const Text('当前正在生成回复'),
          content: SizedBox(
            width: 430,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('选择这条消息如何进入对话。该选择会被记住，用于后续流式期间的发送。',
                  style: piText(t, size: 12.5, height: 1.6, color: t.text2)),
              option('steer', '同轮换口 steer',
                  '立即打断当前生成，把新指令并入本轮，模型以新方向继续回答。',
                  recommended: true),
              option('followUp', '排队下一轮 followUp',
                  '本轮回答完整结束后再执行，多用于补充需求不打断输出。'),
            ]),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('取消', style: piText(t, size: 13, color: t.text2)),
            ),
            PiPrimaryButton(
              label: '确认发送',
              expand: false,
              height: 36,
              onTap: () => Navigator.pop(ctx, selected),
            ),
          ],
        );
      }),
    );
  }

  /// 实际投递流式消息（记忆模式或弹窗选择后）。
  Future<bool> _sendQueued(
      String text, String mode, List<Map<String, String>> images) async {
    late final Future<Map<String, dynamic>> sending;
    try {
      final command = {'type': 'prompt', 'message': text,
        if (images.isNotEmpty) 'images': images};
      sending = mode == 'steer' ? _sess.steerPrompt(command) : _sess.followUpPrompt(command);
    } catch (e) { _toast('发送失败: ${redactForUi(e)}'); return false; }
    _input.clear();
    _reducer.pendingUserEcho.add({'text': text, 'mode': 'absorb'});
    try {
      await sending;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mode == 'steer' ? '已排队（steer，尽快介入）' : '已排队（followUp，等本轮完成）')));
      }
    } catch (e) {
      _reducer.pendingUserEcho.removeWhere((r) => r['text'] == text);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('发送失败: ${redactForUi(e)}')));
      }
    }
    return true;
  }

  Future<void> _stop() async {
    if (_stoppingRun) return;
    try {
      final stopping = _sess.abortRun();
      setState(() => _stoppingRun = true);
      _toast('停止中/请稍候');
      await stopping;
    } catch (e) {
      if (mounted) {
        setState(() => _stoppingRun = false);
        _toast('停止失败：${redactForUi(e)}');
      }
    }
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
          // ISSUE-095：立刻回读 get_state 的 sessionName，顶栏当场改名（否则看起来「没反应」）
          if (mounted) await _refreshState();
          _toast('已重命名');
        } catch (e) {
          _toast('失败: ${redactForUi(e)}');
        }
      case 'clone':
        try {
          await _sess.cloneSession();
          _toast('已克隆为新会话');
        } catch (e) {
          _toast('失败: ${redactForUi(e)}');
        }
      case 'export':
        try {
          if (_sessionId.isEmpty) {
            _toast('当前会话还没有内容');
            return;
          }
          final path = await _sess.exportHtml(_sessionId);
          final saved = await WorkspaceManager.instance.saveFileViaSaf(
            sourcePath: path,
            suggestedName: path.split('/').last,
            mime: 'text/html',
          );
          _toast(saved ? '已保存到你选择的位置' : '已取消保存；文件仍在：$path');
        } catch (e) {
          _toast('失败: ${redactForUi(e)}');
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
        _toast('压缩中…（会消耗一次模型调用；可点右下角停止取消）');
        setState(() => _compacting = true);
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
          final r = await _sess.compact(command: cmd);
          // ISSUE-061：compact 失败时 pi 也回一个 response（success=false）——
          // 此前只看 r.data，会把 "Nothing to compact" / provider 报错一律显示成
          // "压缩完成：~X → ~X"（真机小会话实测就是假成功）。先判 success。
          if (r['success'] == false) {
            final err = '${r['error'] ?? '未知错误'}';
            _toast(compactFailureText(err));
            return;
          }
          final afterTokens = await _refreshStats();
          _toast(compactReceipt(before: beforeTokens, after: afterTokens));
        } catch (e) {
          _toast(compactFailureText(redactForUi(e)));
        } finally {
          // 无论成功/失败/中止，都释放「压缩中」态（停止键随之回屏为发送键）。
          if (mounted) setState(() => _compacting = false);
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
      _toast('读取分叉点失败: ${redactForUi(e)}');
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
      _toast('分叉失败: ${redactForUi(e)}');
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
    final t = PiTokens.of(context);
    final metrics = PiMetrics.of(context);
    // 手机竖屏（设计 §3.5/§3.9）：cwd 与底部提示行隐藏，给内容让位。
    final size = MediaQuery.sizeOf(context);
    final density = resolveDensity(size.width, size.height);
    final isPhone = density == PiDensity.phone;
    // 键盘弹起：竖屏空间够，保留统计条；横屏只有 360dp 高，
    // 隐藏统计条与横幅并收紧输入区，保证输入区完整可见（真机实测）。
    final ime = MediaQuery.viewInsetsOf(context).bottom;
    final kbdOpen = ime > 0;
    final kbdLandscape = kbdOpen && density == PiDensity.phoneLandscape;
    final commands = _cmdItems;
    return Column(children: [
      // 横屏 360dp + 键盘 + 命令条同时出现时顶栏没有容身之地：输入期间收起
      // （标题/chips 非输入必需），保证「命令条 + 输入区」完整可见。
      if (!kbdLandscape)
        PiChatTopBar(
          title: _sessionTitle,
          // 设计稿 §2.1 第 1 行：工作区路径在手机窄屏同样保留（仅缩字号/限宽）。
          cwd: _cwdLabel,
          modelLabel: isPhone ? _modelChipLabelProvider : _modelChipLabel,
          modelOnline: !_modelUnknown && _svc.isRunning,
          thinkingLabel: '思考 $_thinkingLabel',
          busy: _streaming,
          countText: isPhone ? _countText.replaceAll(' ', '') : _countText,
          costText: _costText,
          contextText: _ctxPercent == null ? '—' : '${(_ctxPercent! * 100).round()}%',
          teamCount: _teamRoleCount,
          onTeam: _showTeamSheet,
          // 用户要求（2026-10-08）：模型键 / 思考档位 / 上下文 / 金额 / 条数**同一行**；
          // 模型键限宽（手机 104 / 平板 150），三个指标一律紧凑胶囊。
          // 逐套比对（2026-10-08 第三轮）：稿 `*_tablet_wide_4pane.png` 第 2 行是**完整**
          // `● deepseek · deepseek-v4-pro ▾`（实测稿内该键 ≈200dp、键高 21dp）⇒ 平板键宽放到 220、
          // 键内字号随 `PiMetrics` 降到 10.5（手机仍 128，保五项同行）。
          chipsMetrics: true,
          metricsOneLine: true,
          // 手机窄屏：模型键短名 + 指标键短标签（`0%` / `$0.00` / `0 条`），保证五项同行且都看得见。
          shortMetricLabels: isPhone,
          modelMaxWidth: isPhone ? 128 : 220,
          contextChipKey: _ctxChipKey,
          costChipKey: _costChipKey,
          onContextTap: () => _showStatsBubble('上下文统计', _ctxChipKey),
          onCostTap: () => _showStatsBubble('金额统计', _costChipKey),
          onModelTap: _pickModel,
          onThinkingTap: _pickThinking,
          onCopyLast: () => _onMenu('copyLast'),
          onMenu: _showSessionMenu,
          menuAnchorKey: _moreBtnKey,
        ),
      if (!_svc.isRunning && !kbdLandscape)
        InkWell(
          onTap: () => requestTab(tabEngine),
          child: Container(
            width: double.infinity,
            color: t.warnSoft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Text('引擎未运行 · 点击前往引擎页启动',
                style: piText(t, size: 11.5, color: t.warn)),
          ),
        ),
      Expanded(
        child: _items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '引擎已就绪：$_modelId · $_thinking\n输入问题开始对话。',
                    textAlign: TextAlign.center,
                    style: piText(t, size: 13, height: 1.8, color: t.text2),
                  ),
                ),
              )
            : NotificationListener<ScrollNotification>(
                // ISSUE-025：用户往上翻就停止自动跟随，别跟用户抢滚动条
                onNotification: _onScrollNotification,
                child: ListView.builder(
                  controller: _listCtrl,
                  padding: EdgeInsets.symmetric(
                      horizontal: metrics.msgPadH, vertical: metrics.msgPadV),
                  itemCount: _items.length,
                  // ISSUE-038：ObjectKey（消息对象身份稳定）让 ListView 复用时可对位，
                  // 避免"某条消息更新 → 整行重建"。
                  itemBuilder: (context, i) {
                    final m = _items[i];
                    return KeyedSubtree(
                      key: ObjectKey(m),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: metrics.msgMaxWidth),
                          child: _render(context, m),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
      // 手机横屏键盘不会自动顶起（Shell 已关闭全局 IME 缩放）：
      // 统计条 + 输入区整体上移 viewInsets，保证输入区始终可见。
      AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
      // 底部让位只做一次：`main.dart` 已按 `viewPadding.bottom` 给整个页面让出系统导航条，
      // 这里再套一层 `SafeArea` 会把导航条高度**算两遍**（用户实测：输入框下方多出一条空白，
      // 与设计稿「输入框贴底」不符）⇒ 明确关掉本层 bottom。
      SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: kbdLandscape
              ? EdgeInsets.fromLTRB(metrics.msgPadH, 4, metrics.msgPadH, 4)
              : EdgeInsets.fromLTRB(metrics.msgPadH, 8, metrics.msgPadH, 4),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // ISSUE-028：待发送附件 chip（名称 + 体积 + 可删除）
            if (_pending.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  height: 30,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final f in _pending)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _pendingChip(t, f),
                        ),
                    ],
                  ),
                ),
              ),
            // ISSUE-029 阶段 2：`/` 命令补全条（v2：键盘 ↑↓/Tab 导航）
            if (_cmdMode)
              PiCommandStrip(
                commands: commands,
                selectedIndex: _cmdIndex,
                onPick: _pickCommand,
                onHover: (i) => setState(() => _cmdIndex = i),
                dense: metrics.compact,
              ),
            // ISSUE-025：手动翻上去后给一个明确的一键回底入口。
            // 设计稿（`pipoc_tablet_wide_4pane.png`）：输入区必须**贴紧底部** ⇒ 该入口放在输入框**上方**。
            if (!_follow && _items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: PiTextAction(
                  label: '回到底部（恢复自动跟随）',
                  icon: Icons.arrow_downward,
                  color: t.accent,
                  fontSize: 11.5,
                  onTap: () {
                    setState(() => _follow = true);
                    _startTicker();
                  },
                ),
              ),
            RunRecoveryBanner(service: _svc),
            PiComposer(
              controller: _input,
              focusNode: _inputFocus,
              onSend: _send,
              onStop: _stop,
              // A3：压缩期间也算「运行中」——停止键可见且可取消（abort 会中止压缩）。
              streaming: !_sess.isBusy && (_streaming || _compacting || _svc.hasRunBarrier),
              enabled: !_sess.isBusy && !_svc.isDraining && !_svc.runUnknown,
              stopSemanticLabel: _compacting ? '停止压缩' : '停止生成',
              onAttach: _picking ? () {} : _pickAndAttach,
              dense: metrics.compact,
              canSend: _canSend,
              hint: _sess.isBusy ? '正在切换会话/请稍候' : _svc.abortUnconfirmed ? '未确认停止'
                  : _svc.isDraining ? '正在收尾/请稍候' : _stoppingRun ? '停止中/请稍候' : _compacting
                  ? '压缩中…可点右侧停止取消'
                  : (_streaming ? '引擎输出中…可直接再发（将询问介入/排队）' : _svc.hasRunBarrier
                      ? '运行状态待确认，请先停止生成或重启引擎'
                      : (isPhone ? '输入消息或 / 命令…' : '输入消息，或继续输入命令名…')),
              // 设计稿手机竖屏（`pipoc_phone_portrait_chat.png`）**保留**提示行；只有横屏 compact 才隐藏。
              hintLine: metrics.compact
                  ? null
                  : 'Enter 发送 · Shift+Enter 换行 · 「/」本地命令零费用，永不发送给模型',
              // ISSUE-090：底栏状态条（会话统计）——与上面那行提示**同一行**，点击开统计面板。
              statsBar: _statsBar(t, compact: metrics.compact),
            ),
          ]),
        ),
      ),
        ]),
      ),
    ]);
  }

  /// ISSUE-090：底栏状态条（会话统计）。
  ///
  /// 数据源 = [ChatReducer.liveStats]（**客户端现算**，零 token）：
  /// 轮/步/工具数从渲染消息数出；用量按 pi `usage` 累加；模型用时/TTFT/工具用时来自实时事件。
  /// 口径与 pi TUI 一致（见 lib/usage_metrics.dart 文件头）。
  Widget _statsBar(PiTokens t, {required bool compact}) {
    final s = _reducer.liveStats;
    return InkWell(
      onTap: _openStatsPanel,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.insights_outlined, size: 12, color: t.text3),
          const SizedBox(width: 4),
          Text(s.stripPrimary,
              style: piText(t, size: 10.5, mono: true, color: t.text2)),
          const SizedBox(width: 8),
          // ISSUE-090 收口：手机不隐藏副串，只省掉「缓存命中」标签（数值仍可见）。
          Text(compact ? s.stripSecondaryShort : s.stripSecondary,
              style: piText(t, size: 10.5, mono: true, color: t.text3)),
        ]),
      ),
    );
  }

  /// ISSUE-090：会话统计面板（点底栏状态条打开）。
  ///
  /// 版式对齐需求截图：上半「会话统计」（模型用时 / 工具调用用时 / TTFT / TPS），
  /// 下半「Token 用量」（总量 / 缓存命中 / 未缓存输入 / 缓存读取 / 输出）。
  /// **缺数据一律显示 `—`**（历史/导入会话没有时长样本 ⇒ 不猜、不编）。
  Future<void> _openStatsPanel() async {
    final s = _reducer.liveStats;
    final totals = s.totals;
    final rate = totals.cacheHitRate;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = PiTokens.of(ctx);
        Widget kv(String k, String v) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(
                    child: Text(k,
                        style: piText(t, size: 12.5, color: t.text2))),
                Text(v,
                    style: piText(t, size: 12.5, mono: true, color: t.text)),
              ]),
            );
        Widget section(String title) => Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 2),
              child: Text(title,
                  style: piText(t, size: 12,
                      weight: FontWeight.w700, color: t.text3)),
            );
        final noTiming = s.modelSeconds == null;
        return AlertDialog(
          title: Row(children: [
            Icon(Icons.insights_outlined, size: 18, color: t.text2),
            const SizedBox(width: 6),
            Text('会话统计', style: piText(t, size: 16, color: t.text)),
          ]),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                section('会话统计'),
                kv('轮次 · 步数（模型推进）', '${s.rounds} 轮 · ${s.steps} 步'),
                kv('工具调用', '${s.toolCalls} 次'),
                kv('模型用时', fmtDuration(s.modelSeconds)),
                kv('工具调用用时', fmtDuration(s.toolSeconds)),
                kv('首 token 平均（TTFT）', fmtTtft(s.ttftMs)),
                kv('输出速度（TPS）', fmtTps(s.tps)),
                section('Token 用量'),
                kv('总量', '${fmtTokensFull(totals.total)} tok'),
                kv('缓存命中',
                    rate == null ? '—' : '${rate.toStringAsFixed(1)}%'),
                kv('未缓存输入', '${fmtTokensFull(totals.input)} tok'),
                kv('缓存读取', '${fmtTokensFull(totals.cacheRead)} tok'),
                if (totals.cacheWrite > 0)
                  kv('缓存写入', '${fmtTokensFull(totals.cacheWrite)} tok'),
                kv('输出', '${fmtTokensFull(totals.output)} tok'),
                if (totals.cost > 0)
                  kv('费用', '\$${totals.cost.toStringAsFixed(4)}'),
                if (noTiming)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      '时长类指标（模型用时 / TTFT / TPS）只统计本 App 实时观测到的消息；'
                      '历史或导入的会话没有时长样本，故显示 —。',
                      style: piText(t, size: 11, color: t.text3),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
          ],
        );
      },
    );
  }

  Widget _pendingChip(PiTokens t, PendingAttachment f) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: t.bgRaised,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.borderStrong),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(f.isImage ? Icons.image_outlined : Icons.description_outlined,
            size: 13, color: t.accent),
        const SizedBox(width: 6),
        Text('${f.name} · ${f.sizeLabel}', style: piText(t, size: 11.5, color: t.text)),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => setState(() => _pending.remove(f)),
          child: Icon(Icons.close, size: 13, color: t.text3),
        ),
      ]),
    );
  }

  /// 会话 ⋮ 菜单（保持与旧版同样的动作集合）。
  ///
  /// ISSUE-064（平板四栏）：菜单必须锚定在「更多」按钮上。旧实现按 **overlay
  /// （整窗）** 宽 - 8 + 硬编码 y=56 定位——四栏宽屏下聊天列右缘在 984dp，
  /// 菜单却弹到窗口最右（x≈1272dp），压在 296dp 的引擎面板上，看起来与按钮脱节。
  /// 设计稿（`00-MASTER-INDEX` §2.1 第 1 行）：`👥 智能体团队 (N)` 交互按键。
  ///
  /// N = 协作角色数。角色固定为 PiPocket 的三条真实通路（主调度 / 工具执行 / 自检探针），
  /// 每个角色的状态都取自**真实运行态**（引擎开关、内置工具数、上次自检回执）——不伪造演示数据。
  static const int _teamRoleCount = 3;

  /// 后台运行完成通知（D26 后续）：定时扫 run 目录，发现「上次还活着、这次已终态」就提示。
  ///
  /// 为什么用轮询而不是扩展回调：pi 1.0.4 的 RPC 不回吐扩展的主动消息（阶段 1/2 实测），
  /// 而 run 目录就在 App 私有 cache 里 ⇒ 读文件是最稳的观测面。零 token。
  Timer? _asyncWatch;
  Set<String> _lastLiveAsyncIds = <String>{};

  Future<void> _watchAsyncRuns() async {
    if (!mounted || !_svc.isRunning) return;
    final runs = await _loadAsyncRuns(limit: 40);
    if (!mounted || runs.isEmpty) return;
    final liveIds = <String>{for (final r in runs) if (r.live) r.runId};
    if (_lastLiveAsyncIds.isEmpty) {
      _lastLiveAsyncIds = liveIds; // 首次只建立基线，不补报历史
      return;
    }
    final finished = <AsyncRun>[];
    for (final r in runs) {
      if (_lastLiveAsyncIds.contains(r.runId) && !r.live && r.state != '已完成') {
        finished.add(r);
      } else if (_lastLiveAsyncIds.contains(r.runId) && r.state == '已完成') {
        finished.add(r);
      }
    }
    _lastLiveAsyncIds = liveIds;
    if (finished.isEmpty) return;
    final r = finished.first;
    _toast('后台运行 ${shortId(r.runId)} ${r.state}'
        '${r.costText.isEmpty ? '' : ' · ${r.costText}'} · 详情见「智能体团队」面板');
  }

  /// 后台（异步）子代理运行：读 App 私有 cache 里的 pi-subagents run 目录。
  ///
  /// 为什么不从工具卡取：异步 run **不会**在聊天里留下持续可见的卡片（父会话只拿到
  /// 「已派发」回执），而 run 目录与 App 同 uid ⇒ 可直接读（`async_runs.dart` 的注释有实测依据）。
  Future<List<AsyncRun>> _loadAsyncRuns({int limit = 20}) async {
    try {
      final support = await EngineSetup.supportDir();
      final cache = Directory('${support.path}/../cache');
      if (!cache.existsSync()) return const [];
      final runs = <AsyncRun>[];
      String? read(String p) {
        try {
          final f = File(p);
          return f.existsSync() ? f.readAsStringSync() : null;
        } catch (_) {
          return null;
        }
      }

      for (final e in cache.listSync()) {
        if (e is! Directory) continue;
        if (!e.path.split('/').last.startsWith('pi-subagents-')) continue;
        final runsDir = Directory('${e.path}/async-subagent-runs');
        if (!runsDir.existsSync()) continue;
        for (final r in runsDir.listSync()) {
          if (r is! Directory) continue;
          final id = r.path.split('/').last;
          if (id.startsWith('.')) continue; // .active-runs / .terminal-runs 是标记目录
          final run = parseAsyncRun(
            runId: id,
            ageSeconds: _dirAgeSeconds(r),
            dirPath: r.path,
            logText: read('${r.path}/subagent-log-$id.md'),
            terminalText: read('${r.path}/process-terminal.json'),
            outputText: read('${r.path}/output-0.log'),
          );
          if (run != null) runs.add(await _withRunCost(run));
        }
      }
      final sorted = sortAsyncRuns(runs);
      return sorted.length > limit ? sorted.sublist(0, limit) : sorted;
    } catch (_) {
      return const [];
    }
  }

  /// 给一次后台运行补上**子会话费用**（读子会话 JSONL 的 usage.cost.total，口径同会话统计）。
  Future<AsyncRun> _withRunCost(AsyncRun run) async {
    final path = run.sessionPath;
    if (path.isEmpty) return run;
    try {
      final f = File(path);
      if (!f.existsSync()) return run;
      final stats = await scanSessionStream(
          f.openRead().transform(utf8.decoder).transform(const LineSplitter()));
      if (!stats.hasCost) return run;
      return AsyncRun(
        runId: run.runId,
        mode: run.mode,
        started: run.started,
        ended: run.ended,
        duration: run.duration,
        state: run.state,
        task: run.task,
        output: run.output,
        cost: stats.cost,
        hasCost: true,
        dirPath: run.dirPath,
        sessionPath: run.sessionPath,
      );
    } catch (_) {
      return run;
    }
  }

  /// 子代理扩展配置路径（App 私有目录，App 自己可写；见 D27）。
  Future<File> _subagentConfigFile() async {
    final support = await EngineSetup.supportDir();
    return File('${support.path}/pihome/extensions/subagent/config.json');
  }

  /// 读子代理配置（不存在/坏 JSON ⇒ 空表；**不抛异常**）。
  Future<Map<String, dynamic>> _readSubagentConfig() async {
    try {
      final f = await _subagentConfigFile();
      if (!f.existsSync()) return <String, dynamic>{};
      final v = jsonDecode(f.readAsStringSync());
      return v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// 写子代理配置（合并写回，保留其它键）——只允许白名单键，避免把扩展的 config 写坏。
  Future<bool> _writeSubagentConfig(String key, Object? value) async {
    const allowed = {'toolActivation', 'maxActiveAsyncRunsPerSession'};
    if (!allowed.contains(key)) return false;
    try {
      final f = await _subagentConfigFile();
      final cfg = await _readSubagentConfig();
      if (value == null) {
        cfg.remove(key);
      } else {
        cfg[key] = value;
      }
      f.parent.createSync(recursive: true);
      f.writeAsStringSync('${const JsonEncoder.withIndent('\t').convert(cfg)}\n');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 跨会话历史委派（`async-subagent-results/foreground-history.json`）。
  Future<List<HistoryRun>> _loadHistoryRuns({int limit = 12}) async {
    try {
      final support = await EngineSetup.supportDir();
      final cache = Directory('${support.path}/../cache');
      if (!cache.existsSync()) return const [];
      for (final e in cache.listSync()) {
        if (e is! Directory) continue;
        if (!e.path.split('/').last.startsWith('pi-subagents-')) continue;
        final f = File('${e.path}/async-subagent-results/foreground-history.json');
        if (!f.existsSync()) continue;
        final runs = parseForegroundHistory(f.readAsStringSync(), limit: limit);
        if (runs.isNotEmpty) return runs;
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 清理僵尸 run（已失效/状态未知）：删除该 run 目录（只动 App 私有 cache 里的 pi-subagents 目录）。
  Future<bool> _cleanupAsyncRun(AsyncRun run) async {
    final path = run.dirPath;
    if (path.isEmpty || !path.contains('/pi-subagents-')) return false;
    try {
      final d = Directory(path);
      if (d.existsSync()) d.deleteSync(recursive: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// run 目录年龄（秒）——用于把长期停在「启动中」的僵尸 run 判为「已失效」。
  int? _dirAgeSeconds(Directory dir) {
    try {
      final age = DateTime.now().difference(dir.statSync().modified).inSeconds;
      return age < 0 ? 0 : age;
    } catch (_) {
      return null;
    }
  }

  /// 通过**与用户输入同一条路径**发送斜杠命令（`/` 开头 ⇒ 本地命令/扩展命令，零模型调用）。
  Future<void> _sendSlash(String text) async {
    if (!mounted) return;
    _input.text = text;
    await _send();
  }

  /// steer：给后台运行发一条中途消息（`/subagents-steer <run-id> <message>`）。
  Future<void> _steerAsyncRun(AsyncRun r) async {
    final t = PiTokens.of(context);
    final ctrl = TextEditingController();
    final msg = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('steer ${shortId(r.runId)}', style: piText(t, size: 15, weight: FontWeight.w700)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(hintText: '给这个后台运行的中途指令…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('发送'),
          ),
        ],
      ),
    );
    if (msg == null || msg.isEmpty) return;
    await _sendSlash('/subagents-steer ${r.runId} $msg');
    if (mounted) _toast('已发送 steer 指令（零模型调用）');
  }

  Future<void> _showTeamSheet() async {
    final t = PiTokens.of(context);
    var tools = 0;
    try {
      tools = (await SettingsManager.instance.toolStates()).length;
    } catch (_) {}
    if (!mounted) return;
    final roles = <({String role, String who, String state})>[
      (
        role: '主调度架构师',
        who: _modelChipLabel,
        state: _svc.isRunning ? '活跃' : '引擎未运行',
      ),
      (
        role: '工具执行器',
        who: '内置工具 ×$tools',
        state: _svc.isRunning ? '就绪' : '—',
      ),
      (
        role: '自检与安全探针',
        who: _selfTestBarText ?? '未自检',
        state: _svc.isRunning ? '就绪' : '—',
      ),
    ];
    // D26 阶段 3：委派运行视图——数据取「本会话里的 subagent 工具卡」（App 侧唯一稳定帧源；
    // pi 1.0.4 的 RPC 不回吐扩展命令文本、run 目录在私有路径，见 RESEARCH R18）。
    final runs = teamRuns(_reducer.msgs);
    final summary = teamRunSummary(runs);
    final asyncRuns = await _loadAsyncRuns();
    final asyncSummary = asyncRunSummary(asyncRuns);
    final subCfg = await _readSubagentConfig();
    final history = await _loadHistoryRuns();
    if (!mounted) return;
    final ctx = _ctxPercent == null ? '—' : '${(_ctxPercent! * 100).round()}%';
    IconData runIcon(TeamRun r) => r.running
        ? Icons.play_circle_outline
        : r.failed
            ? Icons.error_outline
            : r.aborted
                ? Icons.cancel_outlined
                : Icons.check_circle_outline;
    Color runColor(TeamRun r) => r.running
        ? t.accent
        : r.failed
            ? t.errText
            : r.aborted
                ? t.text3
                : t.ok;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx2) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx2).size.height * 0.78),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 2),
                child: Text('智能体团队（$_teamRoleCount 角色）',
                    style: piTitle(t, size: 16, weight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: Text('委派运行 · $summary',
                    style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text2)),
              ),
              if (runs.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
                  child: Text(
                    '本轮还没有委派。在输入框里说「用 scout 看看 …」即可派一个只读子代理；'
                    '移动端只支持前台委派（Android 无后台 runner）。',
                    style: piText(t, size: 11.5, height: 1.5, color: t.text3),
                  ),
                )
              else
                ...runs.reversed.map((r) => ListTile(
                      dense: true,
                      leading: Icon(runIcon(r), color: runColor(r)),
                      title: Text(teamRunTitle(r),
                          style: piText(t, size: 14, weight: FontWeight.w600)),
                      subtitle: Text(r.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: piText(t, size: 11.5, height: 1.35, color: t.text2)),
                      trailing: Text(r.status,
                          style: piText(t, size: 11.5,
                              weight: FontWeight.w600, color: runColor(r))),
                      onTap: r.hasOutput ? () => _showRunOutput(r) : null,
                    )),
              if (runs.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: Text('点一行查看该次委派的结果；结果原文也在聊天页的工具卡里。',
                      style: piText(t, size: 11.5, color: t.text3)),
                ),
              // 停止 = 复用既有 abort 链路。判据用页面 `_streaming`（本轮是否在跑），
              // **不能**用工具卡的 `runningTool`：pi 的事件顺序是先 `message_end`（块重建、
              // runningTool 归 false）再 `tool_execution_end` ⇒ 子代理执行期间卡片已非「运行中」
              // （chat_reducer.dart:347-349 的既有结论）。用 runningTool 会让按钮不可达（本轮实测）。
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                child: Row(children: [
                  Expanded(
                    child: Text(_streaming ? '本轮进行中（可停止）' : '本轮已结束',
                        style: piText(t, size: 12,
                            weight: FontWeight.w600,
                            color: _streaming ? t.accent : t.text3)),
                  ),
                  FilledButton.tonal(
                    onPressed: _streaming
                        ? () async {
                            Navigator.pop(ctx2);
                            await _stop();
                          }
                        : null,
                    child: const Text('停止本轮生成'),
                  ),
                ]),
              ),
              const Divider(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                child: Text('后台运行 · $asyncSummary',
                    style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text2)),
              ),
              if (asyncRuns.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                  child: Text(
                    '后台运行 = 不占用本轮、可中途 steer 的子代理。说「用 scout 在后台看看 …」即可派发；'
                    '运行产物由 App 直接读（无需联网、不额外计费）。',
                    style: piText(t, size: 11.5, height: 1.5, color: t.text3),
                  ),
                )
              else
                ...asyncRuns.map((r) => ListTile(
                      dense: true,
                      leading: Icon(
                        r.live ? Icons.autorenew : Icons.task_alt,
                        color: r.live ? t.accent : (r.state == '已完成' ? t.ok : t.errText),
                      ),
                      title: Text(r.title,
                          style: piText(t, size: 13.5, weight: FontWeight.w600, mono: true)),
                      subtitle: Text(r.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: piText(t, size: 11.5, height: 1.35, color: t.text2)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (r.live) ...[
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(ctx2);
                              await _sendSlash('/subagents-stop ${r.runId}');
                            },
                            child: const Text('停止'),
                          ),
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(ctx2);
                              await _steerAsyncRun(r);
                            },
                            child: const Text('steer'),
                          ),
                        ] else if (r.cleanable) ...[
                          // 僵尸 run 清理入口：从未启动/状态不可判的 run 目录，删掉即可（只动 App 私有 cache）。
                          TextButton(
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: ctx2,
                                builder: (dctx) => AlertDialog(
                                  title: const Text('清理这次运行？'),
                                  content: Text('${shortId(r.runId)} · ${r.state}\n'
                                      '将删除该 run 的本地产物目录（不影响会话与其它运行）。'),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(dctx, false),
                                        child: const Text('取消')),
                                    TextButton(
                                        onPressed: () => Navigator.pop(dctx, true),
                                        child: const Text('清理')),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                final done = await _cleanupAsyncRun(r);
                                if (ctx2.mounted) Navigator.pop(ctx2);
                                _toast(done
                                    ? '已清理 ${shortId(r.runId)}'
                                    : '清理失败（目录可能已被移除）');
                              }
                            },
                            child: const Text('清理'),
                          ),
                        ],
                      ]),
                      onTap: () => _showAsyncOutput(r),
                    )),
              if (asyncRuns.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: Text(
                      '点一行看该次后台运行的输出；运行中的行可「停止 / steer」；已失效/状态未知的行可「清理」（都是本地操作，零模型调用）。',
                      style: piText(t, size: 11.5, color: t.text3)),
                ),
              const Divider(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                child: Text('历史委派 · 跨会话（最近 ${history.length} 次）',
                    style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text2)),
              ),
              if (history.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                  child: Text('暂无历史（来自 pi-subagents 的 foreground-history.json）',
                      style: piText(t, size: 11.5, color: t.text3)),
                )
              else
                ...history.map((h) => ListTile(
                      dense: true,
                      leading: Icon(
                          h.status == '成功' ? Icons.history : Icons.error_outline,
                          color: h.status == '成功' ? t.ok : t.errText),
                      title: Text(h.title,
                          style: piText(t, size: 13, weight: FontWeight.w600, mono: true)),
                      subtitle: Text(
                          [if (h.whenText.isNotEmpty) h.whenText, if (h.task.isNotEmpty) h.task]
                              .join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: piText(t, size: 11.5, height: 1.35, color: t.text2)),
                      trailing: Text(
                          [h.status, if (h.durationText.isNotEmpty) h.durationText].join(' · '),
                          style: piText(t, size: 11.5,
                              color: h.status == '成功' ? t.ok : t.errText)),
                    )),
              const Divider(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                child: Text('子代理设置（写入扩展 config，重启引擎生效）',
                    style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text2)),
              ),
              ListTile(
                dense: true,
                leading: Icon(Icons.bolt_outlined, color: t.accent),
                title: Text('子代理工具常驻',
                    style: piText(t, size: 13.5, weight: FontWeight.w600)),
                subtitle: Text('开 = toolActivation「eager」：新会话直接有 subagent 工具，不用先激活装载器',
                    style: piText(t, size: 11, height: 1.35, color: t.text3)),
                trailing: Switch(
                  value: subCfg['toolActivation'] == 'eager',
                  onChanged: (v) async {
                    final ok = await _writeSubagentConfig('toolActivation', v ? 'eager' : null);
                    if (ctx2.mounted) Navigator.pop(ctx2);
                    _toast(ok ? '已写入子代理配置（重启引擎生效）' : '写入失败（配置目录不可写？）');
                  },
                ),
              ),
              ListTile(
                dense: true,
                leading: Icon(Icons.speed_outlined, color: t.accent),
                title: Text('每会话后台运行上限',
                    style: piText(t, size: 13.5, weight: FontWeight.w600)),
                subtitle: Text('maxActiveAsyncRunsPerSession；当前 = ${subCfg['maxActiveAsyncRunsPerSession'] ?? '不限'}',
                    style: piText(t, size: 11, height: 1.35, color: t.text3)),
                trailing: DropdownButton<int>(
                  value: (subCfg['maxActiveAsyncRunsPerSession'] is int)
                      ? subCfg['maxActiveAsyncRunsPerSession'] as int
                      : 0,
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('不限')),
                    DropdownMenuItem(value: 1, child: Text('1')),
                    DropdownMenuItem(value: 2, child: Text('2')),
                    DropdownMenuItem(value: 4, child: Text('4')),
                  ],
                  onChanged: (v) async {
                    final ok = await _writeSubagentConfig(
                        'maxActiveAsyncRunsPerSession', (v == null || v == 0) ? null : v);
                    if (ctx2.mounted) Navigator.pop(ctx2);
                    _toast(ok ? '已写入子代理配置（重启引擎生效）' : '写入失败（配置目录不可写？）');
                  },
                ),
              ),
              const Divider(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                child: Text('角色视图',
                    style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text2)),
              ),
              ...roles.map((r) => ListTile(
                    dense: true,
                    leading: Icon(Icons.smart_toy_outlined, color: t.accent),
                    title: Text(r.role, style: piText(t, size: 14, weight: FontWeight.w600)),
                    subtitle: Text(r.who,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: piText(t, size: 12, mono: true, color: t.text2)),
                    trailing: Text(r.state,
                        style: piText(t, size: 11.5, color: _svc.isRunning ? t.ok : t.text3)),
                  )),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                child: Text(
                  '本会话花费 $_costText · 上下文 $ctx。'
                  '角色视图数据来自本机真实状态（模型 / 内置工具 / 上次自检）；'
                  '委派运行数据来自本会话的 subagent 工具卡。'
                  '停止：面板里的「停止本轮生成」= 停止当前这轮；后台运行的行可用「停止 / steer」直接干预（扩展命令，零模型调用）。'
                  '前台与后台（异步）委派都可用；steer 只对后台运行有意义。',
                  style: piText(t, size: 11.5, height: 1.5, color: t.text3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 单次后台运行的输出（`output-0.log` 正文）。
  Future<void> _showAsyncOutput(AsyncRun r) async {
    final t = PiTokens.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('后台运行 ${shortId(r.runId)}（${r.state}）',
            style: piText(t, size: 15, weight: FontWeight.w700)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              r.output.isEmpty ? '（暂无输出；运行中可稍后刷新）' : r.output,
              style: piText(t, size: 12, height: 1.45, mono: true, color: t.text),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
        ],
      ),
    );
  }

  /// 单次委派的结果原文（工具卡的 `output`）。
  Future<void> _showRunOutput(TeamRun r) async {
    final t = PiTokens.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${teamRunTitle(r)} 的结果',
            style: piText(t, size: 15, weight: FontWeight.w700)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(r.output,
                style: piText(t, size: 12, height: 1.45, mono: true, color: t.text)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSessionMenu() async {
    final overlayBox = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final btn = _moreBtnKey.currentContext?.findRenderObject() as RenderBox?;
    if (overlayBox == null || btn == null) return;
    final topLeft = btn.localToGlobal(Offset.zero, ancestor: overlayBox);
    final bottomRight =
        btn.localToGlobal(btn.size.bottomRight(Offset.zero), ancestor: overlayBox);
    final action = await showMenu<String>(
      context: context,
      // 锚点矩形右缘 = 按钮右缘（菜单宽约 180dp，向左展开对齐）。
      position: RelativeRect.fromLTRB(
        topLeft.dx - 180,
        bottomRight.dy + 4,
        overlayBox.size.width - bottomRight.dx,
        0,
      ),
      items: [
        const PopupMenuItem(value: 'copyLast', height: 42, child: Text('复制最后回复')),
        const PopupMenuItem(value: 'rename', height: 42, child: Text('重命名会话')),
        const PopupMenuItem(value: 'clone', height: 42, child: Text('克隆会话')),
        const PopupMenuItem(value: 'export', height: 42, child: Text('导出 HTML')),
        const PopupMenuItem(value: 'compact', height: 42, child: Text('立即压缩上下文')),
        if (kDebugMode)
          const PopupMenuItem(value: 'selfTest', height: 42, child: Text('连通性自检（debug）')),
      ],
    );
    if (action != null) {
      if (action == 'selfTest') {
        if (!_streaming && _svc.isRunning) _selfTest();
      } else {
        _onMenu(action);
      }
    }
  }

  void _moveCmd(int delta) {
    if (!_cmdMode) return;
    final items = _cmdItems;
    if (items.isEmpty) return;
    setState(() {
      _cmdIndex = (_cmdIndex + delta).clamp(0, items.length - 1);
    });
  }

  void _completeCmd() {
    if (!_cmdMode || _cmdIndex < 0) return;
    _pickCommand(_cmdIndex);
  }

  void _pickCommand(int index) {
    final items = _cmdItems;
    if (index < 0 || index >= items.length) return;
    final c = items[index];
    _input.text = c.insert ?? '${c.name} ';
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
    setState(() => _cmdIndex = -1);
  }

  /// `/` 命令补全条数据：本地命令（零费用）+ pi 侧命令（转发执行，ISSUE-056 E 段）。
  List<PiCommandItem> get _cmdItems {
    final local = commandsMatching(_cmdQuery);
    final pi = _svc.piCommands
        .where((c) => (c['name'] as String? ?? '').toLowerCase().startsWith(_cmdQuery))
        .toList();
    return [
      for (final c in local)
        PiCommandItem(
          name: '/${c.name}${c.args.isEmpty ? '' : ' ${c.args}'}',
          desc: _localCmdDesc(c.name),
          local: true,
          insert: '/${c.name}${c.args.isEmpty ? '' : ' '}',
        ),
      for (final c in pi)
        PiCommandItem(
          name: '/${c['name']}',
          desc: _piCmdDesc(c),
          insert: '/${c['name']} ',
        ),
    ];
  }

  String _localCmdDesc(String name) => switch (name) {
        'cd' => '切换工作区',
        'pwd' => '当前目录',
        'ws' => '工作区',
        'help' => '帮助',
        _ => '',
      };

  String _piCmdDesc(Map<String, dynamic> c) {
    final d = (c['description'] as String? ?? '').trim();
    if (d.isEmpty) return '';
    return d.length > 18 ? '${d.substring(0, 18)}…' : d;
  }

  String get _thinkingLabel => switch (_thinking) {
        'off' => '关',
        '' => '—',
        _ => _thinking,
      };

  String get _cwdLabel {
    final c = _svc.cwdOverride;
    if (c == null || c.isEmpty) return '';
    return SessionManager.shortCwd(c);
  }

  Widget _render(BuildContext context, ChatMessage m) {
    final t = PiTokens.of(context);
    final metrics = PiMetrics.of(context);
    // ISSUE-029：本地命令回显（App 自己的提示，不是对话内容）
    if (m.role == 'system') {
      return _SystemNote(text: m.blocks.first.text);
    }
    if (m.role == 'user') {
      // ISSUE-085（F5）：用户附图被 pi 规范化进 content（`core/agent-session.js:1499`）
      // ⇒ 图片块与文本块并存，气泡下方补渲染，否则附图在历史里不可见。
      final userImages = m.blocks.expand((b) => b.images).toList();
      return LayoutBuilder(builder: (ctx, c) {
        return Align(
          alignment: Alignment.centerRight,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Container(
              constraints: BoxConstraints(maxWidth: c.maxWidth * metrics.bubbleMax),
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: EdgeInsets.symmetric(
                  horizontal: metrics.compact ? 13 : 16, vertical: metrics.compact ? 9 : 10),
              decoration: BoxDecoration(
                color: t.userBubbleBg,
                borderRadius: BorderRadius.circular(t.radiusBubble),
                border: t.userBubbleBorder == null
                    ? null
                    : Border.fromBorderSide(t.userBubbleBorder!),
                boxShadow: t.userBubbleShadow.isEmpty ? null : t.userBubbleShadow,
              ),
              // ISSUE-057：用户消息保持 SelectableText 自由选取复制；
              // 长按分叉迁到气泡下方操作行（避免与选区长按手势互抢）。
              child: SelectableText(
                m.blocks.first.text,
                style: piText(t,
                    size: metrics.bodySize, color: t.userBubbleFg, height: 1.6),
              ),
            ),
            if (userImages.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * metrics.bubbleMax),
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: PiImageStrip(images: userImages, dense: metrics.compact),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                PiTextAction(
                  label: '复制',
                  icon: Icons.content_copy,
                  color: t.text3,
                  onTap: () => _copyMessage(m),
                ),
                const SizedBox(width: 10),
                PiTextAction(
                  label: '分叉',
                  icon: Icons.call_split,
                  color: t.text3,
                  onTap: () => _forkFromMessage(m),
                ),
              ]),
            ),
          ]),
        );
      });
    }
    // ISSUE-037：长按助手消息 → 复制全文（用户消息的复制/分叉见上，ISSUE-057）
    return GestureDetector(
      onLongPress: () => _copyMessage(m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final b in m.blocks)
            switch (b.kind) {
              'thinking' => PiThinkingTile(
                  text: b.text.trim(),
                  seconds: b.seconds,
                  dense: metrics.compact,
                ),
              'error' => PiErrorCard(
                  text: b.text,
                  onRoute: _onErrorRoute,
                  dense: metrics.compact,
                ),
              'tool' => PiToolCallCard(
                  toolName: b.toolName.isEmpty ? 'tool' : b.toolName,
                  args: b.args.isEmpty ? '…' : b.args.replaceAll('\n', ' '),
                  output: b.output,
                  // ISSUE-085（F5）：工具结果里的图片（此前被静默丢弃）
                  images: b.images,
                  seconds: b.seconds,
                  running: b.runningTool,
                  aborted: b.aborted,
                  // ISSUE-087：失败回执必须走「执行失败」徽标（此前 isError 从不被 UI 读取）
                  isError: b.isError,
                  // 设计稿两种视口写法不同：手机竖屏 `1.7s ✓`（窄）／平板四栏 `执行成功 · 1.7s ✓`。
                  // 手机判定同 layout_breakpoints：宽度 < 700 ⇒ PiDensity.phone。
                  dense: metrics.compact || MediaQuery.sizeOf(context).width < 700,
                  onStop: _stop,
                ),
              // ISSUE-085（F5）：独立图片块（消息内容里的 image 块，此前被静默丢弃）
              'image' => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: PiImageStrip(images: b.images, dense: metrics.compact),
                ),
              // ISSUE-025：正文用 visible —— 打字机揭示到哪就渲染到哪。
              // 渲染层：markdown 子集本地渲染（零 token，对齐桌面 TUI）。
              _ => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: MarkdownView(
                          source: b.visible,
                          base: piText(
                            t,
                            size: metrics.bodySize,
                            height: metrics.bodyHeight,
                            color: t.text,
                          ),
                        ),
                      ),
                      if (b.reveal >= 0 && _streaming && b.visible.length < b.text.length)
                        const PiTypingCursor(),
                    ],
                  ),
                ),
            },
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// 错误卡动作路由 → 设置页对应分组（供应商凭证 / 网络）。
  void _onErrorRoute(ErrorRoute route) {
    switch (route) {
      case ErrorRoute.provider:
        requestTab(tabSettings, settingsGroup: 'providers');
      case ErrorRoute.network:
        requestTab(tabSettings, settingsGroup: 'network');
      case ErrorRoute.none:
        break;
    }
  }
}
