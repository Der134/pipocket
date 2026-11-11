/// 引擎页（完整版）与引擎面板（四栏右列）——v2 重构。
///
/// 数据/行为全部沿用既有服务：EngineService（状态/启停/自愈/电池白名单）、
/// EngineSetup（资产安装）、SettingsManager（启动参数/工具）、WorkspaceManager
/// （工作区切换）、SessionManager（会话数/导出）、EngineLog（日志尾读）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show ProcessInfo;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../chat_reducer.dart' show selfTestFailureReceipt;
import '../dir_picker.dart';
import '../engine_log.dart';
import '../engine_service.dart';
import '../engine_setup.dart';
import '../engine_test.dart';
import '../mcp_manager.dart';
import '../session_manager.dart';
import '../settings_manager.dart';
import '../shell_state.dart';
import '../theme.dart';
import '../workspace_manager.dart';
import 'primitives.dart';
import 'run_recovery.dart';
import 'theme_signature.dart';

/// 自检回执（跨引擎页/面板共享 + 持久化）。
final engineSelfTestReceipt = ValueNotifier<String?>(null);

/// 连通性自检确认（设计 D.2）：会产生一次最小模型调用，先确认再发送。
Future<void> confirmSelfTest(BuildContext context, EngineViewModel vm) async {
  if (vm.selfTesting) return;
  final ok = await piConfirm(
    context,
    title: '连通性自检',
    body: '将向当前模型发送一条最小消息（「只回复 OK」）并等待回复。\n\n'
        '会产生一次极小额的模型调用（通常不到一分钱），消息会留在当前会话里。',
    confirmText: '发送',
  );
  if (ok) await vm.runSelfTest();
}

Future<void> confirmResetEngineAssets(BuildContext context, EngineViewModel vm) async {
  if (vm.installing || vm.busy || vm._svc.status.value != EngineStatus.stopped) return;
  final ok = await piConfirm(
    context,
    title: '重置引擎资产',
    body: '会清理引擎资产，不会删除会话/凭证。\n'
        '现有资产会先移到隔离目录，然后重新安装内嵌资产。\n'
        '安装成功后仅保留最近一份隔离资产，清理更早的备份。',
    confirmText: '重置并安装',
    danger: true,
  );
  if (ok) await vm.resetAssets();
}

class EnginePage extends StatefulWidget {
  const EnginePage({super.key});
  @override
  State<EnginePage> createState() => _EnginePageState();
}

class EnginePane extends StatefulWidget {
  const EnginePane({super.key});
  @override
  State<EnginePane> createState() => _EnginePaneState();
}

/// 引擎页/面板共用的数据模型（避免两处重复接线）。
class EngineViewModel extends ChangeNotifier {
  EngineViewModel({EngineService? service}) : _svc = service ?? EngineService.instance;
  final EngineService _svc;
  final _sess = SessionManager.instance;
  final _ws = WorkspaceManager.instance;

  bool? batteryIgnoring;
  String? workspacePath;
  String? desiredWorkspace;
  String get workspaceLabel {
    final effective = _sess.effectiveWorkspace;
    final label = _svc.isRunning
        ? '${effective ?? "运行目录未知"}${desiredWorkspace != effective ? "\n已保存：${desiredWorkspace ?? '未设置'}" : ""}'
        : '未运行；已保存：${desiredWorkspace ?? "未设置"}';
    return '$label${_sess.pendingWorkspace == null ? "" : "\n等待进入：${_sess.pendingWorkspace}"}'
        '${_sess.workspaceError == null ? "" : "\n${_sess.workspaceError}"}';
  }
  String? legacyWorkspace;
  int? sessionCount;
  int assetVersion = 0;
  String piVersion = '—';
  String? gitStatus;
  String? npmStatus;
  List<String> extensions = const [];
  int toolCount = 0;

  /// 设计稿（`00-MASTER-INDEX` §2.2）：已加载卡片要显示「MCP 活跃节点 ×N」。
  /// `mcpConfigured` = pihome/mcp.json 里的服务器数（快读）；
  /// `mcpActive` = `pi mcp list --json` 中 state 正常的数量（惰性慢探测，null = 尚未探测）。
  int mcpConfigured = 0;
  int? mcpActive;
  bool _mcpProbed = false;

  /// 官方方案（21/22）遥测条的真实数值：RPC 往返（ms）与进程 RSS（MB）。
  double? rpcMs;
  int? rssMb;
  int? httpIdleTimeoutMs;
  double? ctxPercent;
  String costText = '—';
  String? selfTestText;
  bool selfTesting = false;
  bool installing = false;
  String installMsg = '';
  bool busy = false;
  bool get canToggle => _svc.status.value == EngineStatus.starting ||
      (!busy && (_svc.isRunning || _svc.canStart));
  String get startStopLabel => _svc.status.value == EngineStatus.stopping
      ? (_svc.cleanupError.value == null ? '停止中…' : '清理超时')
      : (_svc.isRunning || _svc.status.value == EngineStatus.starting ? '停止引擎' : '启动引擎');
  List<String> logLines = const [];
  bool logExpanded = false;

  bool _attached = false;

  void attach() {
    if (_attached) return;
    _attached = true;
    _svc.status.addListener(_notify);
    _svc.availabilityVersion.addListener(_notify);
    _svc.runBarrierVersion.addListener(_notify);
    _svc.cleanupError.addListener(_notify);
    _svc.foregroundError.addListener(_notify);
    _svc.markerError.addListener(_notify);
    _svc.assetsReady.addListener(_notify);
    _svc.assetsNeedsUpdate.addListener(_notify);
    _svc.autoRestartCount.addListener(_notify);
    engineSelfTestReceipt.addListener(_onReceipt);
    // ISSUE-092：切会话 / `/cd` / 跨工作区 `/import` 都会 `sessionChanged++`
    // ⇒ 必须重取「工作区」卡（不能只 notifyListeners：卡片读的是 WorkspaceManager 的值，
    // 此前真机实测卡片停在启动时的旧值，页头已变而卡片没变）。
    _sess.sessionChanged.addListener(_onSessionChanged);
    _svc.refreshAssetsReady();
    _loadManifest();
    _loadReceipt();
    refresh();
  }

  void detach() {
    if (!_attached) return;
    _attached = false;
    _svc.status.removeListener(_notify);
    _svc.availabilityVersion.removeListener(_notify);
    _svc.runBarrierVersion.removeListener(_notify);
    _svc.cleanupError.removeListener(_notify);
    _svc.foregroundError.removeListener(_notify);
    _svc.markerError.removeListener(_notify);
    _svc.assetsReady.removeListener(_notify);
    _svc.assetsNeedsUpdate.removeListener(_notify);
    _svc.autoRestartCount.removeListener(_notify);
    _sess.sessionChanged.removeListener(_onSessionChanged);
    engineSelfTestReceipt.removeListener(_onReceipt);
    dispose();
  }

  /// 会话/工作区变化 ⇒ 只重取「工作区」相关字段（比整页 `refresh()` 便宜）。
  void _onSessionChanged() => unawaited(refreshWorkspace());

  void _onReceipt() {
    selfTestText = engineSelfTestReceipt.value;
    notifyListeners();
  }

  void _notify() => notifyListeners();

  Future<void> _loadManifest() async {
    try {
      final raw = await rootBundle.loadString('assets/engine/engine_manifest.json');
      final j = jsonDecode(raw) as Map<String, dynamic>;
      assetVersion = (j['assetVersion'] as num?)?.toInt() ?? 0;
      piVersion = (j['piVersion'] as String?) ?? '—';
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _loadReceipt() async {
    try {
      // F1（phase-81 真机复现）：SP 里只有**成功**回执（失败态不落盘，见 runSelfTest），
      // 而旋转跨密度重建出的新 VM 曾在这里**无条件**把 SP 旧值写进全局 notifier ——
      // 本会话内的失败态被覆盖成旧的「上次自检 Ns ✓」，且转回竖屏也不恢复。
      // 现在只在全局无值时补 SP：全局已有值 ⇒ 本会话已有更新的结果（成功或失败），
      // 一律不覆盖，跨页共享语义不变。
      if (engineSelfTestReceipt.value == null) {
        final sp = await SharedPreferences.getInstance();
        final secs = sp.getDouble('engine.lastSelfTestSec');
        if (secs != null) {
          engineSelfTestReceipt.value = '上次自检 ${secs.toStringAsFixed(1)}s ✓';
        }
      }
      // phase-81 修过的另一半照旧：ValueNotifier 赋**同一个值不会通知**，新 VM
      // 只能靠这次显式同步拿回执；全局有值（含本会话失败态）时也走这里取到值。
      _onReceipt();
    } catch (_) {}
  }

  /// 只重取「工作区」卡的数据（`_ws.currentPath()` + 该工作区会话数）并刷新 UI。
  /// ISSUE-092：抽出来是为了让会话/工作区变化时能廉价地刷新（不必跑整页 `refresh()`）。
  int _workspaceRefreshSerial = 0;
  Future<void> refreshWorkspace() async {
    final serial = ++_workspaceRefreshSerial;
    final token = _svc.sessionToken;
    try {
      final desired = await _ws.currentPath() ?? await _ws.defaultPath();
      final legacy = await _ws.legacyPath();
      final sessions = await _sess.listSessions();
      if (serial != _workspaceRefreshSerial || token != _svc.sessionToken) return;
      desiredWorkspace = desired;
      workspacePath = _svc.isRunning ? _sess.effectiveWorkspace : desired;
      legacyWorkspace = legacy;
      final cwd = workspacePath;
      sessionCount = sessions.where((s) => s['cwd'] == cwd).length;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refresh() async {
    try {
      batteryIgnoring = await _svc.isIgnoringBatteryOptimizations();
    } catch (_) {}
    await refreshWorkspace();
    // ISSUE-094：本页「导出 HTML」读 `_sess.currentSessionFile`，而冷启动后无人写入它
    // （只有 switch/new/fork 会写）⇒ 用户一进引擎页就点导出会得到 `Bad state: 当前没有会话文件`。
    try {
      await _sess.syncSessionFile();
    } catch (_) {}
    try {
      final s = await SettingsManager.instance.readSettings();
      httpIdleTimeoutMs = (s['httpIdleTimeoutMs'] as num?)?.toInt();
      extensions = await SettingsManager.instance.engineExtensions();
      toolCount = (await SettingsManager.instance.toolStates()).length;
    } catch (_) {}
    // 设计稿 §2.2 已加载卡片：MCP 活跃节点。配置数是快读；活跃数只在首次刷新时惰性探测
    // （`pi mcp list` 会真连服务器，失败态要等超时——不能每次刷新都等它）。
    try {
      mcpConfigured = await McpManager.configuredCount();
      if (!_mcpProbed && _svc.isRunning) {
        _mcpProbed = true;
        unawaited(McpManager.activeCount().then((n) {
          if (n == null) return;
          mcpActive = n;
          notifyListeners();
        }));
      }
    } catch (_) {}
    try {
      final support = await EngineSetup.supportDir();
      logLines = EngineLog.tail(support.path, 60);
      if (_svc.isRunning) {
        // 官方方案遥测条：RPC 往返实测（真值，不编造）。
        final sw = Stopwatch()..start();
        final ticket = _sess.captureRead();
        if (ticket == null) return;
        final st = await _sess.readRpc(ticket, {'type': 'get_session_stats'});
        rpcMs = sw.elapsedMicroseconds / 1000.0;
        final d = st['data'] as Map<String, dynamic>? ?? {};
        // pi 1.3.0：contextUsage 键存在即权威；旧引擎才走 tokens/contextWindow 折算。
        final pct = await _svc.percentFromStats(d, expected: ticket.engine);
        if (!_sess.accepts(ticket)) return;
        ctxPercent = pct == null ? null : (pct / 100).clamp(0.0, 1.0);
        costText = d['cost'] == null ? '—' : '\$${(d['cost'] as num).toStringAsFixed(2)}';
      }
    } catch (_) {}
    // 进程 RSS（真实内存占用）。
    try {
      rssMb = (ProcessInfo.currentRss / (1024 * 1024)).round();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> toggleEngine() async {
    if (!canToggle) return;
    busy = true;
    notifyListeners();
    try {
      if (_svc.status.value == EngineStatus.running ||
          _svc.status.value == EngineStatus.starting) {
        await _svc.stop();
      } else {
        await _svc.start();
      }
    } catch (_) {}
    busy = false;
    notifyListeners();
    refresh();
  }

  Future<void> forceRestart() async {
    if (_svc.isBusy || busy) return;
    busy = true;
    notifyListeners();
    try {
      await _svc.restart();
    } catch (_) {}
    busy = false;
    notifyListeners();
    refresh();
  }

  Future<void> forceReset() async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try { await _svc.forceReset(); }
    catch (_) {} // EngineService retains the cleanup error for both views.
    finally { busy = false; notifyListeners(); }
  }

  Future<void> installAssets() async {
    final force = _svc.assetsNeedsUpdate.value;
    installing = true;
    installMsg = force ? '重装中…' : '解压中…';
    notifyListeners();
    try {
      await EngineSetup.extractPi(
        force: force,
        onProgress: (n) {
          installMsg = n < 0 ? '已安装（跳过）' : '已解压 $n 个文件…';
          notifyListeners();
        },
      );
      await _svc.refreshAssetsReady();
      installMsg = '安装完成，可以启动引擎了';
    } catch (e) {
      installMsg = '失败: $e';
    } finally {
      installing = false;
      notifyListeners();
    }
  }


  Future<void> resetAssets() async {
    if (installing || busy || _svc.status.value != EngineStatus.stopped) return;
    installing = true;
    installMsg = '重置并安装中…';
    notifyListeners();
    try {
      final quarantineBytes = await EngineSetup.resetEngineAssets(onProgress: (n) {
        installMsg = '已解压 $n 个文件…';
        notifyListeners();
      });
      await _svc.refreshAssetsReady();
      installMsg = '安装完成，可以启动引擎了；保留一份隔离资产 '
          '${(quarantineBytes / 1024 / 1024).toStringAsFixed(1)} MB';
    } catch (e) {
      installMsg = '重置或安装失败：$e；旧资产仍在原目录或隔离目录';
    } finally {
      installing = false;
      notifyListeners();
    }
  }

  Future<void> runSelfTest() async {
    if (!_svc.isRunning || selfTesting) return;
    selfTesting = true;
    notifyListeners();
    final sw = Stopwatch()..start();
    final done = Completer<Map<String, dynamic>>();
    final sub = _svc.events.listen((e) {
      if (e['type'] != 'message_end' || done.isCompleted) return;
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] != 'assistant') return;
      final content = m?['content'];
      final text = content is List
          ? content.whereType<Map<dynamic, dynamic>>().map((c) => (c['text'] as String?) ?? '').join()
          : content?.toString() ?? '';
      done.complete({'error': m?['errorMessage'] as String?, 'text': text});
    });
    try {
      await _sess.runPrompt({'type': 'prompt', 'message': '连通性自检：只回复两个字母 OK。'});
      final r = await done.future.timeout(const Duration(seconds: 60),
          onTimeout: () => <String, dynamic>{'error': '60 秒内没有收到回复（超时）', 'text': ''});
      sw.stop();
      final secs = sw.elapsedMilliseconds / 1000;
      final err = r['error'] as String?;
      final text = (r['text'] as String?) ?? '';
      final ok = err == null && text.isNotEmpty;
      // F2a：回执必须带上**原始错误**（此前 split('\n').first 把「原始错误：<raw>」
      // 整段丢掉 → 真机上根因完全捞不到）。selfTestFailureReceipt 把动作行与 raw
      // 拼成单行，hero 副标题的单行观感不变。
      engineSelfTestReceipt.value = ok
          ? '上次自检 ${secs.toStringAsFixed(1)}s ✓'
          : '自检失败：${selfTestFailureReceipt(err ?? '回复为空（content 空数组）')}';
      // ISSUE-064：**只在成功时**落盘。此前失败也写 engine.lastSelfTestSec，
      // 而两处读方（引擎页/聊天统计条）无条件拼「上次自检 Ns ✓」→ 一次 401/超时后
      // 界面会长期显示假的 ✓。该统计只在平板/宽屏可见，属平板专有回归。
      if (ok) {
        try {
          final sp = await SharedPreferences.getInstance();
          await sp.setDouble('engine.lastSelfTestSec', secs);
        } catch (_) {}
      }
    } catch (e) {
      engineSelfTestReceipt.value = '自检发送失败：$e';
    } finally {
      sub.cancel();
      selfTesting = false;
      notifyListeners();
    }
  }

  Future<String> exportDiagnostics() => _svc.exportDiagnostics();

  /// 展开日志：异步补读最近 400 行。
  Future<void> loadFullLog() async {
    try {
      final support = await EngineSetup.supportDir();
      logLines = EngineLog.tail(support.path, 400);
      logExpanded = true;
      notifyListeners();
    } catch (_) {}
  }

  void collapseLog() {
    logExpanded = false;
    notifyListeners();
  }

  Future<String> exportHtml() async {
    final file = _sess.currentSessionFile;
    if (file == null || file.isEmpty) {
      throw StateError('当前没有会话文件');
    }
    final id = file.split('/').last.replaceAll('.jsonl', '');
    return _sess.exportHtml(id);
  }

  Future<WorkspaceEnterResult?> changeWorkspace(BuildContext context) async {
    final picked = await pickDirectory(context, initial: workspacePath);
    if (picked == null) return null;
    try {
      final WorkspaceEnterResult r;
      if (_svc.hasRunBarrier) {
        if (!context.mounted || !await confirmStopAndSwitch(context) || !context.mounted) return null;
        r = await _sess.stopAndEnterWorkspace(picked);
      } else {
        r = await _sess.enterWorkspace(picked);
      }
      await refresh();
      return r;
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return null;
    }
  }

  Future<void> setTrust(bool on) async {
    await SettingsManager.instance.setEngineFlag('--approve', on);
    await SettingsManager.instance.setEngineFlag('--no-approve', !on);
    notifyListeners();
  }

  bool get trustEnabled {
    return true; // 默认 --approve；UI 状态由设置页管理（此处仅展示）
  }
}

// ── 页面与面板 ────────────────────────────────────────────────────────

class _EnginePageState extends State<EnginePage> {
  final vm = EngineViewModel();
  final probe = EngineProbe();
  bool probeRunning = false;
  bool exporting = false;
  bool _trustChecking = false;

  /// ISSUE-065：扩展 setTitle/setStatus/setWidget 到货即刷新扩展卡。
  StreamSubscription<dynamic>? _extSub;

  @override
  void initState() {
    super.initState();
    vm.attach();
    vm.addListener(_onVm);
    // ISSUE-056（D15）：首次检测到扩展时一次性信任确认（扩展与 pi 同权限）。
    EngineService.instance.commandsVersion.addListener(_maybeTrustPrompt);
    EngineService.instance.commandsVersion.addListener(_onVm);
    // ISSUE-065（v2 回归修复）：v1 的 `_ExtCommandsCard` 监听 extensionUi + status
    // 把扩展的标题/状态/widget 回显到引擎卡；v2 重写时监听与回显一起丢了
    // （宿主注释还留着「上屏呈现留待下一轮」），而 ISSUE-056/进度表一直记着"上屏成立"。
    // ① 流事件：setStatus/setWidget/setTitle 到达时重绘；
    // ② engine status：引擎停止/重启会**清空**桥里的落点，而清空不发流事件（ISSUE-059 #4）。
    _extSub = EngineService.instance.extensionUi.listen((_) => _onVm());
    EngineService.instance.status.addListener(_onVm);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTrustPrompt());
  }

  /// 首次检测到扩展时弹信任确认；确认/禁用后不再弹（`ext_trust_ack`）。
  Future<void> _maybeTrustPrompt() async {
    if (_trustChecking || !mounted) return;
    _trustChecking = true;
    try {
      final exts = {
        for (final c in EngineService.instance.piCommands)
          if (c['source'] == 'extension')
            ((c['sourceInfo'] as Map?)?['path'] as String? ?? '?')
      };
      if (exts.isEmpty) return;
      final sp = await SharedPreferences.getInstance();
      if (sp.getBool('ext_trust_ack') == true) return;
      await sp.setBool('ext_trust_ack', true);
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (bc) => AlertDialog(
          title: const Text('检测到项目扩展'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final e in exts)
              Text(e, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            const Text('扩展与 pi 同权限：可读工具调用、文件与 App 内 API Key。'
                '如非本人放置，请禁用扩展发现。'),
          ]),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(bc);
                await SettingsManager.instance.setEngineFlag('--no-extensions', true);
              },
              child: const Text('禁用扩展发现'),
            ),
            FilledButton(
                onPressed: () => Navigator.pop(bc), child: const Text('是我放的，继续')),
          ],
        ),
      );
    } finally {
      _trustChecking = false;
    }
  }

  void _onVm() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    EngineService.instance.commandsVersion.removeListener(_maybeTrustPrompt);
    EngineService.instance.commandsVersion.removeListener(_onVm);
    _extSub?.cancel();
    EngineService.instance.status.removeListener(_onVm);
    vm.removeListener(_onVm);
    vm.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final svc = EngineService.instance;
    final narrow = MediaQuery.sizeOf(context).width < 400;
    return ListView(
      padding: EdgeInsets.fromLTRB(narrow ? 14 : 24, narrow ? 10 : 18, narrow ? 14 : 24, 28),
      children: [
        // 设计稿（`bento_tablet_portrait.png` / `bento_phone_portrait_engine.png` / `bento_tablet_wide_engine.png`）：
        // 引擎页最顶部是**该主题的签名 KPI 条**（真实数据；Bento = 非对称模块）。
        PiSignatureStrip(
          facts: (
            piVersion: vm.piVersion,
            assetVersion: vm.assetVersion,
            node: '24.22.1',
            tools: vm.toolCount,
            mcpConfigured: vm.mcpConfigured,
            mcpActive: vm.mcpActive,
            selfTest: vm.selfTestText,
            running: svc.status.value == EngineStatus.running,
            sessions: vm.sessionCount ?? 0,
            model: vm.piVersion,
            rpcMs: vm.rpcMs,
            rssMb: vm.rssMb,
            agents: 3,
          ),
        ),
        const SizedBox(height: 16),
        _header(t, svc),
        const SizedBox(height: 14),
        if (svc.assetsNeedsUpdate.value) ...[
          // ISSUE-073（D-C）：此前这里把**内嵌 manifest 的期望值**（vm.assetVersion）
          // 写成「设备 assetVersion」，措辞易误读；改为 marker 实际值 + 内嵌期望值并列。
          _banner(t, '引擎资产已过期：设备已装 assetVersion ${svc.assetsMarkerVersion.value ?? '未知'}'
              '、内嵌 assetVersion ${vm.assetVersion}，'
              '停止引擎后点「重装引擎资产」，下次启动生效。'),
          const SizedBox(height: 12),
        ],
        _hero(t, svc),
        const SizedBox(height: 12),
        _metrics(t, svc),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (ctx, c) {
          final two = c.maxWidth >= 900;
          final left = _extCard(t);
          final right = _keepAliveCard(t, svc);
          return two
              // 稿（`glass_tablet_wide_engine.png`）：两卡**等高、顶底对齐**。
              // 用 IntrinsicHeight 先定高再 stretch（AGENTS §5.2：无界高度内不得直接 stretch）。
              ? IntrinsicHeight(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: left),
                        const SizedBox(width: 12),
                        Expanded(child: right),
                      ]),
                )
              : Column(children: [left, const SizedBox(height: 12), right]);
        }),
        const SizedBox(height: 12),
        _logCard(t, svc),
        const SizedBox(height: 12),
        _workspaceCard(t, svc),
        const SizedBox(height: 12),
        _probeCard(t),
        const SizedBox(height: 12),
        _providersEntry(t),
      ],
    );
  }

  Widget _header(PiTokens t, EngineService svc) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('引擎',
          style: piTitle(t,
              size: 17, weight: FontWeight.w700, color: t.text, applyScale: false)),
      const SizedBox(height: 3),
      Text('EngineService 只管进程生命周期 · JSONL 帧拆装 · RPC 关联；两条执行通道刻痕分开',
          style: piText(t, size: 11.5, color: t.text3)),
    ]);
  }

  Widget _banner(PiTokens t, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: t.warnSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: t.warn.withValues(alpha: .5)),
        ),
        child: Row(children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: t.warn),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: piText(t, size: 11.5, height: 1.5, color: t.text))),
        ]),
      );

  Widget _hero(PiTokens t, EngineService svc) {
    final status = svc.status.value;
    final running = status == EngineStatus.running;
    final ready = svc.assetsReady.value;
    final title = switch (status) {
      EngineStatus.running => '引擎运行中',
      EngineStatus.starting => '启动中…',
      EngineStatus.stopping => svc.cleanupError.value == null ? '停止中…' : '清理超时',
      EngineStatus.crashed => '引擎异常（已自愈 ${svc.autoRestartCount.value} 次）',
      EngineStatus.stopped => ready == false ? '引擎未就绪（先安装资产）' : '引擎已停止',
    };
    final dotColor = switch (status) {
      EngineStatus.running => t.ok,
      EngineStatus.starting => t.warn,
      EngineStatus.stopping => t.warn,
      EngineStatus.crashed => t.errText,
      EngineStatus.stopped => ready == false ? t.warn : t.text3,
    };
    final subtitle = [
      '前台 Service · specialUse',
      if (svc.foregroundError.value != null) svc.foregroundError.value!,
      if (svc.markerError.value != null) svc.markerError.value!,
      '已自愈 ${svc.autoRestartCount.value} 次（退避 1s/2s/4s ×3）',
      vm.batteryIgnoring == true ? '电池白名单 ✓' : '电池白名单未加',
      if (vm.httpIdleTimeoutMs != null)
        '空闲超时 ${vm.httpIdleTimeoutMs == 0 ? '不限' : '${vm.httpIdleTimeoutMs! ~/ 1000}s'}',
      if (vm.selfTestText != null) vm.selfTestText!,
    ].join(' · ');
    Widget statusBlock() => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: PiStatusDot(color: dotColor, size: 12, pulse: running),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: piText(t, size: 16, weight: FontWeight.w600, color: t.text)),
              const SizedBox(height: 3),
              Text(subtitle, style: piText(t, size: 11.5, color: t.text3)),
              if (svc.lastError.value != null) ...[
                const SizedBox(height: 4),
                Text('错误：${svc.lastError.value}',
                    style: piText(t, size: 11.5, color: t.errText)),
              ],
              if (vm.installMsg.isNotEmpty && !vm.installing) ...[
                const SizedBox(height: 4),
                Text(vm.installMsg,
                    style: piText(t, size: 11.5, color: t.errText)),
              ],
            ]),
          ),
        ]);

    List<Widget> actions({required bool narrow}) {
      if (vm.installing) {
        return [PiGhostButton(label: vm.installMsg, expand: narrow, height: 34, onTap: null)];
      }
      if (ready == false) {
        return [
          PiPrimaryButton(
            label: svc.assetsNeedsUpdate.value ? '重装引擎资产' : '安装引擎资产',
            expand: narrow,
            height: 34,
            icon: Icons.download_outlined,
            onTap: vm.installAssets,
          ),
          SizedBox(width: narrow ? 0 : 8, height: narrow ? 8 : 0),
          PiGhostButton(
            label: '重置引擎资产',
            expand: narrow,
            height: 34,
            onTap: status == EngineStatus.stopped
                ? () => confirmResetEngineAssets(context, vm)
                : null,
          ),
        ];
      }
      final selfTest = PiPrimaryButton(
        label: vm.selfTesting ? '自检中…' : '连通性自检',
        expand: narrow,
        height: 34,
        onTap: vm.selfTesting ? null : () => confirmSelfTest(context, vm),
      );
      final startStop = PiGhostButton(
        label: vm.startStopLabel,
        expand: narrow,
        height: 34,
        onTap: vm.canToggle ? vm.toggleEngine : null,
      );
      final restart = PiGhostButton(
        label: svc.cleanupError.value != null ? '强制复位' : '强制重启',
        expand: narrow,
        height: 34,
        onTap: vm.busy ? null : svc.cleanupError.value != null
            ? vm.forceReset : svc.isBusy ? null : vm.forceRestart,
      );
      if (narrow) {
        // 设计稿手机版（`pipoc_phone_portrait_engine.png`）：**一行三键**
        // （连通性自检实底 / 停止引擎 / 强制重启），不是「自检独占一行 + 下面两键」。
        return [
          Row(children: [
            Expanded(flex: 4, child: selfTest),
            const SizedBox(width: 6),
            Expanded(flex: 3, child: startStop),
            const SizedBox(width: 6),
            Expanded(flex: 3, child: restart),
          ]),
        ];
      }
      return [
        selfTest,
        const SizedBox(width: 8),
        startStop,
        const SizedBox(width: 8),
        restart,
      ];
    }

    return PiCard(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(builder: (ctx, c) {
        // 手机竖屏（360dp）：状态块在上、按钮组整行在下，避免按钮压字。
        final narrow = c.maxWidth < 560;
        if (!narrow) {
          return Row(children: [
            Expanded(child: statusBlock()),
            const SizedBox(width: 10),
            ...actions(narrow: false),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          statusBlock(),
          const SizedBox(height: 12),
          ...actions(narrow: true),
        ]);
      }),
    );
  }

  Widget _metrics(PiTokens t, EngineService svc) {
    Widget cell(String label, String value, String sub) => PiCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: piText(t, size: 11, color: t.text3)),
            const SizedBox(height: 4),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piText(t, size: 15, mono: true, color: t.text)),
            const SizedBox(height: 2),
            Text(sub, style: piText(t, size: 10.5, color: t.text3)),
          ]),
        );
    final cells = [
      cell('pi 版本', vm.piVersion, 'assetVersion ${vm.assetVersion}'),
      cell('Node', '24.22.1', 'arm64-v8a'),
      cell('上下文', vm.ctxPercent == null ? '—' : '${(vm.ctxPercent! * 100).round()}%',
          '当前会话'),
      cell('本会话花费', vm.costText, '与聊天统计条同源'),
    ];
    return LayoutBuilder(builder: (ctx, c) {
      // 设计稿手机版（`pipoc_phone_portrait_engine.png`）：KPI 是**单列纵向** 4 卡
      // （pi版本 / Node / 上下文 / 本会话花费）；2×2 网格与稿不符。
      if (c.maxWidth < 620) {
        // 用户要求（2026-10-08）：**pi版本 + Node 一行，上下文 + 本会话花费 一行**（2×2 等分、满宽）。
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: cells[0]),
              const SizedBox(width: 10),
              Expanded(child: cells[1]),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: cells[2]),
              const SizedBox(width: 10),
              Expanded(child: cells[3]),
            ]),
          ],
        );
      }
      return Row(children: [
        Expanded(child: cells[0]),
        const SizedBox(width: 10),
        Expanded(child: cells[1]),
        const SizedBox(width: 10),
        Expanded(child: cells[2]),
        const SizedBox(width: 10),
        Expanded(child: cells[3]),
      ]);
    });
  }

  Widget _extCard(PiTokens t) {
    final cmds = EngineService.instance.piCommands;
    final bridge = EngineService.instance.extUi;
    int n(String source) => cmds.where((c) => c['source'] == source).length;
    final chips = <Widget>[
      PiBadge(label: '扩展 ×${vm.extensions.length}', fg: t.text2),
      if (n('extension') > 0) PiBadge(label: '扩展命令 ×${n('extension')}', fg: t.text2),
      if (n('skill') > 0) PiBadge(label: '技能 ×${n('skill')}', fg: t.text2),
      if (n('template') > 0) PiBadge(label: '模板 ×${n('template')}', fg: t.text2),
      PiBadge(label: '工具 ×${vm.toolCount}', fg: t.text2),
      // 设计稿（`pipoc_tablet_wide_engine.png`）：「MCP 服务 ×N」是**强调色实底芯片**；
      // 为 0 时不渲染（设计稿只在存在服务时显示）。
      if ((vm.mcpActive ?? 0) > 0 || vm.mcpConfigured > 0)
        PiBadge(
            label: 'MCP 服务 ×${vm.mcpActive ?? vm.mcpConfigured}',
            fg: t.btnText,
            bg: t.accent),
      PiBadge(label: '信任已开启', fg: t.ok),
      if (vm.gitStatus != null) PiBadge(label: vm.gitStatus!, fg: t.text3),
      if (vm.npmStatus != null) PiBadge(label: vm.npmStatus!, fg: t.text3),
    ];
    return PiCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('已加载扩展与技能',
              style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text)),
          const Spacer(),
          PiBadge(label: '信任已开启', fg: t.ok),
        ]),
        const SizedBox(height: 10),
        for (final e in vm.extensions.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Expanded(
                child: Text(e,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t, size: 11.5, mono: true, color: t.text)),
              ),
              PiProgressBar(value: .7, width: 56, height: 10, color: t.ok),
            ]),
          ),
        if (vm.extensions.isEmpty)
          Text('（未配置扩展；在设置「扩展与技能」里添加）',
              style: piText(t, size: 11.5, color: t.text3)),
        // ISSUE-065：扩展的 fire-and-forget 落点回显（v1 `_ExtCommandsCard` 的行为，v2 丢过一次）。
        if (bridge.lastTitle != null ||
            bridge.statusText.isNotEmpty ||
            bridge.widgets.isNotEmpty) ...[
          const SizedBox(height: 9),
          if (bridge.lastTitle != null)
            Text('标题：${bridge.lastTitle}',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: piText(t, size: 11.5, color: t.text3)),
          for (final e in bridge.statusText.entries)
            Text('状态 ${e.key}：${e.value}',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: piText(t, size: 11.5, color: t.text3)),
          for (final w in bridge.widgets.entries)
            for (final line in w.value)
              Text(line,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 11.5, mono: true, color: t.text3)),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: chips),
      ]),
    );
  }

  Widget _keepAliveCard(PiTokens t, EngineService svc) {
    final ok = vm.batteryIgnoring == true;
    Widget row(String k, String v, {Color? vc}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(k, style: piText(t, size: 12, color: t.text2))),
            Flexible(
              child: Text(v,
                  textAlign: TextAlign.right,
                  style: piText(t, size: 11, mono: true, color: vc ?? t.text)),
            ),
          ]),
        );
    return PiCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('保活与自愈',
            style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text)),
        const SizedBox(height: 6),
        row('电池白名单', ok ? '已加入 · 后台存活 ≈30min' : '未加入（可能被系统杀）',
            vc: ok ? t.ok : t.warn),
        row('崩溃自愈策略', '退避 1s / 2s / 4s · 上限 3 次'),
        row('engine_active 标记', '存在 · 重开自动拉起'),
        row('回前台对账', 'get_state + touch status'),
        row('httpIdleTimeoutMs',
            vm.httpIdleTimeoutMs == null ? '—' : '${vm.httpIdleTimeoutMs} · 缓解 compact stall'),
        if (!ok) ...[
          const SizedBox(height: 8),
          PiGhostButton(
            label: '去系统设置允许后台运行',
            height: 32,
            onTap: () => svc.requestIgnoreBatteryOptimizations(),
          ),
        ],
      ]),
    );
  }

  /// 日志行着色（设计 D.2）：时间戳三级灰；ok 绿 / warn amber / error 红。
  TextSpan _logSpan(PiTokens t, String line) {
    // 底色可能是彩色实底（如 07 强调蓝 / 04·16 黄）：文字按 **codeBg 亮度**自适应，
    // 否则深底 + 深字不可读（用户 2026-10-08 报 07「色彩很多地方不对」的连带面）。
    final onDark = t.codeBg.computeLuminance() < 0.5;
    final cMain = onDark ? Colors.white : t.text2;
    final cDim = onDark ? Colors.white70 : t.text3;
    final base = piText(t, size: 10.5, mono: true, height: 1.9, color: cMain);
    final spans = <TextSpan>[];
    var rest = line;
    final ts = RegExp(r'^(\d{2}:\d{2}:\d{2})\s').firstMatch(line);
    if (ts != null) {
      spans.add(TextSpan(
          text: '${ts.group(1)} ', style: base.copyWith(color: cDim)));
      rest = line.substring(ts.end);
    }
    final re = RegExp(r'\b(ok|OK)\b|\b(warn|WARN)\b|\b(error|ERROR|failed|Failed)\b');
    var cursor = 0;
    for (final m in re.allMatches(rest)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: rest.substring(cursor, m.start), style: base));
      }
      final txt = m.group(0)!;
      final isOk = txt.toLowerCase() == 'ok';
      final isWarn = txt.toLowerCase() == 'warn';
      spans.add(TextSpan(
        text: txt,
        style: base.copyWith(
          color: isOk ? t.ok : (isWarn ? t.warn : t.errText),
          fontWeight: FontWeight.w600,
        ),
      ));
      cursor = m.end;
    }
    if (cursor < rest.length) {
      spans.add(TextSpan(text: rest.substring(cursor), style: base));
    }
    return TextSpan(children: spans, style: base);
  }

  Widget _logCard(PiTokens t, EngineService svc) {
    final lines = vm.logLines;
    return PiCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('引擎日志',
              style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text)),
          const Spacer(),
          PiTextAction(
            label: exporting ? '导出中…' : '导出诊断包',
            icon: Icons.bug_report_outlined,
            color: t.accentStrong,
            onTap: exporting ? null : () => _exportDiagnostics(svc),
          ),
        ]),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          constraints: BoxConstraints(maxHeight: vm.logExpanded ? 400 : 132),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: t.codeBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (lines.isEmpty)
                  Text('（暂无日志）',
                      style: piText(t,
                          size: 10.5, mono: true, height: 1.9,
                          color: t.codeBg.computeLuminance() < 0.5
                              ? Colors.white70
                              : t.text3))
                else
                  for (final line in lines)
                    GestureDetector(
                      onLongPress: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await Clipboard.setData(ClipboardData(text: line));
                        messenger.showSnackBar(
                            const SnackBar(content: Text('已复制该行')));
                      },
                      child: Text.rich(_logSpan(t, line)),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        PiTextAction(
          label: vm.logExpanded ? '收起日志' : '展开完整日志（400 行）',
          color: t.text3,
          onTap: () {
            if (vm.logExpanded) {
              vm.collapseLog();
            } else {
              vm.loadFullLog();
            }
          },
        ),
      ]),
    );
  }

  Future<void> _exportDiagnostics(EngineService svc) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => exporting = true);
    try {
      final p = await svc.exportDiagnostics();
      final saved = await WorkspaceManager.instance.saveFileViaSaf(
        sourcePath: p,
        suggestedName: p.split('/').last,
        mime: 'text/plain',
      );
      messenger.showSnackBar(SnackBar(
        content: Text(saved ? '诊断包已保存到你选择的位置' : '已取消保存；诊断包仍在：$p'),
        duration: const Duration(seconds: 5),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导出失败：$e')));
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Widget _workspaceCard(PiTokens t, EngineService svc) {
    final running = svc.status.value == EngineStatus.running;
    Future<void> openPicker() async {
      final messenger = ScaffoldMessenger.of(context);
      final r = await vm.changeWorkspace(context);
      if (r != null && mounted) {
        messenger.showSnackBar(SnackBar(content: Text(r.message)));
      }
    }

    return GestureDetector(
      onTap: openPicker,
      child: PiCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (svc.hasRunBarrier) Text('可停止引擎并切换', style: piText(t, size: 10, color: t.text3)),
        Row(children: [
          Text('工作区',
              style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text)),
          const Spacer(),
          if (vm.sessionCount != null)
            Text('${vm.sessionCount} 个会话在此目录',
                style: piText(t, size: 10.5, color: t.text3)),
        ]),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            // 稿（`*_tablet_wide_engine.png` 工作区卡）该框是**下沉面**：05/06/07/08/16 五套实测
            // ≈ 各自 `paneAlt`（08 逐字节命中 #DBE1EC；原来用 `soft` ⇒ 08 渲染成**粉色** #FDE2E4）。
            // 套级覆盖（15 稿 `#D8E0D0`）；null ⇒ F-24 的 `paneAlt`。
            color: t.spec.workdirBg == null ? t.bgPanel : Color(t.spec.workdirBg!),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(vm.workspaceLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: piText(t, size: 11, mono: true, color: t.text)),
        ),
        const SizedBox(height: 6),
        Text('GUI 与 /cd 共用同一入口；切换不重启引擎（PID 不变、零模型调用）。'
            '${running ? '' : ' 引擎未运行：下次启动使用该目录。'}',
            style: piText(t, size: 10.5, height: 1.6, color: t.text3)),
        if (vm.legacyWorkspace != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: t.warn.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '旧工作区已不可用：${vm.legacyWorkspace}\n'
              '已切换到 App 工作区。请用「更换工作区… → 导入系统目录」重新导入原目录（一次性拷贝）。',
              style: piText(t, size: 10.5, height: 1.55, color: t.text2),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(children: [
          PiGhostButton(
            label: '更换工作区…',
            expand: false,
            height: 32,
            onTap: openPicker,
          ),
        ]),
      ]),
      ),
    );
  }

  Widget _probeCard(PiTokens t) {
    return PiCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('内嵌引擎自检（node 执行链路）',
              style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text)),
          const Spacer(),
          PiGhostButton(
            label: probeRunning ? '运行中…' : '运行',
            expand: false,
            height: 30,
            onTap: probeRunning
                ? null
                : () async {
                    setState(() => probeRunning = true);
                    await probe.run();
                    if (mounted) setState(() => probeRunning = false);
                  },
          ),
        ]),
        const SizedBox(height: 8),
        // 空态**不画实底块**：稿（`*_tablet_portrait.png`；06/07/21 三套逐行采样 = 卡面纯白、
        // 无填充无边框，ink ≈ `text2`）此处只有一行提示文字；只有跑出自检输出时才需要 output 容器。
        // 旧写法无条件用 `codeBg` ⇒ 06/07 等「彩色 codeBg」主题下渲染成一整条蓝块（F-22）。
        if (probe.log.isEmpty)
          Text('点击「运行」在 App 沙盒内测试 node 执行链路。',
              style: piText(t, size: 10.5, mono: true, height: 1.6, color: t.text2))
        else
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 160),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.codeBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SingleChildScrollView(
              child: Text(
                probe.log.join('\n'),
                // 彩色实底（06/07 强调蓝、04/16 黄）⇒ 文字按 codeBg 亮度自适应（与引擎日志同规则）。
                style: piText(t,
                    size: 10.5,
                    mono: true,
                    height: 1.6,
                    color: t.codeBg.computeLuminance() < 0.5 ? Colors.white : t.text2),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _providersEntry(PiTokens t) {
    return PiCard(
      child: Row(children: [
        Icon(Icons.key_outlined, size: 18, color: t.text2),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('供应商凭证', style: piText(t, size: 13, color: t.text)),
            Text('Key 只落 App 私有目录，永不外传、界面永不回显',
                style: piText(t, size: 11, color: t.text3)),
          ]),
        ),
        PiGhostButton(
          label: '前往设置',
          expand: false,
          height: 30,
          onTap: () => requestTab(tabSettings, settingsGroup: 'providers'),
        ),
      ]),
    );
  }
}

class _EnginePaneState extends State<EnginePane> {
  final vm = EngineViewModel();

  @override
  void initState() {
    super.initState();
    vm.attach();
    vm.addListener(_onVm);
    EngineService.instance.commandsVersion.addListener(_onVm);
  }

  void _onVm() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    EngineService.instance.commandsVersion.removeListener(_onVm);
    vm.removeListener(_onVm);
    vm.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final svc = EngineService.instance;
    final status = svc.status.value;
    final running = status == EngineStatus.running;

    // 设计稿（`pipoc_tablet_wide_4pane.png` 右栏「运行时」）：**每行一行写完、值右侧对齐**，
    // 右侧引擎栏窄（≈305dp）时也绝不换行（用户实测反馈：值被折成两行）。
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.5),
          child: Row(children: [
            Text(k, style: piText(t, size: 11.5, color: t.text2)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(v,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 11, mono: true, weight: FontWeight.w600, color: t.text)),
            ),
          ]),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
      children: [
        Row(children: [
          Text('引擎',
              style: piTitle(t,
                  size: 14, weight: FontWeight.w700, color: t.text, applyScale: false)),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => requestTab(tabEngine),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                // 2026-10-10 稿实测（22 套 `*_tablet_wide_4pane.png` 扫徽标）：**19 套 = 该套
                // 强调实底 + 对比字**（04/15 为套内专色、22 = 白底黑字 `#FEFEFE`），而实现用
                // `okSoft` 淡绿 ⇒ 正是「渲染层语义色压过设计稿」同族问题，改走 `brandBg/brandFg`。
                color: running ? t.brandBg : t.bgSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                PiStatusDot(color: running ? t.brandFg : t.text3, size: 7, pulse: running),
                const SizedBox(width: 5),
                Text(
                  switch (status) {
                    EngineStatus.running => '运行中',
                    EngineStatus.starting => '启动中',
                    EngineStatus.stopping => svc.cleanupError.value == null ? '停止中' : '清理超时',
                    EngineStatus.crashed => '异常',
                    EngineStatus.stopped => '已停止',
                  },
                  style: piText(t, size: 11.5, color: running ? t.brandFg : t.text2),
                ),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        PiCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const PiSectionLabel('运行时'),
            const SizedBox(height: 6),
            row('pi 版本', vm.piVersion),
            row('Node', '24.22.1 · arm64'),
            row('资产', 'assetVersion ${vm.assetVersion}'),
            row('保活', vm.batteryIgnoring == true ? '前台服务 · 白名单 ✓' : '前台服务 · 白名单 ✗'),
            row('自愈', '退避 1s/2s/4s ×3'),
          ]),
        ),
        const SizedBox(height: 11),
        PiCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const PiSectionLabel('已加载'),
              const Spacer(),
              // 设计稿（`pipoc_tablet_wide_4pane.png` 右栏）：`信任已开启` 在**卡片标题行右侧**，
              // 不在芯片行里（芯片行只放计数类信息）。
              PiBadge(label: '信任已开启', fg: t.ok, mono: false),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ...(() {
                final cmds = svc.piCommands;
                int n(String source) =>
                    cmds.where((c) => c['source'] == source).length;
                return [
                  // ISSUE-065：这里数的是**扩展命令**条数，旧文案写「扩展 ×N」与
                  // 引擎页的「扩展 ×N（文件数）」同名不同义，四栏下两处并排看着矛盾。
                  if (n('extension') > 0)
                    PiBadge(label: '扩展命令 ×${n('extension')}', fg: t.text2, mono: false),
                  if (n('skill') > 0)
                    PiBadge(label: '技能 ×${n('skill')}', fg: t.text2, mono: false),
                  if (n('template') > 0)
                    PiBadge(label: '模板 ×${n('template')}', fg: t.text2, mono: false),
                ];
              })(),
              PiBadge(label: '工具 ×${vm.toolCount}', fg: t.text2, mono: false),
              // 设计稿（`pipoc_tablet_wide_4pane.png` 右栏「已加载」）：MCP 芯片是**强调色实底**，
              // 其余芯片为浅底描边；MCP 数为 0 时不渲染（设计稿只在存在节点时显示）。
              if ((vm.mcpActive ?? 0) > 0 || vm.mcpConfigured > 0)
                PiBadge(
                    label: 'MCP 节点 ×${vm.mcpActive ?? vm.mcpConfigured}',
                    fg: t.btnText,
                    bg: t.accent,
                    mono: false),
              if (vm.selfTestText != null)
                PiBadge(
                    label: vm.selfTestText!,
                    fg: vm.selfTestText!.contains('✓') ? t.ok : t.text3,
                    mono: false),
            ]),
          ]),
        ),
        const SizedBox(height: 11),
        GestureDetector(
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            final r = await vm.changeWorkspace(context);
            if (r != null && mounted) {
              messenger.showSnackBar(SnackBar(content: Text(r.message)));
            }
          },
          child: PiCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (svc.hasRunBarrier) Text('可停止引擎并切换', style: piText(t, size: 10, color: t.text3)),
              const PiSectionLabel('工作区'),
              const SizedBox(height: 8),
              Text(vm.workspaceLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 11, mono: true, height: 1.6, color: t.text)),
              const SizedBox(height: 6),
              Text('GUI 与 /cd 共用同一入口；点击可更换（不重启引擎，PID 不变）。',
                  style: piText(t, size: 10, height: 1.6, color: t.text3)),
            ]),
          ),
        ),
        const SizedBox(height: 11),
        // 设计稿 §2.1 右列：工作区卡片与底部按钮之间的**风格特色组件** = 该主题的签名 KPI 条
        // （Bento 三模块：RPC 延迟 / APP 内存 / MCP 生态；数据全部真实）。
        PiSignatureStrip(
          facts: (
            piVersion: vm.piVersion,
            assetVersion: vm.assetVersion,
            node: '24.22.1',
            tools: vm.toolCount,
            mcpConfigured: vm.mcpConfigured,
            mcpActive: vm.mcpActive,
            selfTest: vm.selfTestText,
            running: running,
            sessions: vm.sessionCount ?? 0,
            model: vm.piVersion,
            rpcMs: vm.rpcMs,
            rssMb: vm.rssMb,
            agents: 3,
          ),
        ),
        const SizedBox(height: 14),
        if (svc.assetsReady.value == false) ...[
          PiPrimaryButton(
            label: vm.installing ? vm.installMsg : '安装引擎资产',
            icon: Icons.download_outlined,
            onTap: vm.installing ? null : vm.installAssets,
          ),
          const SizedBox(height: 7),
          PiGhostButton(
            label: '重置引擎资产',
            onTap: vm.installing || status != EngineStatus.stopped
                ? null
                : () => confirmResetEngineAssets(context, vm),
          ),
          if (vm.installMsg.contains('失败'))
            Text(vm.installMsg, style: piText(t, size: 11, color: t.errText)),
          const SizedBox(height: 7),
        ],
        if (vm.installMsg.isNotEmpty && !vm.installing && svc.assetsReady.value != false)
          Text(vm.installMsg, style: piText(t, size: 11, color: t.text2)),
        PiPrimaryButton(
          label: vm.selfTesting
              ? '自检中…'
              : (vm.selfTestText == null ? '连通性自检' : '连通性自检（${vm.selfTestText}）'),
          onTap: vm.selfTesting || !running
              ? null
              : () => confirmSelfTest(context, vm),
        ),
        const SizedBox(height: 7),
        PiGhostButton(
          label: '导出 HTML',
          onTap: running ? _exportHtml : null,
        ),
        const SizedBox(height: 7),
        PiGhostButton(label: '诊断包（三层脱敏）', onTap: _exportDiagnostics),
        const SizedBox(height: 7),
        PiGhostButton(
          label: vm.startStopLabel,
          // 稿（`*_tablet_wide_4pane.png` 右栏按钮栈最后一键）在**停止**态是危险色（红字红边）；
          // 引擎页运行卡里的三个键（含强制重启）都是中性色 ⇒ 危险色只挂「停止引擎」。
          danger: running,
          onTap: vm.canToggle ? vm.toggleEngine : null,
        ),
        if (svc.cleanupError.value != null) ...[
          const SizedBox(height: 7),
          PiGhostButton(label: '强制复位', onTap: vm.busy ? null : vm.forceReset),
        ],
        if (svc.foregroundError.value != null || svc.markerError.value != null)
          Text([svc.foregroundError.value, svc.markerError.value].whereType<String>().join(' · ')),
        if (svc.assetsNeedsUpdate.value) ...[
          const SizedBox(height: 10),
          _miniBanner(t, svc),
        ],
      ],
    );
  }

  /// 上架合规（2026-10-20）：导出先写到 App 专属目录，再走系统「另存为」交给用户。
  /// 用户取消时如实说明源文件位置（App 专属目录在文件管理器里不易直达）。
  Future<void> _exportHtml() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final p = await vm.exportHtml();
      final saved = await WorkspaceManager.instance.saveFileViaSaf(
        sourcePath: p,
        suggestedName: p.split('/').last,
        mime: 'text/html',
      );
      messenger.showSnackBar(SnackBar(
          content: Text(saved ? '已保存到你选择的位置' : '已取消保存；文件仍在：$p')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  Future<void> _exportDiagnostics() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final p = await vm.exportDiagnostics();
      final saved = await WorkspaceManager.instance.saveFileViaSaf(
        sourcePath: p,
        suggestedName: p.split('/').last,
        mime: 'text/plain',
      );
      messenger.showSnackBar(SnackBar(
        content: Text(saved ? '诊断包已保存到你选择的位置' : '已取消保存；诊断包仍在：$p'),
        duration: const Duration(seconds: 5),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  Widget _miniBanner(PiTokens t, EngineService svc) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: t.warnSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.warn.withValues(alpha: .5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('引擎资产已过期：停止后可重装。',
            style: piText(t, size: 11, color: t.text)),
        const SizedBox(height: 6),
        PiGhostButton(
          label: vm.installing ? vm.installMsg : '安装/重装资产',
          height: 28,
          onTap: vm.installing ? null : vm.installAssets,
        ),
      ]),
    );
  }
}
