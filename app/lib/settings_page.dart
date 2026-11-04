/// P4 设置页（ISSUE-013）：PRD §5 映射表 42 项逐项落地。
/// 机制：〔settings〕直写 settings.json（重启引擎生效）；
/// 〔RPC〕引擎运行时即时生效（steering/followUp/压缩/重试）；
/// 〔启动参数〕写 App 侧 engine_args.json（EngineService.start 注入）。
/// PRD §6 不可图形化项以灰字说明，不留空白。
library;

import 'dart:convert';
import 'dart:io' show ProcessInfo;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:shared_preferences/shared_preferences.dart';

import 'app_version.dart';
import 'engine_service.dart';
import 'mcp_manager.dart';
import 'providers.dart';
import 'session_manager.dart';
import 'settings_manager.dart';
import 'shell_state.dart';
import 'theme.dart';
import 'ui/engine_page.dart' show engineSelfTestReceipt;
import 'ui/mcp_page.dart';
import 'ui/primitives.dart';
import 'ui/providers_page.dart';
import 'ui/resources_page.dart';
import 'ui/theme_picker.dart';
import 'ui/theme_signature.dart';
import 'workspace_manager.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _settings = SettingsManager.instance;
  final _svc = EngineService.instance;

  Map<String, dynamic> _s = {}; // settings.json 全文
  Map<String, dynamic> _args = {}; // engine_args.json 全文
  Map<String, bool> _tools = {};
  List<Map<String, dynamic>> _models = [];
  bool _loading = true;
  String? _configError;

  /// ISSUE-023：CLI 操作的输出行（stdout+stderr 合并）。
  List<String> _cliLog = [];

  static const _thinkingLevels = [
    'off', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'
  ];

  // ── v2 二级导航（平板横屏三栏；手机整页滚动）───────────────────────
  final _scrollCtrl = ScrollController();
  final Map<String, GlobalKey> _groupKeys = {};
  String _activeGroup = 'model';

  /// 已配置供应商数（导航列显示）。
  int _configuredCount = 0;

  /// 流式中发送的记忆（null = 每次询问）。
  String? _streamBehavior;

  /// 二级导航条目（按设计 D.1 分组展示；cnt 为对应项数）。
  static const _navGroups = <({String id, String title, String section, String cnt})>[
    (id: 'model', title: '模型', section: '模型与推理', cnt: '4'),
    (id: 'tools', title: '内置工具', section: '', cnt: '10'), // = kAllToolNames.length（settings_merge.dart：8 原生 + 2 内置扩展）
    (id: 'shell', title: 'Shell', section: '', cnt: '2'),
    (id: 'sessions', title: '会话', section: '会话与上下文', cnt: '2'),
    (id: 'compaction', title: '压缩与重试', section: '', cnt: '5'),
    (id: 'queue', title: '消息队列', section: '', cnt: '2'),
    (id: 'context', title: '上下文与信任', section: '', cnt: '3'),
    (id: 'extensions', title: '扩展与技能', section: '扩展与生态', cnt: '5'),
    (id: 'mcp', title: 'MCP 协议生态', section: '', cnt: ''),
    (id: 'ext', title: '扩展（启动）', section: '', cnt: ''),
    (id: 'providers', title: '供应商凭证', section: '', cnt: ''),
    (id: 'network', title: '网络', section: '体验与系统', cnt: '6'),
    (id: 'image', title: '图片', section: '', cnt: '2'),
    (id: 'appearance', title: '外观', section: '', cnt: '2'),
    (id: 'about', title: '关于', section: '', cnt: '2'),
  ];

  static const _titleToId = <String, String>{
    '模型': 'model',
    '内置工具（重启引擎生效）': 'tools',
    'Shell': 'shell',
    '会话': 'sessions',
    '压缩与重试': 'compaction',
    '消息队列': 'queue',
    '上下文与信任': 'context',
    '扩展与技能': 'extensions',
    'MCP 协议生态': 'mcp',
    '扩展（重启引擎生效）': 'ext',
    '供应商凭证': 'providers',
    '网络': 'network',
    '图片': 'image',
    '外观': 'appearance',
  };

  @override
  void initState() {
    super.initState();
    _reload();
    _loadPiVersion(); // 「关于」里显示真实版本号（失败静默，不阻塞页面）
    _loadSignatureFacts(); // 手机/竖屏顶部的主题签名模块（真实数据）
    // 跨 Tab 动作路由（错误卡 → 供应商/网络设置）：跳到对应分组。
    shellRequest.addListener(_onShellRequest);
    _onShellRequest();
    // 常驻页（IndexedStack）切回设置页时重载：聊天页可能改过跨页偏好。
    activeTab.addListener(_onActiveTab);
  }

  @override
  void dispose() {
    shellRequest.removeListener(_onShellRequest);
    activeTab.removeListener(_onActiveTab);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onActiveTab() {
    if (activeTab.value == tabSettings) _reload();
  }

  void _onShellRequest() {
    final r = shellRequest.value;
    if (r?.settingsGroup == null) return;
    shellRequest.value = null;
    final id = r!.settingsGroup!;
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(id));
  }

  void _jumpTo(String id) {
    if (!mounted) return;
    setState(() => _activeGroup = id);
    final ctx = _groupKeys[id]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 250),
          curve: const Cubic(0.2, 0, 0, 1),
          alignment: 0.02);
    }
  }

  /// 手机/竖屏顶部的**主题签名模块**用到的真实事实（见 ui/theme_signature.dart）。
  PiFacts? _sigFacts;

  /// 采集签名模块数据（引擎状态 / 工具数 / MCP / 会话数 / 上次自检 / 资产版本）——全部真实值。
  Future<void> _loadSignatureFacts() async {
    try {
      final tools = (await _settings.toolStates()).length;
      final mcp = await McpManager.configuredCount();
      // 内嵌资产版本（签名模块副行 `assetVersion N`；读不到就 0，副行不显示误导值）。
      var assetVersion = 0;
      try {
        final raw = await rootBundle.loadString('assets/engine/engine_manifest.json');
        assetVersion =
            ((jsonDecode(raw) as Map<String, dynamic>)['assetVersion'] as num?)?.toInt() ?? 0;
      } catch (_) {}
      var sessions = 0;
      try {
        final all = await SessionManager.instance.listSessions();
        final cwd = await WorkspaceManager.instance.currentPath();
        sessions = cwd == null ? all.length : all.where((s) => s['cwd'] == cwd).length;
      } catch (_) {}
      // 官方方案遥测条：RPC 往返实测（引擎在线时）+ 进程 RSS（真实内存）。
      double? rpcMs;
      if (_svc.isRunning) {
        try {
          final sw = Stopwatch()..start();
          await _svc.rpc({'type': 'get_state'});
          rpcMs = sw.elapsedMicroseconds / 1000.0;
        } catch (_) {}
      }
      int? rssMb;
      try {
        rssMb = (ProcessInfo.currentRss / (1024 * 1024)).round();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _sigFacts = (
          piVersion: _piVersion ?? '—',
          assetVersion: assetVersion,
          node: '26.4.0',
          tools: tools,
          mcpConfigured: mcp,
          mcpActive: null,
          rpcMs: rpcMs,
          rssMb: rssMb,
          agents: 3,
          selfTest: engineSelfTestReceipt.value,
          running: _svc.isRunning,
          sessions: sessions,
          model: '',
        );
      });
    } catch (_) {}
  }

  Future<void> _reload() async {
    try {
    final s = await _settings.readSettings();
    final args = await _settings.engineArgs();
    final tools = await _settings.toolStates();
    List<Map<String, dynamic>> models = [];
    if (_svc.isRunning) {
      try {
        final r = await _svc.rpc({'type': 'get_available_models'});
        models = ((r['data']?['models'] as List?) ?? const [])
            .whereType<Map<dynamic, dynamic>>()
            .map((m) => m.cast<String, dynamic>())
            .toList();
      } catch (_) {}
    }
    var configured = 0;
    String? streamBehavior;
    try {
      configured = (await _settings.configuredProviders()).length;
      final sp = await SharedPreferences.getInstance();
      streamBehavior = sp.getString('streamingBehavior');
    } catch (_) {}
    if (mounted) {
      setState(() {
        _s = s;
        _args = args;
        _tools = tools;
        _models = models;
        _configuredCount = configured;
        _streamBehavior = streamBehavior;
        _loading = false;
        _configError = null;
      });
    }
    } on ConfigCorruptException catch (e) {
      if (mounted) setState(() { _configError = e.toString(); _loading = false; });
    }
  }

  String get _streamBehaviorLabel => switch (_streamBehavior) {
        'steer' => 'steer（同轮换口）',
        'followUp' => 'followUp（排队下一轮）',
        _ => '每次询问',
      };

  Future<void> _pickStreamBehavior() async {
    final t = PiTokens.of(context);
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: t.bgRaised,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('流式生成中再次发送'),
          ),
          for (final e in const [
            ('ask', '每次询问（弹出 steer / followUp 选择）'),
            ('steer', 'steer · 同轮换口（记住，不再询问）'),
            ('followUp', 'followUp · 排队下一轮（记住，不再询问）'),
          ])
            ListTile(
              dense: true,
              title: Text(e.$2),
              trailing: (_streamBehavior ?? 'ask') == e.$1
                  ? const Icon(Icons.check, size: 18)
                  : null,
              onTap: () => Navigator.pop(ctx, e.$1),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    final sp = await SharedPreferences.getInstance();
    if (picked == 'ask') {
      await sp.remove('streamingBehavior');
    } else {
      await sp.setString('streamingBehavior', picked);
    }
    await _reload();
  }

  // ---------- 读取辅助 ----------

  bool _b(String key, bool def) => _s[key] as bool? ?? def;
  bool _bn(String parent, String key, bool def) =>
      (_s[parent] as Map?)?[key] as bool? ?? def;
  int _n(String parent, String key, int def) =>
      ((_s[parent] as Map?)?[key] as num?)?.toInt() ?? def;
  String _t(String key, String def) => _s[key]?.toString() ?? def;
  bool _flag(String f) =>
      ((_args['args'] as List?) ?? const []).contains(f);
  String _env(String k) =>
      ((_args['env'] as Map?)?[k]?.toString()) ?? '';

  /// ISSUE-061：pi 的 HTTP 空闲超时（设置键 `httpIdleTimeoutMs`，毫秒；0=禁用）。
  /// 引擎启动时 `main.js` 会 `configureHttpDispatcher(getHttpIdleTimeoutMs())`，
  /// 所以改这项要重启引擎才生效。
  String _idleTimeoutLabel() {
    final n = int.tryParse('${_s['httpIdleTimeoutMs'] ?? ''}');
    return switch (n) {
      0 => '禁用（不限）',
      30000 => '30 秒',
      60000 => '1 分钟',
      120000 => '2 分钟',
      _ => '5 分钟（默认）',
    };
  }

  /// ISSUE-056（D12）：一行已登记的扩展文件路径 + 删除。
  Widget _extPathRow(String path) {
    final p = PaletteScope.of(context);
    final name = path.split('/').last;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Icon(Icons.extension, size: 16, color: p.onSurfaceDim),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: TextStyle(fontSize: 13.5, color: p.onSurface)),
            Text(path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: p.onSurfaceDim)),
          ]),
        ),
        IconButton(
          icon: Icon(Icons.delete_outline, size: 18, color: p.danger),
          onPressed: () async {
            final list = await _settings.engineExtensions();
            list.remove(path);
            await _settings.setEngineExtensions(list);
            await _reload();
          },
        ),
      ]),
    );
  }

  // ---------- 通用编辑控件 ----------

  Future<void> _setBool(String key, bool v) async {
    await _settings.setValue(key, v);
    setState(() => _s[key] = v);
  }

  Future<void> _setNestedBool(String parent, String key, bool v) async {
    await _settings.setNested(parent, key, v);
    await _reload();
  }

  Widget _switch(String title, bool value, void Function(bool) onSet,
      {String? sub}) {
    final p = PaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 14, color: p.onSurface)),
            if (sub != null)
              Text(sub,
                  style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
          ]),
        ),
        PiSwitch(value: value, onChanged: onSet, semanticLabel: title),
      ]),
    );
  }

  Widget _valueRow(String title, String value, Future<void> Function() onEdit,
      {String? sub}) {
    final p = PaletteScope.of(context);
    return InkWell(
      onTap: () async => onEdit(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        // 手机窄屏（ISSUE-063）：标题可换行，值列限宽 45% 且保证 10dp 间距——
        // 否则长标题（如「保留最近 tokens（keepRecentTokens）」）与值会挤在一起。
        child: LayoutBuilder(builder: (context, c) {
          return Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(fontSize: 14, color: p.onSurface)),
                    if (sub != null)
                      Text(sub,
                          style: TextStyle(
                              fontSize: 11.5, color: p.onSurfaceDim)),
                  ]),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: c.maxWidth * .45),
              child: Text(value.isEmpty ? '默认' : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(fontSize: 12.5, color: p.accent)),
            ),
            Icon(Icons.chevron_right, size: 18, color: p.onSurfaceDim),
          ]);
        }),
      ),
    );
  }

  Widget _note(String text) {
    final p = PaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(text,
          style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim, height: 1.5)),
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // ISSUE-023：内嵌 node 执行 pi CLI（扩展/技能在线管理与版本号）
  //
  // 与聊天/RPC 通道共用同一份沙盒环境（EngineService.runCli 内部复用），
  // 输出是纯文本，逐行流式回传。故意不做「成功/失败」的语义判断 ——
  // pi 的原始 stderr 本身就是诊断依据，原样给用户看。
  // ─────────────────────────────────────────────────────────────────────

  String? _piVersion; // 「关于」里的真实版本号；null = 未探测到
  String? _piVersionError; // 探测失败原因（ISSUE-023 真机踩坑后补：别再静默 null）

  Future<void> _loadPiVersion() async {
    final v = await _svc.piVersion();
    if (mounted) {
      setState(() {
        _piVersion = v['version'];
        _piVersionError = v['error'];
      });
      await _loadSignatureFacts(); // 版本到位后刷新签名模块
    }
  }

  /// 跑一条 pi CLI 命令，结果流式刷到 [_cliLog]，跑完刷新版本号。
  ///
  /// ISSUE-066（A4 根因，2026-09-28 平板实测坐实）：`pi install` 成功后
  /// `packages（npm/git 包）` 行仍显示「0 项」——**不是读错键，是 CLI 跑完不重读设置**：
  /// 切一次 Tab 触发 `_reload()` 后立刻变「1 项」，`pi list` 同步可见。
  /// pi 侧确实会 `settingsManager.setPackages(...)` 写 settings.json（package-manager.js:636），
  /// 所以只需在这里补一次 [_reload]。
  Future<void> _runCli(List<String> args) async {
    if (_svc.cliRunning.value) return;
    setState(() => _cliLog = []);
    try {
      await _svc.runCli(args, onLine: (line) {
        if (!mounted) return;
        setState(() => _cliLog = [..._svc.cliLog]);
      });
    } catch (e) {
      // 资产未装 / 已有任务在跑 —— 把原因显示在面板里，不弹窗打断
      if (mounted) setState(() => _cliLog = ['[失败] $e']);
    }
    if (mounted) {
      await _loadPiVersion();
      await _reload(); // ISSUE-066：install/remove 会改 settings，计数行要立刻跟上
    }
  }

  /// 弹输入框问安装目标（包名 / git URL / 本地路径都交给 pi 自己判断）。
  Future<void> _cliInstall() async {
    final ctrl = TextEditingController();
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('安装扩展 / 技能包', style: TextStyle(fontSize: 16)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            // 实测（pi 0.85.1 `install --help`）：来源**必须带前缀**，
            // 裸名字会被当成相对路径（但裸相对名恰好也能工作，见下）。
            // 2026-09-23 真机实测（acceptance §5）：`npm:` 当时已死——pi 的
            // getNpmCommand() 默认返回裸 `npm`，而 pi 资产不含 npm、引擎
            // PATH 里也没有任何 App 目录 → `spawn npm ENOENT`；`git:`/`https:`/
            // `ssh:` 同样全灭（ISSUE-047/048），当时唯一活着的是本地路径
            // （ISSUE-064 C1 文案如实化）。
            // O8（ISSUE-073 同批）：内置 npm 已随资产入库，引擎启动前由
            // EngineService._injectNpmCommand 把 npmCommand 写成
            // [libnode.so, <support>/npm/bin/npm-cli.js] → `npm:` 恢复可用。
            hintText: 'npm:包名 或 ./local/path',
            helperText: '可用写法：npm:<包名>（走 App 内置 npm，需先安装引擎资产）\n'
                './local/path（相对 cwd 的本地包目录）\n'
                'git:/https:/ssh: 仍不可用（引擎沙盒无 git，见 ISSUE-047）；裸名字会被当成相对路径。',
            helperMaxLines: 5,
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('安装')),
        ],
      ),
    );
    if (target == null || target.isEmpty) return;
    // ISSUE-066 / O10：输入框是单行、只显示尾部，粘贴或输入法联想灌进来的内容
    // 用户未必看得见（2026-09-23 真机被搜狗把剪贴板补进了行首）。执行前把
    // **最终 target 原样回显**再确认一次。
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认安装目标', style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('将对 pi 执行：\n\ninstall $target', style: const TextStyle(fontSize: 13.5)),
            const SizedBox(height: 12),
            // ISSUE-086（F6）安全提示：安装 = 引入可执行代码，且在 pi 进程内与引擎同权限。
            // 事实依据（回源 pi 1.0.4）：扩展在进程内加载（package-manager.js:1506-1509）；
            // npm 参数无 --ignore-scripts（:1525）⇒ 依赖包的安装脚本会被执行；
            // 落点 = <agentDir>/npm（:1730-1741）与凭证同处 App 私有目录。
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.errorContainer.withValues(alpha: .5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '⚠ 安全提示\n'
                '• 扩展包 = 可执行代码：它在 pi 进程内运行，可读写 App 私有目录（含 API 凭证）、联网、调用工具。\n'
                '• 安装过程本身就会执行依赖包的安装脚本（pi 未禁用 npm 脚本）。\n'
                '• 只装你信任的来源；技能 / 提示词类（数据包）没有执行风险，优先选它们。\n'
                '• 无签名与来源校验：包一旦装入，与引擎同权限。',
                style: TextStyle(fontSize: 11.5, height: 1.45),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: const Text('我已了解，安装')),
        ],
      ),
    );
    if (go != true) return;
    await _runCli(['install', target]);
  }

  Future<void> _cliRemove() async {
    final ctrl = TextEditingController();
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除扩展 / 技能包', style: TextStyle(fontSize: 16)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '完整标识（如 npm:is-number）',
            helperText: '照「列出已安装」输出里的原文填。'
                '只填裸包名（is-number）pi 会报 No matching package found',
            helperMaxLines: 3,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('移除')),
        ],
      ),
    );
    if (target == null || target.isEmpty) return;
    await _runCli(['remove', target]);
  }

  /// CLI 操作区：三个按钮 + 流式输出面板。
  Widget _cliPanel() {
    final p = PaletteScope.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: _svc.cliRunning,
      builder: (context, running, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 4, children: [
            FilledButton.tonal(
              onPressed: running ? null : _cliInstall,
              child: const Text('安装'),
            ),
            FilledButton.tonal(
              onPressed: running ? null : _cliRemove,
              child: const Text('移除'),
            ),
            FilledButton.tonal(
              onPressed: running ? null : () => _runCli(['list']),
              child: const Text('列出已安装'),
            ),
            if (running)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: p.accent)),
              ),
          ]),
          if (_cliLog.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 260),
              decoration: BoxDecoration(
                color: p.scaffold,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.onSurfaceDim.withValues(alpha: .25)),
              ),
              padding: const EdgeInsets.all(10),
              child: SingleChildScrollView(
                reverse: true, // 流式输出：始终看到最新一行
                // phase-62 修复：同引擎页自检面板——嵌套竖向滚动吞外层手势，禁掉。
                physics: const NeverScrollableScrollPhysics(),
                child: SelectableText(
                  _cliLog.join('\n'),
                  style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      height: 1.5,
                      color: p.onSurface),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 文本编辑对话框；保存空串 → 删除键（恢复默认）。
  Future<void> _editText(String title, String current,
      Future<void> Function(String) onSave,
      {String? hint, int maxLines = 1}) async {
    final ctrl = TextEditingController(text: current);
    final r = await showDialog<String>(
      context: context,
      // ISSUE-062：同 _editInt，禁止点空白静默丢弃。
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: maxLines,
            decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('保存')),
        ],
      ),
    );
    if (r == null) return;
    try {
      await onSave(r);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败: $e')));
      }
      return;
    }
    await _reload();
  }

  /// 数字编辑对话框；留空 → 删除键。
  Future<void> _editInt(String title, int current, int def,
      Future<void> Function(int?) onSave) async {
    final ctrl = TextEditingController(text: current.toString());
    final r = await showDialog<String>(
      context: context,
      // ISSUE-062：点空白即关会让"没点准保存"的编辑静默丢失，这里禁止。
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(hintText: '默认 $def；留空恢复默认')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('保存')),
        ],
      ),
    );
    if (r == null) return;
    final v = r.isEmpty ? null : int.tryParse(r);
    if (r.isNotEmpty && v == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('请输入整数，或留空恢复默认')));
      }
      return;
    }
    try {
      await onSave(v);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败: $e')));
      }
      return;
    }
    await _reload();
  }

  /// 单选（下拉）编辑。
  Widget _choice(String title, String current, List<String> options,
      Future<void> Function(String) onSet,
      {String? sub}) {
    final p = PaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 14, color: p.onSurface)),
            if (sub != null)
              Text(sub,
                  style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
          ]),
        ),
        DropdownButton<String>(
          value: options.contains(current) ? current : options.first,
          underline: const SizedBox.shrink(),
          style: TextStyle(fontSize: 13, color: p.accent),
          items: [
            for (final o in options)
              DropdownMenuItem(value: o, child: Text(o)),
          ],
          onChanged: (v) async {
            if (v != null) await onSet(v);
          },
        ),
      ]),
    );
  }

  // ---------- 模型 ----------

  Future<void> _pickDefaultModel() async {
    if (_models.isNotEmpty) {
      await showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            const Padding(
                padding: EdgeInsets.all(12), child: Text('选择默认模型（下次启动生效）')),
            for (final m in _models)
              ListTile(
                dense: true,
                title: Text('${m['provider']}/${m['id']}',
                    style: const TextStyle(fontSize: 13.5)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _settings.setValue('defaultProvider', m['provider']);
                  await _settings.setValue('defaultModel', m['id']);
                  await _reload();
                },
              ),
          ]),
        ),
      );
    } else {
      await _editText(
        '默认模型（provider/modelId）',
        '${_t('defaultProvider', '')}/${_t('defaultModel', '')}',
        (v) async {
          if (v.isEmpty || v == '/') {
            await _settings.setValue('defaultProvider', null);
            await _settings.setValue('defaultModel', null);
          } else {
            final i = v.indexOf('/');
            if (i > 0) {
              await _settings.setValue('defaultProvider', v.substring(0, i));
              await _settings.setValue('defaultModel', v.substring(i + 1));
            }
          }
        },
        hint: '如 deepseek/deepseek-v4-pro',
      );
    }
  }

  Future<void> _editThinkingBudgets() async {
    final cur = (_s['thinkingBudgets'] as Map?) ?? const {};
    final ctrls = {
      for (final lv in const ['minimal', 'low', 'medium', 'high'])
        lv: TextEditingController(text: '${cur[lv] ?? ''}'),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('思考预算（tokens）', style: TextStyle(fontSize: 16)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in ctrls.entries)
            TextField(
                controller: e.value,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: e.key, hintText: '留空用默认')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('保存')),
        ],
      ),
    );
    if (ok != true) return;
    final out = <String, dynamic>{};
    for (final e in ctrls.entries) {
      final v = int.tryParse(e.value.text.trim());
      if (v != null) out[e.key] = v;
    }
    await _settings.setValue('thinkingBudgets', out.isEmpty ? null : out);
    await _reload();
  }

  // ---------- 资源数组（扩展/技能/模板/主题/包） ----------

  Future<void> _editStringList(String key, String title) async {
    final cur = ((_s[key] as List?) ?? const [])
        .map((e) => e.toString())
        .join('\n');
    await _editText(title, cur, (v) async {
      final list = v
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      await _settings.setValue(key, list.isEmpty ? null : list);
    }, hint: '每行一条路径或包名，支持 glob 与 !排除', maxLines: 5);
  }

  // ---------- 构建 ----------

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_configError != null) return Center(child: Text(_configError!));
    final t = PiTokens.of(context);
    final size = MediaQuery.sizeOf(context);
    final children = <Widget>[
        // 设计稿（`*_phone_portrait_settings.png` / `*_tablet_portrait.png`）：设置页顶部是
        // **该主题的签名模块条**（Bento 非对称 KPI / Vaporwave 的 Win95 标题栏 / Skeuo 的 VU 表头…），
        // 数据全部真实；手机与平板都显示（组件内部按可用宽度自适应）。
        if (_sigFacts != null) ...[
          PiSignatureStrip(facts: _sigFacts!),
          const SizedBox(height: 16),
        ],
        _group('模型', [
          _valueRow(
            '默认供应商 / 模型',
            _t('defaultProvider', '').isEmpty
                ? '（未设置 · 由引擎按可用凭证自动选择）'
                : '${_t('defaultProvider', '')}/${_t('defaultModel', '')}',
            _pickDefaultModel,
            sub: _models.isNotEmpty ? '点选（引擎在线）· 下次启动生效' : '引擎未运行，手输 provider/modelId',
          ),
          _choice('默认思考档位', _t('defaultThinkingLevel', 'off'),
              _thinkingLevels, (v) async {
            await _settings.setValue(
                'defaultThinkingLevel', v == 'off' ? null : v);
            await _reload();
          }, sub: '聊天页 chips 即时切换当前会话'),
          _valueRow(
            '模型轮换范围（enabledModels）',
            ((_s['enabledModels'] as List?) ?? const []).join(', '),
            () => _editText(
              '模型轮换范围',
              ((_s['enabledModels'] ?? const <dynamic>[]) as List<dynamic>)
                  .map((e) => e.toString())
                  .join(', '),
              (v) async {
                final list = v
                    .split(RegExp(r'[,\s]+'))
                    .where((e) => e.isNotEmpty)
                    .toList();
                await _settings.setValue(
                    'enabledModels', list.isEmpty ? null : list);
              },
              hint: '如 claude-*, gpt-4o（逗号分隔，支持通配）',
            ),
          ),
          _switch('隐藏思考块（hideThinkingBlock）', _b('hideThinkingBlock', false),
              (v) => _setBool('hideThinkingBlock', v)),
          _valueRow(
            '思考预算（thinkingBudgets）',
            (_s['thinkingBudgets'] as Map?)?.entries
                    .map((e) => '${e.key}:${e.value}')
                    .join('  ') ??
                '',
            _editThinkingBudgets,
          ),
        ]),
        _group('内置工具（重启引擎生效）', [
          // 手机窄屏（卡内 <460dp）改单列：2 列时每格只剩 ~88dp，
          // Switch 单个就要 52dp，工具名放不下 → 开关互相压字（OPPO 实测）。
          SizedBox(
            width: double.infinity,
            child: LayoutBuilder(builder: (context, c) {
              final twoCol = c.maxWidth >= 460;
              final cell = twoCol ? (c.maxWidth - 28) / 2 - 1 : c.maxWidth;
              return Wrap(
                spacing: 28,
                runSpacing: 4,
                children: [
                  for (final e in _tools.entries)
                    SizedBox(
                      width: cell,
                      child: Row(children: [
                        Expanded(
                          child: Text(e.key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5, color: p.onSurface)),
                        ),
                        PiSwitch(
                          value: e.value,
                          semanticLabel: e.key,
                          onChanged: (bool v) async {
                            await _settings.setToolEnabled(e.key, v);
                            final t = await _settings.toolStates();
                            if (mounted) setState(() => _tools = t);
                          },
                        ),
                      ]),
                    ),
                ],
              );
            }),
          ),
          _note('开关写回 defaultTools 的是纯增量：默认开而现在关 ⇒ -name，默认关而现在开 ⇒ +name，'
              '基线 = pi 的默认工具（read / bash / edit / write）——'
              '所以 pi 以后新增的默认工具会自动跟随，不会被 App 的旧列表挡住；'
              '+name 与 -name 不能和 plain 工具名混写（混用 pi 会判为非法）。'
              '关闭中的工具下次启动不再注册（需要更细的排除时仍可直接手写 settings.json 的 defaultTools）。\n'
              'codemode = 沙箱脚本工具（模型写 JS 批量调工具）；tool_search = 按需载入未声明的工具（如 deferred 的 MCP 工具）。'
              '两者默认关闭：开启后其工具说明会占用每轮请求的 prompt token（codemode 描述预算默认约 3000 token），'
              '关闭后该增量消失；改完需重启引擎生效。'),
        ]),
        _group('会话', [
          _valueRow('会话存储目录（sessionDir）', _t('sessionDir', ''),
              () => _editText('会话存储目录', _t('sessionDir', ''), (v) async {
                    await _settings.setValue(
                        'sessionDir', v.isEmpty ? null : v);
                  }, hint: '支持绝对路径与 ~；留空用默认')),
          _valueRow(
            '新会话初始名（--name）',
            ((_args['namedArgs'] as Map?)?['--name']?.toString()) ?? '',
            () => _editText(
                '新会话初始名',
                ((_args['namedArgs'] as Map?)?['--name']?.toString()) ?? '',
                (v) async {
                  await _settings.setEngineNamedArg(
                      '--name', v.isEmpty ? null : v);
                },
                hint: '留空不指定（启动参数，重启引擎生效）'),
          ),
          _note('手动压缩在聊天页菜单发起（当前会话）。'),
        ]),
        _group('扩展（重启引擎生效）', [
          // ISSUE-056（D12/D13）：显式扩展文件 + 发现开关。
          for (final e in ((_args['extensions'] as List?) ?? const [])
              .map((e) => e.toString()))
            _extPathRow(e),
          TextButton.icon(
            onPressed: () => _editText('扩展文件绝对路径', '', (v) async {
              final list =
                  await _settings.engineExtensions();
              await _settings.setEngineExtensions(
                  [...list, v].where((e) => e.trim().isNotEmpty).toList());
              await _reload();
            }, hint: '如 /storage/emulated/0/AndroidDev/.pi/extensions/foo.ts\n'
                '（工作区 .pi/extensions 下的文件会被自动发现，无需登记在这里）'),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('添加扩展文件（--extension）', style: TextStyle(fontSize: 13.5)),
          ),
          _switch(
            '自动发现扩展（项目/用户 .pi/extensions）',
            !_flag("--no-extensions"),
            (v) async {
              await _settings.setEngineFlag('--no-extensions', !v);
              await _reload();
            },
            sub: '关闭后只加载上面登记的扩展文件',
          ),
          _note('⚠ 扩展与 pi 同权限：可读提示词、工具调用、文件与 App 内明文 API Key。'
              '本地路径只加载你自己放进设备的文件；`npm:`（O8）会从 npm 源拉取远端代码，'
              '两条来源都请先确认可信。'),
        ]),
        _group('压缩与重试', [
          _switch(
            '自动压缩（compaction.enabled）',
            _bn('compaction', 'enabled', true),
            (v) async {
              await _settings.setAutoCompaction(v); // RPC 即时 + 持久化
              await _reload();
            },
          ),
          _valueRow(
            '预留 tokens（reserveTokens）',
            '${_n('compaction', 'reserveTokens', 16384)}',
            () => _editInt('reserveTokens',
                _n('compaction', 'reserveTokens', 16384), 16384, (v) async {
              await _settings.setNested('compaction', 'reserveTokens', v);
            }),
          ),
          _valueRow(
            '保留最近 tokens（keepRecentTokens）',
            '${_n('compaction', 'keepRecentTokens', 20000)}',
            () => _editInt('keepRecentTokens',
                _n('compaction', 'keepRecentTokens', 20000), 20000,
                (v) async {
              await _settings.setNested('compaction', 'keepRecentTokens', v);
            }),
          ),
          const Divider(height: 18),
          _switch(
            '自动重试（retry.enabled）',
            _bn('retry', 'enabled', true),
            (v) async {
              await _settings.setAutoRetry(v); // RPC 即时 + 持久化
              await _reload();
            },
          ),
          const Divider(height: 18),
          // B15（ISSUE-061）：compact 诊断帧开关。此前只能手改 engine_args.json（App 私有目录）
          // ⇒ 普通用户在 App 里开不了诊断面，A3 的「请求已发出 → 收到响应帧」时间差因此拿不到。
          _switch(
            'compact 诊断帧（diagCompactFrames）',
            _args['diagCompactFrames'] == true,
            (v) async {
              await _settings.setDiagCompactFrames(v);
              await _reload();
            },
            sub: '重启引擎生效。开启后 compact 的「→ 请求已发出 / ← 收到响应帧」两类帧（脱敏后）落引擎日志，'
                '用于排查长时间卡顿与客户端中止（ISSUE-061）。',
          ),
          _valueRow(
            '最大重试次数（maxRetries）',
            '${_n('retry', 'maxRetries', 3)}',
            () => _editInt(
                'maxRetries', _n('retry', 'maxRetries', 3), 3, (v) async {
              await _settings.setNested('retry', 'maxRetries', v);
            }),
          ),
          _valueRow(
            '退避基础延迟 ms（baseDelayMs）',
            '${_n('retry', 'baseDelayMs', 2000)}',
            () => _editInt('baseDelayMs',
                _n('retry', 'baseDelayMs', 2000), 2000, (v) async {
              await _settings.setNested('retry', 'baseDelayMs', v);
            }),
          ),
        ]),
        _group('消息队列', [
          _choice('steering 模式', _t('steeringMode', 'one-at-a-time'),
              const ['one-at-a-time', 'all'], (v) async {
            await _settings.setSteeringMode(v); // RPC 即时 + 持久化
            await _reload();
          }, sub: '流式中再次发送 steering 消息的投递方式'),
          _choice('followUp 模式', _t('followUpMode', 'one-at-a-time'),
              const ['one-at-a-time', 'all'], (v) async {
            await _settings.setFollowUpMode(v);
            await _reload();
          }),
          _valueRow('流式中发送（记忆）', _streamBehaviorLabel,
              _pickStreamBehavior,
              sub: '首次选择后记住，不再弹出 steer / followUp 询问；可在此改回「每次询问」'),
        ]),
        _group('扩展与技能', [
          _switch('技能注册为命令（enableSkillCommands）',
              _b('enableSkillCommands', true),
              (v) => _setBool('enableSkillCommands', v)),
          _valueRow('packages（npm/git 包）',
              '${((_s['packages'] as List?) ?? const []).length} 项',
              () => _editStringList('packages', 'packages（每行一条）'),
              sub: 'npm 来源可用（App 内置 npm，需先装好引擎资产，O8）· '
                  'git 来源仍不可用（引擎沙盒无 git，ISSUE-047/048）'),
          _valueRow('extensions（本地扩展路径）',
              '${((_s['extensions'] as List?) ?? const []).length} 项',
              () => _editStringList('extensions', 'extensions（每行一条）')),
          _valueRow('skills（本地技能路径）',
              '${((_s['skills'] as List?) ?? const []).length} 项',
              () => _editStringList('skills', 'skills（每行一条）')),
          _valueRow('prompts（提示词模板路径）',
              '${((_s['prompts'] as List?) ?? const []).length} 项',
              () => _editStringList('prompts', 'prompts（每行一条）')),
          _valueRow('themes（主题文件路径）',
              '${((_s['themes'] as List?) ?? const []).length} 项',
              () => _editStringList('themes', 'themes（每行一条）')),
          const Divider(height: 18),
          // ISSUE-084（F4）：只读资源页 —— 看清实际装载了什么（技能/提示模板来自 get_commands，主题来自 <pihome>/themes）
          _valueRow('资源（技能 / 提示模板 / 主题）', '查看 →',
              () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const ResourcesPage())),
              sub: '清单来自 pi 的 get_commands（技能/提示模板）与 <pihome>/themes；只读不写，见 ISSUE-084'),
          const Divider(height: 18),
          _cliPanel(),
          _note('上面三项按钮通过内嵌 node 执行 `pi install / remove / list`（ISSUE-023）。'
              '安装来源目前仅支持 npm 包名与本地路径（git 系列因沙盒无 git 不可用，见 ISSUE-047）；'
              '输出面板展示的是 pi 的原始 stdout/stderr，失败时原文即诊断依据。'),
        ]),
        _group('MCP 协议生态', [
          _valueRow('MCP 服务器（pi 内建）', '管理 →',
              () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const McpPage())),
              sub: '新增/删除 stdio 与 HTTP 服务器、暴露模式（codemode/deferred/direct/hidden）、'
                  'OAuth 登录（复制授权 URL 兜底）；项目级 .pi/mcp.json 只读展示。'
                  '变更写入 pihome/mcp.json，**重启引擎生效**。'),
          _note('MCP 由内嵌 pi 的 `pi mcp` 命令管理（ISSUE-080，解 ISSUE-079 之后开工）；'
              'App 走**一次性 CLI 通道**读写，不占用 RPC 帧通道（AGENTS §5.1）。'),
        ]),
        _group('上下文与信任', [
          _switch(
            '禁用上下文文件（--no-context-files）',
            _flag('--no-context-files'),
            (v) async {
              await _settings.setEngineFlag('--no-context-files', v);
              await _reload();
            },
            sub: '不自动加载 AGENTS.md / CLAUDE.md（启动参数，重启引擎生效）',
          ),
          _choice('项目信任默认（defaultProjectTrust）',
              _t('defaultProjectTrust', 'ask'),
              const ['ask', 'always', 'never'], (v) async {
            await _settings.setValue('defaultProjectTrust', v);
            await _reload();
          }, sub: '仅全局生效；单目录信任开关在引擎页工作目录卡片'),
        ]),
        _group('供应商凭证', [
          _valueRow(
            '供应商目录（${kProviders.length} 家）',
            _configuredCount == 0 ? '未配置' : '已配置 $_configuredCount 家',
            () async {
              await Navigator.of(context).push(ProviderCatalogPage.route());
              await _reload();
            },
            sub: 'Key 只落 App 私有目录，界面永不回显；支持剪贴板导入',
          ),
          _note('OAuth / 订阅类（ChatGPT Codex、Claude Pro、Copilot 等）需浏览器交互登录，'
              'App 内不支持，目录页内有说明。'),
        ]),
        _group('网络', [
          _valueRow('HTTP 代理（httpProxy）', _t('httpProxy', ''),
              () => _editText('HTTP 代理', _t('httpProxy', ''), (v) async {
                    await _settings.setValue(
                        'httpProxy', v.isEmpty ? null : v);
                  }, hint: '如 http://127.0.0.1:7890（仅全局）')),
          // ISSUE-061：provider 不吐数据时 pi 每次尝试要等 5 分钟（默认）才超时，
          // 叠加 3 次重试 ≈ 20 分钟；调小可让 compact 这类卡住的请求更快报错。
          _choice(
              'HTTP 空闲超时（httpIdleTimeoutMs）',
              _idleTimeoutLabel(),
              const ['5 分钟（默认）', '30 秒', '1 分钟', '2 分钟', '禁用（不限）'],
              (v) async {
            final ms = switch (v) {
              '30 秒' => 30000,
              '1 分钟' => 60000,
              '2 分钟' => 120000,
              '禁用（不限）' => 0,
              _ => null, // 5 分钟（默认）→ 删除键，回落到 pi 默认值
            };
            await _settings.setValue('httpIdleTimeoutMs', ms);
            await _reload();
          },
              sub: '单次 HTTP 请求多久收不到数据就判超时（重启引擎生效）。'
                  '默认 5 分钟；调小可让卡住的请求更快失败，'
                  '但太短可能误杀网络慢或长响应的模型调用'),
          _switch(
            '离线模式（--offline）',
            _flag('--offline'),
            (v) async {
              await _settings.setEngineFlag('--offline', v);
              await _reload();
            },
            sub: '禁用启动时网络操作（启动参数，重启引擎生效）',
          ),
          _switch(
            '跳过版本检查（PI_SKIP_VERSION_CHECK）',
            _env('PI_SKIP_VERSION_CHECK') == '1',
            (v) async {
              await _settings.setEngineEnv(
                  'PI_SKIP_VERSION_CHECK', v ? '1' : null);
              await _reload();
            },
          ),
          _switch('安装遥测（enableInstallTelemetry）',
              _b('enableInstallTelemetry', true),
              (v) => _setBool('enableInstallTelemetry', v),
              sub: '匿名安装/更新 ping；关闭不影响更新检查'),
          _switch('分析数据共享（enableAnalytics）',
              _b('enableAnalytics', false),
              (v) => _setBool('enableAnalytics', v)),
        ]),
        _group('Shell', [
          _valueRow('shell 路径（shellPath）', _t('shellPath', '内置 libbash.so'),
              () => _editText('shellPath', _t('shellPath', ''), (v) async {
                    await _settings.setValue(
                        'shellPath', v.isEmpty ? null : v);
                  }, hint: '留空恢复内置 bash（每次启动自动刷新路径）')),
          _valueRow('命令前缀（shellCommandPrefix）',
              _t('shellCommandPrefix', ''),
              () => _editText(
                  'shellCommandPrefix', _t('shellCommandPrefix', ''),
                  (v) async {
                    await _settings.setValue(
                        'shellCommandPrefix', v.isEmpty ? null : v);
                  }, hint: '每条 bash 命令的前缀，留空无')),
          _valueRow('npm 命令（npmCommand）',
              ((_s['npmCommand'] as List?) ?? const []).join(' '),
              () => _editText(
                    'npmCommand',
                    ((_s['npmCommand'] as List?) ?? const []).join(' '),
                    (v) async {
                      final list = v
                          .split(RegExp(r'\s+'))
                          .where((e) => e.isNotEmpty)
                          .toList();
                      await _settings.setValue(
                          'npmCommand', list.isEmpty ? null : list);
                    },
                    hint: '空格分隔 argv，如 mise exec node@20 -- npm',
                  )),
        ]),
        _group('图片', [
          _switch('自动缩放（images.autoResize）', _bn('images', 'autoResize', true),
              (v) => _setNestedBool('images', 'autoResize', v),
              sub: '缩放至最大 2000×2000 再发送'),
          _switch('阻止图片发送（images.blockImages）',
              _bn('images', 'blockImages', false),
              (v) => _setNestedBool('images', 'blockImages', v)),
          _note('聊天页「＋」已可附图/文件（相册或文件选择器）。模型侧收图上限由模型目录决定：'
              '当前为 2000×2000 / ≤4.5 MB，pi 会自动缩放并追加 [Image: …] 注记。'),
        ]),
        _group('外观', [
          Row(children: [
            Expanded(
              child: Text('App 主题（当前：${themeNotifier.value.spec.nameZh}）',
                  style: TextStyle(fontSize: 14, color: p.onSurface)),
            ),
            TextButton.icon(
              icon: Icon(Icons.palette_outlined, size: 18, color: p.accent),
              label: Text('选择主题', style: TextStyle(color: p.accent)),
              onPressed: () => _pickTheme(context),
            ),
          ]),
          _valueRow('pi 主题（theme）', _t('theme', ''),
              () => _editText('pi 主题', _t('theme', ''), (v) async {
                    await _settings.setValue('theme', v.isEmpty ? null : v);
                  }, hint: 'dark / light / 自定义主题名'),
              sub: '仅桌面 TUI 生效；App 配色由上方主题选择器独立控制（22 套）'),
        ]),
        KeyedSubtree(
          key: _groupKeys.putIfAbsent('about', () => GlobalKey()),
          child: Card(
          color: p.surfaceAlt,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  '关于：基于 MIT 开源项目 pi 构建，非官方客户端 · '
                  'PiPocket $kAppVersion ($kAppVersionCode) · '
                  'pi ${_piVersion ?? '探测中…'} · node 26.4.0（内嵌）',
                  style: TextStyle(fontSize: 12, color: p.onSurfaceDim, height: 1.6)),
              if (_piVersionError != null) ...[
                const SizedBox(height: 4),
                SelectableText(
                    '版本探测失败：$_piVersionError',
                    style: TextStyle(fontSize: 11.5, color: p.warn, height: 1.5)),
              ],
              const SizedBox(height: 6),
              Text(
                  '版本号由内嵌 node 执行 `pi --version` 实时读取（ISSUE-023）；'
                  'TUI 专属项（键位 / 全屏 / 编辑器 / 边距等）仅桌面终端生效，本页不提供（PRD §5-42）。',
                  style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim, height: 1.6)),
              const SizedBox(height: 8),
              Row(children: [
                TextButton.icon(
                  icon: Icon(Icons.refresh, size: 16, color: p.accent),
                  label: Text('重新探测版本', style: TextStyle(color: p.accent)),
                  onPressed: _loadPiVersion,
                ),
              ]),
            ]),
          ),
        ),
        ),
    ];
    // 用户要求（2026-10-08）：**手机竖屏去掉左侧导航栏，只留右侧内容**。
    // 平板（≥600dp）保持两级树（左导航 + 右卡片）——设计稿 `*_tablet_*` 是两列。
    final navW = size.width >= 1000 ? 248.0 : (size.width >= 600 ? 200.0 : 0.0);
    final narrowNav = navW == 0;
    // SingleChildScrollView（而非 ListView）：分组锚点需要全部构建，
    // ensureVisible 才能定位到视口外的分组（ListView 懒构建会让 context 为 null）。
    final list = SingleChildScrollView(
      controller: _scrollCtrl,
      padding: EdgeInsets.all(narrowNav ? 12 : (size.width < 400 ? 14 : 22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    if (narrowNav) return list;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: navW,
        margin: const EdgeInsets.only(left: 14, top: 14, bottom: 14),
        decoration: BoxDecoration(
          color: t.bgSide,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border),
        ),
        child: _navColumn(t),
      ),
      Expanded(child: list),
    ]);
  }

  Widget _navColumn(PiTokens t, {bool narrow = false}) {
    return ListView(
      padding: EdgeInsets.symmetric(vertical: narrow ? 6 : 10),
      children: [
        for (final g in _navGroups) ...[
          if (g.section.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(narrow ? 8 : 14, narrow ? 9 : 12, 8, 4),
              child: Text(g.section,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: narrow ? 8.5 : 9.5, mono: true, color: t.text3)),
            ),
          InkWell(
            onTap: () => _jumpTo(g.id),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: narrow ? 4 : 8, vertical: 1),
              padding: EdgeInsets.symmetric(horizontal: narrow ? 7 : 10, vertical: narrow ? 6 : 8),
              decoration: BoxDecoration(
                color: _activeGroup == g.id ? t.listActiveBg : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                boxShadow: _activeGroup == g.id && t.listActiveShadow.isNotEmpty
                    ? t.listActiveShadow
                    : null,
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(
                          g.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: piText(t,
                              size: narrow ? 10.5 : 12.5,
                              color: _activeGroup == g.id ? t.emphasisText : t.text2,
                              weight: _activeGroup == g.id ? FontWeight.w600 : FontWeight.w400),
                        ),
                      ),
                      // 设计稿（`pipoc_tablet_portrait.png` 导航）：MCP 项带 `NEW` 徽标 + 版本副行。
                      if (g.id == 'mcp') ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: t.accent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text('NEW',
                              style: piText(t,
                                  size: narrow ? 7 : 8,
                                  weight: FontWeight.w800,
                                  color: t.btnText)),
                        ),
                      ],
                    ]),
                    if (g.id == 'mcp')
                      Text('自 1.0.4',
                          style: piText(t, size: narrow ? 8 : 9, mono: true, color: t.text3)),
                  ]),
                ),
                if (g.cnt.isNotEmpty || g.id == 'providers')
                  Text(
                    g.id == 'providers' ? '$_configuredCount' : g.cnt,
                    style: piText(t, size: narrow ? 8.5 : 10, mono: true, color: t.text3),
                  ),
              ]),
            ),
          ),
        ],
      ],
    );
  }

  Widget _group(String title, List<Widget> children) {
    final key = _groupKeys.putIfAbsent(_titleToId[title] ?? title, () => GlobalKey());
    return KeyedSubtree(key: key, child: _groupInner(title, children));
  }

  Widget _groupInner(String title, List<Widget> children) {
    final p = PaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(title,
              style: TextStyle(fontSize: 12.5, letterSpacing: 1, color: p.accent)),
        ),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: children))),
      ]),
    );
  }

  /// 外观选择：22 套主题 + 官方双套亮度（选择器见 ui/theme_picker.dart）。
  void _pickTheme(BuildContext context) => showThemePicker(context);
}
