/// 其余三页（连接 / 会话 / 设置）：静态假数据，交互仅演示形态。
library;
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/material.dart';
import 'chat_reducer.dart' show friendlyError;
import 'dir_picker.dart';
import 'engine_service.dart';
import 'engine_setup.dart';
import 'engine_test.dart';
import 'extension_ui.dart';
import 'provider_card.dart';
import 'session_manager.dart';
import 'settings_manager.dart';
import 'widgets.dart';
import 'workspace_manager.dart';

/// P1 引擎页（v2）：引擎启停 + key 录入 + 工作目录。远程配对已随架构变更移除。
class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key});
  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _svc = EngineService.instance;
  bool _installing = false;
  String _installMsg = '';

  // ISSUE-059 #3：引擎卡此前写死"默认模型 deepseek-v4-flash · 思考档位 off"，
  // 与设置页真实默认值（settings.json）漂移。进入页面时读一次真值。
  String _defaultModel = ''; // 空 = 未配置
  String _defaultThinking = 'off';

  @override
  void initState() {
    super.initState();
    _svc.status.addListener(_onStatus);
    _svc.assetsReady.addListener(_onStatus);
    _svc.assetsNeedsUpdate.addListener(_onStatus); // ISSUE-032：版本不一致提示
    _svc.autoRestartCount.addListener(_onStatus); // ISSUE-031：自愈计数
    _svc.refreshAssetsReady(); // ISSUE-022：进入页面即探测资产状态
    _loadDefaults();
  }

  Future<void> _loadDefaults() async {
    try {
      final s = await SettingsManager.instance.readSettings();
      final prov = s['defaultProvider'] as String?;
      final model = s['defaultModel'] as String?;
      final label = (model == null || model.isEmpty)
          ? ''
          : (prov == null || prov.isEmpty ? model : '$prov/$model');
      final level = (s['defaultThinkingLevel'] as String?) ?? 'off';
      if (mounted) setState(() { _defaultModel = label; _defaultThinking = level; });
    } catch (_) {}
  }

  @override
  void dispose() {
    _svc.status.removeListener(_onStatus);
    _svc.assetsReady.removeListener(_onStatus);
    _svc.assetsNeedsUpdate.removeListener(_onStatus);
    _svc.autoRestartCount.removeListener(_onStatus);
    super.dispose();
  }

  void _onStatus() { if (mounted) setState(() {}); }

  /// 引擎页内直接安装资产（ISSUE-022）：把原来埋在页面底部的自检卡动作
  /// 提到主卡片，首启时用户不需要往下翻。
  ///
  /// ISSUE-032：版本不一致时必须 force——extractPi 对"marker 已存在"默认跳过，
  /// 不加 force 的话重装按钮点了等于没点。
  Future<void> _installAssets() async {
    final force = _svc.assetsNeedsUpdate.value;
    setState(() { _installing = true; _installMsg = force ? '重装中…' : '解压中…'; });
    try {
      await EngineSetup.extractPi(
        force: force,
        onProgress: (n) {
          if (mounted) {
            setState(() => _installMsg = n < 0 ? '已安装（跳过）' : '已解压 $n 个文件…');
          }
        },
      );
      await _svc.refreshAssetsReady();
      // shellPath 需要 nativeLibraryDir，资产装好后顺手补齐
      if (mounted) setState(() => _installMsg = '安装完成，可以启动引擎了');
    } catch (e) {
      if (mounted) setState(() => _installMsg = '失败: $e');
    } finally {
      if (mounted) setState(() => _installing = false);
    }
  }

  Future<void> _startEngine() async {
    try {
      await _svc.start();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('启动失败：$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final status = _svc.status.value;
    final ready = _svc.assetsReady.value;
    final needsUpdate = _svc.assetsNeedsUpdate.value; // ISSUE-032
    final busy = status == EngineStatus.running || status == EngineStatus.starting;
    final notReady = ready == false && !busy;
    final statusText = switch (status) {
      EngineStatus.running => '引擎运行中',
      EngineStatus.starting => '启动中…',
      EngineStatus.crashed => '引擎异常',
      // ISSUE-032：版本不一致与"从未安装"是两种状态，文案必须区分——
      // 前者用户已装过，说"首次使用"会让人困惑。
      EngineStatus.stopped =>
        needsUpdate ? '引擎已更新，需重装资产' : (ready == false ? '引擎未就绪' : '引擎已停止'),
    };
    final dotColor = switch (status) {
      EngineStatus.running => const Color(0xFF3FB950),
      EngineStatus.starting => const Color(0xFFE3B341),
      EngineStatus.stopped => ready == false ? p.warn : p.onSurfaceDim,
      EngineStatus.crashed => p.danger,
    };
    // ISSUE-022：资产未装时「启动引擎」置灰，并把「安装引擎资产」摆到同一条线上
    final canStart = ready == true || busy;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // 窄屏（手机 360dp）下这一行放不下状态 + 版本号：用 Wrap，
              // 版本号自动折到下一行，不再被裁到屏幕外。
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 4,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    StatusDot(color: dotColor),
                    const SizedBox(width: 10),
                    Text(statusText, style: TextStyle(fontWeight: FontWeight.w600, color: p.onSurface)),
                  ]),
                  Text('node 26.4.0 · pi 0.87.1（内置）', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
                ],
              ),
              const SizedBox(height: 6),
              Text('完全独立运行：引擎内嵌于本 APK，无需电脑与 Termux。'
                    '默认模型 ${_defaultModel.isEmpty ? '未配置' : _defaultModel} · '
                    '思考档位 $_defaultThinking（可在设置中修改）。',
                  style: TextStyle(fontSize: 12, color: p.onSurfaceDim, height: 1.6)),
              // ISSUE-031：崩溃自愈计数。>0 表示发生过自动恢复，让用户知道刚才发生了什么
              if (_svc.autoRestartCount.value > 0) ...[
                const SizedBox(height: 4),
                Text('引擎已自动重启 ${_svc.autoRestartCount.value} 次（崩溃后自动恢复）。',
                    style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
              ],
              // ISSUE-022 首启引导 / ISSUE-032 升级提示：给出明确下一步，消灭"点了没反应"
              if (notReady) ...[
                const SizedBox(height: 10),
                _WarnNote(
                    // ISSUE-032：版本不一致与"从未安装"是两种状态，文案必须区分。
                    text: needsUpdate
                        ? '本 APK 内嵌的引擎已升级（与已安装资产版本不一致），'
                          '请点下方「重装引擎资产」更新（约 60MB，从 APK 内解压，不联网）。'
                        : '首次使用需先安装引擎资产（约 60MB，从 APK 内解压，不联网）。'),
              ],
              // phase-62 修 2：needsUpdate 此前只在停止态露出（ISSUE-045 把提示条收进
              // notReady 分支）。引擎跑着的时候资产同样可能已过期，但换 APK 不会热更新 ——
              // 必须在运行态就说清"这次跑的是旧资产、重装要停引擎"，否则用户以为已经升过级。
              if (needsUpdate && busy) ...[
                const SizedBox(height: 10),
                const _WarnNote(
                    text: '本 APK 内嵌的引擎已升级：当前运行的是旧资产，'
                        '需停止引擎后「重装引擎资产」，下次启动才生效。'),
              ],
              // ISSUE-045：引擎跑起来后安装提示就过时了，只在停止态显示。
              if (_installMsg.isNotEmpty && !busy) ...[
                const SizedBox(height: 8),
                Text(_installMsg, style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
              ],
              const SizedBox(height: 10),
              // 错误文本单独一行（长错误不再把按钮挤出屏幕）
              if (_svc.lastError.value != null) ...[
                Text('错误：${_svc.lastError.value}', style: TextStyle(fontSize: 11.5, color: p.danger)),
                const SizedBox(height: 8),
              ],
              // 窄屏按钮换行：Wrap 放不下自动折行，不再右侧裁切「启动引擎」。
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (notReady)
                    OutlinedButton.icon(
                      icon: Icon(Icons.download_outlined, size: 18, color: p.accent),
                      label: Text(
                          _installing
                              ? (needsUpdate ? '重装中…' : '安装中…')
                              : (needsUpdate ? '重装引擎资产' : '安装引擎资产'),
                          style: TextStyle(color: p.accent)),
                      onPressed: _installing ? null : _installAssets,
                    ),
                  OutlinedButton(
                    onPressed: !canStart
                        ? null
                        : (busy ? () => _svc.stop() : _startEngine),
                    child: Text(busy ? '停止' : '启动引擎'),
                  ),
                ],
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        const _KeepAliveCard(), // ISSUE-050：ColorOS o-stop 缓解
        const SizedBox(height: 12),
        const ProviderKeyCard(),
        const SizedBox(height: 12),
        const _WorkspaceCard(),
        const _ExtCommandsCard(), // ISSUE-056：加载可见性 + 扩展状态上屏
        const SizedBox(height: 12),
        Text('远程连接电脑上的 pi（原二维码/配对方案）已降级为后续可选迭代；'
              '断线/引擎崩溃会在这里区分「引擎异常 / 模型报错」。',
            style: TextStyle(fontSize: 12, color: p.onSurfaceDim, height: 1.6)),
        const SizedBox(height: 20),
        const _EngineProbeTile(),
      ],
    );
  }
}

/// ISSUE-022/032 + phase-62：引擎资产提示条。首启未装、停止态版本落后、
/// 运行态版本落后三处共用同一种形态（复用前它们是三段一样的 BoxDecoration）。
class _WarnNote extends StatelessWidget {
  const _WarnNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.warn.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(p.radius),
      ),
      child: Row(children: [
        Icon(Icons.info_outline, size: 17, color: p.warn),
        const SizedBox(width: 8),
        Expanded(child: Text(text,
            style: TextStyle(fontSize: 12, color: p.onSurface, height: 1.5))),
      ]),
    );
  }
}

/// ISSUE-050：后台保活卡。
/// 为什么要有这张卡：ColorOS 实测（O3，2026-09-23）App 失去前台约 26 秒即被系统
/// o-stop，前台 Service 不构成豁免；未加电池白名单是主因之一。这里把状态说清楚、
/// 一键拉起系统豁免对话框，并给出 ColorOS 专属指引。
class _KeepAliveCard extends StatefulWidget {
  const _KeepAliveCard();
  @override
  State<_KeepAliveCard> createState() => _KeepAliveCardState();
}

class _KeepAliveCardState extends State<_KeepAliveCard>
    with WidgetsBindingObserver {
  final _svc = EngineService.instance;
  bool? _ignoring; // null = 探测中

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // 从系统设置页回来时刷新状态
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final v = await _svc.isIgnoringBatteryOptimizations();
    if (mounted) setState(() => _ignoring = v);
  }

  Future<void> _request() async {
    // 不立刻刷新：系统对话框盖在 App 上面，等 resumed 回调再刷真实状态。
    await _svc.requestIgnoreBatteryOptimizations();
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final ok = _ignoring == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(ok ? Icons.verified_user_outlined : Icons.warning_amber_rounded,
                size: 18, color: ok ? const Color(0xFF3FB950) : p.warn),
            const SizedBox(width: 8),
            Text('后台保活',
                style: TextStyle(fontWeight: FontWeight.w600, color: p.onSurface)),
          ]),
          const SizedBox(height: 6),
          Text(
            _ignoring == null
                ? '正在检测电池优化状态…'
                : ok
                    ? '已加入电池白名单：切后台后系统不会因省电策略杀掉引擎。'
                    : '未加入电池白名单：ColorOS 实测 App 失去前台约 26 秒就会杀掉引擎'
                        '（2026-09-23 长时间稳定性测试，前台 Service 无效）。',
            style: TextStyle(fontSize: 12, color: p.onSurfaceDim, height: 1.6),
          ),
          if (!ok) ...[
            const SizedBox(height: 8),
            Text(
              'OPPO/一加/realme 还需两步：① 设置 → 电池 → 应用耗电管理 → PiPocket → '
              '允许后台活动；② 最近任务里下拉锁定 PiPocket。',
              style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim, height: 1.6),
            ),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.end, children: [
              OutlinedButton.icon(
                icon: Icon(Icons.battery_saver_outlined, size: 18, color: p.accent),
                label: Text('允许后台运行', style: TextStyle(color: p.accent)),
                onPressed: _ignoring == null ? null : _request,
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// ISSUE-017 闸门C 自检：App 沙盒内 exec jniLibs 的 node（B1 内嵌引擎可行性）。
class _EngineProbeTile extends StatefulWidget {
  const _EngineProbeTile();
  @override
  State<_EngineProbeTile> createState() => _EngineProbeTileState();
}

class _EngineProbeTileState extends State<_EngineProbeTile> {
  final probe = EngineProbe();
  final svc = EngineService.instance;
  bool running = false;
  bool installing = false;
  bool exporting = false;
  bool checking = false;
  String installMsg = '';
  bool? ok;

  Future<void> _run() async {
    setState(() { running = true; ok = null; });
    final result = await probe.run();
    setState(() { running = false; ok = result; });
  }

  Future<void> _install() async {
    setState(() { installing = true; installMsg = '解压中…'; });
    try {
      await EngineSetup.extractPi(onProgress: (n) {
        if (mounted) setState(() => installMsg = n < 0 ? '已安装（跳过）' : '已解压 $n 个文件…');
      });
      if (mounted) setState(() => installMsg = '完成');
    } catch (e) {
      if (mounted) setState(() => installMsg = '失败: $e');
    } finally {
      if (mounted) setState(() => installing = false);
    }
  }

  /// ISSUE-034：一键导出诊断包（引擎日志 + 配置快照，key 已脱敏）。
  /// 用户报障从"连 adb 复现"降为"发一个文件"。
  Future<void> _exportDiagnostics() async {
    setState(() => exporting = true);
    try {
      final path = await svc.exportDiagnostics();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('诊断包已导出（key 已脱敏）：\n$path'),
          duration: const Duration(seconds: 6),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('导出失败：$e')));
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  /// ISSUE-039：一键连通性自检 —— 发一条最小 prompt，断言回复非空。
  /// 判定必须看 message_end 的 content **非空**而不是"没报错"：
  /// pi 失败时 content 是空数组、错误在 errorMessage（phase-19 的教训）。
  /// 会产生一次最小模型调用，所以必须先经用户确认。
  Future<void> _connectivityCheck() async {
    if (!svc.isRunning) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请先启动引擎')));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('连通性自检', style: TextStyle(fontSize: 16)),
        content: const Text(
            '将向当前模型发送一条最小消息（"只回复 OK"），'
            '并等待其回复。\n\n这会产生一次极小额的模型调用（通常不到一分钱）。'
            '消息会留在当前会话里。',
            style: TextStyle(fontSize: 13.5, height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('发送')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() { checking = true; installMsg = '自检中…（等待模型回复）'; });
    final sw = Stopwatch()..start();
    final done = Completer<Map<String, dynamic>>();
    final sub = svc.events.listen((e) {
      if (e['type'] != 'message_end' || done.isCompleted) return;
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] != 'assistant') return;
      final content = m?['content'];
      final text = content is List
          ? content.whereType<Map<dynamic, dynamic>>().map((c) => (c['text'] as String?) ?? '').join()
          : content?.toString() ?? '';
      done.complete({
        'error': m?['errorMessage'] as String?,
        'text': text,
      });
    });
    try {
      await svc.rpc({'type': 'prompt', 'message': '连通性自检：只回复两个字母 OK。'});
      final r = await done.future.timeout(const Duration(seconds: 60),
          onTimeout: () => <String, dynamic>{'error': '60 秒内没有收到回复（超时）', 'text': ''});
      final secs = (sw.elapsedMilliseconds / 1000).toStringAsFixed(1);
      final err = r['error'] as String?;
      final text = (r['text'] as String?) ?? '';
      if (mounted) {
        setState(() {
          installMsg = (err == null && text.isNotEmpty)
              ? '✅ 连通正常（${secs}s）· 模型回复：${text.trim().length > 40 ? '${text.trim().substring(0, 40)}…' : text.trim()}'
              : '❌ ${friendlyError(err ?? '回复为空（content 空数组）').split('\n').first}';
        });
      }
    } catch (e) {
      if (mounted) setState(() => installMsg = '❌ 自检发送失败：$e');
    } finally {
      sub.cancel();
      if (mounted) setState(() => checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('内嵌引擎自检（实验）', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: p.onSurface, fontWeight: FontWeight.w600))),
            if (ok != null) ...[
              const SizedBox(width: 8),
              Icon(ok! ? Icons.check_circle : Icons.cancel, size: 18, color: ok! ? p.ok : p.danger),
            ],
            const SizedBox(width: 8),
            OutlinedButton(onPressed: running ? null : _run, child: Text(running ? '运行中…' : '运行')),
          ]),
          const SizedBox(height: 6),
          // 窄屏下三个按钮换行（原来会被右侧裁掉「连通性自检」）。
          Wrap(spacing: 10, runSpacing: 8, children: [
            OutlinedButton.icon(
              icon: Icon(Icons.download_outlined, size: 18, color: p.accent),
              label: Text(installing ? '安装中…' : '安装引擎资产', style: TextStyle(color: p.accent)),
              onPressed: installing ? null : _install,
            ),
            // ISSUE-028：不需要；ISSUE-034/039：诊断导出 + 连通性自检
            OutlinedButton.icon(
              icon: Icon(Icons.bug_report_outlined, size: 18, color: p.accent),
              label: Text(exporting ? '导出中…' : '导出诊断包', style: TextStyle(color: p.accent)),
              onPressed: exporting ? null : _exportDiagnostics,
            ),
            OutlinedButton.icon(
              icon: Icon(Icons.network_check, size: 18, color: p.accent),
              label: Text(checking ? '自检中…' : '连通性自检', style: TextStyle(color: p.accent)),
              onPressed: checking ? null : _connectivityCheck,
            ),
          ]),
          if (installMsg.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(installMsg, style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
          ],
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 60, maxHeight: 220),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: p.scaffold, borderRadius: BorderRadius.circular(8)),
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              reverse: true,
              // phase-62 修复：嵌套竖向可滚动区会吞外层 ListView 的上拉手势
              // （reverse 恒在底部 → 永远"到头"），手机上引擎页拉到底就卡死。
              // 面板只负责展示尾部日志（完整日志在诊断包），禁手势滚动。
              physics: const NeverScrollableScrollPhysics(),
              child: Text(
                probe.log.isEmpty ? '点击「运行」在 App 沙盒内测试 node 执行链路。\nstdout/stderr 将在此显示。'
                    : probe.log.join('\n'),
                style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, height: 1.5, color: p.onSurface),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// ISSUE-029：工作目录卡片（= pi 的「工作区」）。
///
/// 原实现是硬编码的假 UI：路径写死 `/storage/emulated/0/Documents`，
/// 「更换」只是个不可点的 Text。这里接上真数据与真切换。
///
/// 「工作区」在 pi 里的等价物就是**工作目录**：会话按 cwd 分组存储，
/// 工具的相对路径基准也是它。切换全程**不调模型**（见 ISSUE-029）。
class _WorkspaceCard extends StatefulWidget {
  const _WorkspaceCard();
  @override
  State<_WorkspaceCard> createState() => _WorkspaceCardState();
}

class _WorkspaceCardState extends State<_WorkspaceCard> {
  final _ws = WorkspaceManager.instance;
  final _sess = SessionManager.instance;
  final _svc = EngineService.instance;

  String? _path;
  bool _busy = false;
  bool? _hasAccess;

  @override
  void initState() {
    super.initState();
    _load();
    // ISSUE-045：工作目录文案依赖引擎运行状态，必须订阅 status，
    // 否则 const 复用导致父页 rebuild 时本子树不刷新，文案冻结在启动前。
    _svc.status.addListener(_onStatus);
  }

  void _onStatus() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    _svc.status.removeListener(_onStatus);
    super.dispose();
  }

  Future<void> _load() async {
    final saved = await _ws.currentPath();
    final path = saved ?? await _ws.defaultPath();
    final access = await _ws.hasAllFilesAccess();
    if (!mounted) return;
    setState(() {
      _path = path;
      _hasAccess = access;
      // 引擎未跑时也要把 cwdOverride 设好，否则下次启动会退回私有目录
      _svc.cwdOverride ??= path;
    });
  }

  Future<void> _change() async {
    if (_busy) return;
    // 先把跨 await 要用的东西取出来：await 之后 context 可能已失效
    final messenger = ScaffoldMessenger.of(context);
    final danger = PaletteScope.of(context).danger;
    final picked = await pickDirectory(context, initial: _path);
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    final r = await _sess.enterWorkspace(picked);
    if (!mounted) return;
    if (r.ok) await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(
      content: Text(r.message),
      backgroundColor: r.ok ? null : danger,
      duration: const Duration(seconds: 4),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final running = _svc.status.value == EngineStatus.running;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('工作目录（工作区）', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
            const Spacer(),
            if (_hasAccess == false)
              Text('未开「所有文件访问」', style: TextStyle(fontSize: 11.5, color: p.warn)),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: _change,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                      color: p.scaffold,
                      borderRadius: BorderRadius.circular(p.radius)),
                  child: Text(_path ?? '加载中…',
                      style: TextStyle(fontSize: 14, color: p.onSurface),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_busy)
              const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            else
              TextButton(onPressed: _change, child: const Text('更换')),
          ]),
          const SizedBox(height: 6),
          Text(
            running
                ? '引擎运行中：切换会立即生效（不重启、不调用模型）。'
                : '引擎未运行：下次启动引擎时使用该目录。',
            style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim, height: 1.5),
          ),
          const SizedBox(height: 10),
          const _TrustRow(),
        ]),
      ),
    );
  }
}

class _TrustRow extends StatefulWidget {
  const _TrustRow();
  @override
  State<_TrustRow> createState() => __TrustRowState();
}

class __TrustRowState extends State<_TrustRow> {
  // ISSUE-056 根因修复：此前 on 只是 setState，从不落盘也不传参 —— 引擎侧
  // 永远收不到 --approve，项目级 .pi/extensions 静默不加载（phase-57 本地对照实验证实）。
  // 现在：开 → args 写 --approve；关 → 写 --no-approve；未表态 → 引擎启动时默认注入 --approve。
  bool _on = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    SettingsManager.instance.engineArgs().then((j) {
      final args = (j['args'] as List?)?.map((e) => e.toString()).toList() ?? const [];
      if (mounted) {
        setState(() {
          _on = args.contains('--approve') || !args.contains('--no-approve');
          _loaded = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('信任该项目（--approve）', style: TextStyle(fontSize: 13.5, color: p.onSurface)),
        Text(_loaded ? '加载项目级 .pi 设置与扩展 · 重启引擎后生效'
            : '加载项目级 .pi 设置与扩展',
            style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
      ])),
      Switch(value: _on, onChanged: (v) {
        setState(() { _on = v; });
        SettingsManager.instance.setEngineFlag('--approve', v);
        SettingsManager.instance.setEngineFlag('--no-approve', !v);
      }),
    ]);
  }
}

/// P2 会话列表（ISSUE-012 接线）：真数据（扫 pihome/sessions）＋ 点击切换/新建。
class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});
  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  final _svc = EngineService.instance;
  final _sess = SessionManager.instance;
  List<Map<String, dynamic>>? _sessions;
  // ISSUE-040：搜索框 + 防抖过滤
  final _query = TextEditingController();
  Timer? _debounce;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _load();
    _sess.sessionChanged.addListener(_load);
    _query.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _sess.sessionChanged.removeListener(_load);
    _query.removeListener(_onQueryChanged);
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) _applyFilter(_query.text);
    });
  }

  Future<void> _applyFilter(String q) async {
    final f = q.trim();
    final s = f.isEmpty ? await _sess.listSessions() : await _sess.searchSessions(f);
    if (mounted) setState(() { _filter = f; _sessions = s; });
  }

  Future<void> _load() async {
    final s = await _sess.listSessions();
    if (mounted) setState(() => _sessions = s);
  }

  Future<void> _switch(String path) async {
    if (!_svc.isRunning) {
      _toast('请先在引擎页启动引擎');
      return;
    }
    try {
      await _sess.switchSession(path);
      _toast('已切换会话，去聊天页继续对话');
    } catch (e) {
      _toast('切换失败: $e');
    }
  }

  void _toast(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// 卡片菜单：重命名（切过去 set_session_name 再切回）/ 导出（引擎内当前会话）/ 删除（二次确认）。
  Future<void> _onMenu(String action, Map<String, dynamic> s) async {
    final file = s['file'] as String;
    final id = s['id'] as String;
    switch (action) {
      case 'rename':
        if (!_svc.isRunning) { _toast('重命名需引擎运行（先在引擎页启动）'); return; }
        final ctrl = TextEditingController(text: s['title'] as String);
        final name = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('重命名会话', style: TextStyle(fontSize: 16)),
            content: TextField(controller: ctrl, autofocus: true, maxLength: 40),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
              FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('保存')),
            ],
          ),
        );
        if (name == null || name.isEmpty) return;
        try {
          await _sess.renameSession(file, name, backTo: _sessions!.first['file'] == file ? null : _sessions!.first['file'] as String?);
          await _load();
          _toast('已重命名');
        } catch (e) { _toast('失败: $e'); }
      case 'export':
        if (!_svc.isRunning) { _toast('导出需引擎运行'); return; }
        try {
          if (_sess.currentSessionFile != file) await _sess.switchSession(file);
          final path = await _sess.exportHtml(id);
          _toast('已导出：$path');
        } catch (e) { _toast('失败: $e'); }
      case 'clone':
        if (!_svc.isRunning) { _toast('克隆需引擎运行'); return; }
        try {
          if (_sess.currentSessionFile != file) await _sess.switchSession(file);
          await _sess.cloneSession();
          await _load();
          _toast('已克隆（当前已切到新会话）');
        } catch (e) { _toast('失败: $e'); }
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('删除会话？', style: TextStyle(fontSize: 16)),
            content: Text('将删除文件：${(s['title'] as String).isEmpty ? id : s['title']}\n此操作不可撤销。', style: const TextStyle(fontSize: 13)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('删除'),
              ),
            ],
          ),
        );
        if (ok != true) return;
        try {
          await _sess.deleteSession(file);
          await _load();
          _toast('已删除');
        } catch (e) { _toast('失败: $e'); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
        child: Row(children: [
          Text('会话', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: p.onSurface)),
          const Spacer(),
          TextButton.icon(
            icon: Icon(Icons.add, size: 18, color: p.accent),
            label: Text('新会话', style: TextStyle(color: p.accent)),
            onPressed: () async {
              if (!_svc.isRunning) { _toast('请先在引擎页启动引擎'); return; }
              try {
                await _sess.newSession();
                _toast('已新建会话');
              } catch (e) { _toast('失败: $e'); }
            },
          ),
        ]),
      ),
      // ISSUE-040：会话搜索（标题 / 工作区过滤，防抖 250ms）
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
        child: TextField(
          controller: _query,
          style: TextStyle(color: p.onSurface, fontSize: 13.5),
          decoration: InputDecoration(
            hintText: '搜索会话（标题或工作区路径）',
            hintStyle: TextStyle(color: p.onSurfaceDim, fontSize: 12.5),
            prefixIcon: Icon(Icons.search, size: 19, color: p.onSurfaceDim),
            isDense: true,
            filled: true,
            fillColor: p.surfaceAlt,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
      ),
      Expanded(
        child: _sessions == null
            ? const Center(child: CircularProgressIndicator())
            : _sessions!.isEmpty
                ? Center(
                    child: Text(
                      _filter.isEmpty
                          ? '还没有会话——去聊天页开始第一段对话吧。'
                          : '没有匹配「$_filter」的会话（只搜标题与工作区路径）。',
                      style: TextStyle(color: p.onSurfaceDim, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    itemCount: _sessions!.length,
                    itemBuilder: (context, i) {
                      final s = _sessions![i];
                      final mt = (s['mtime'] as DateTime).toLocal();
                      final when = '${mt.month}-${mt.day.toString().padLeft(2, '0')} ${mt.hour.toString().padLeft(2, '0')}:${mt.minute.toString().padLeft(2, '0')}';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: () => _switch(s['file'] as String),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(
                                  child: Text(s['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.onSurface)),
                                ),
                                // 会话操作菜单（重命名/导出/删除）
                                SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: PopupMenuButton<String>(
                                    padding: EdgeInsets.zero,
                                    icon: Icon(Icons.more_vert, size: 19, color: p.onSurfaceDim),
                                    onSelected: (v) => _onMenu(v, s),
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'rename', height: 42, child: Text('重命名', style: TextStyle(fontSize: 13.5))),
                                      PopupMenuItem(value: 'clone', height: 42, child: Text('克隆', style: TextStyle(fontSize: 13.5))),
                                      PopupMenuItem(value: 'export', height: 42, child: Text('导出 HTML', style: TextStyle(fontSize: 13.5))),
                                      PopupMenuItem(value: 'delete', height: 42, child: Text('删除', style: TextStyle(fontSize: 13.5, color: Color(0xFFB3261E)))),
                                    ],
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 5),
                              Row(children: [
                                // ISSUE-040：搜索态显示工作区短名（跨工作区辨认）
                                if (_filter.isNotEmpty)
                                  Flexible(
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Text(SessionManager.shortCwd(s['cwd'] as String),
                                          maxLines: 1, overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 11, color: p.onSurfaceDim)),
                                    ),
                                  ),
                                Text(when, style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
                              ]),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    ]);
  }
}

/// ISSUE-056（D14 + C 呈现）：扩展与命令可见性卡。
/// 存在理由：phase-57 实测"扩展没加载"是完全静默的 —— 用户 push 文件后毫无反馈。
/// 本卡把 get_commands 的加载结果 + extension_ui 的 fire-and-forget 状态
/// （setStatus/setWidget/setTitle）统一上屏；数据不花钱，零模型调用。
class _ExtCommandsCard extends StatefulWidget {
  const _ExtCommandsCard();
  @override
  State<_ExtCommandsCard> createState() => _ExtCommandsCardState();
}

class _ExtCommandsCardState extends State<_ExtCommandsCard> {
  final _svc = EngineService.instance;
  StreamSubscription<ExtUiRequest>? _sub;
  bool _trustChecking = false; // phase-62 修 1：挂载补查 + 版本监听可能同帧触发

  @override
  void initState() {
    super.initState();
    _sub = _svc.extensionUi.listen((_) {
      if (mounted) setState(() {}); // setStatus/setWidget/setTitle 到达即刷新
    });
    // ISSUE-059 #4：引擎停止/重启时桥里的落点状态被清空，但清空本身不发流事件，
    // 本卡又是 const 子树（父页 rebuild 不会重建它）—— 监听 status 才会重绘。
    _svc.status.addListener(_onStatus);
    // ISSUE-056（D15）：首次检测到扩展时一次性信任确认（扩展与 pi 同权限）。
    _svc.commandsVersion.addListener(_maybeTrustPrompt);
    // phase-62 修 1：本卡在引擎页 ListView 折叠线以下时根本不 mounted，监听也就没注册；
    // 若 refreshCommands 恰好早于卡片挂载，那一轮的版本变化就没人接 → 弹窗错过一次。
    // 挂载后按**当前**状态主动补查一次，弹窗不再依赖"变更发生时恰好在线"。
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTrustPrompt());
  }

  void _onStatus() {
    if (mounted) setState(() {});
  }

  Future<void> _maybeTrustPrompt() async {
    if (_trustChecking) return; // 监听与挂载补查可能同帧触发，别弹两次
    _trustChecking = true;
    try {
      final exts = {
        for (final c in _svc.piCommands)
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
          title: const Text('检测到项目扩展', style: TextStyle(fontSize: 15.5)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in exts)
              Text(e, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            const Text('扩展与 pi 同权限：可读工具调用、文件与 App 内 API Key。'
                '如非本人放置，请禁用扩展发现。',
                style: TextStyle(fontSize: 12.5, height: 1.5)),
          ]),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(bc);
                await SettingsManager.instance
                    .setEngineFlag('--no-extensions', true);
              },
              child: const Text('禁用扩展发现'),
            ),
            FilledButton(onPressed: () => Navigator.pop(bc), child: const Text('是我放的，继续')),
          ],
        ),
      );
    } finally {
      _trustChecking = false;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _svc.status.removeListener(_onStatus); // ISSUE-059 #4
    _svc.commandsVersion.removeListener(_maybeTrustPrompt);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return ValueListenableBuilder(
      valueListenable: _svc.commandsVersion,
      builder: (context, _, _) {
        final cmds = _svc.piCommands;
        final extPaths = {
          for (final c in cmds)
            if (c['source'] == 'extension')
              ((c['sourceInfo'] as Map?)?['path'] as String? ?? '?')
        };
        final bridge = _svc.extUi;
        final running = _svc.isRunning;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(
                    running
                        ? '扩展 ${extPaths.length} 个 · 命令 ${cmds.length} 条'
                        : '扩展与命令（引擎启动后自动统计）',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.onSurface),
                  ),
                ),
                if (running)
                  TextButton(onPressed: _svc.refreshCommands, child: const Text('刷新')),
              ]),
              if (running && cmds.isEmpty)
                Text('尚未拉到命令表：点「刷新」，或看上方错误行。',
                    style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
              for (final c in cmds.where((c) => c['source'] == 'extension'))
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('• /${c['name']}  ← ${(c['sourceInfo'] as Map?)?['path'] ?? c['sourceInfo']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
                ),
              if (bridge.statusText.isNotEmpty || bridge.widgets.isNotEmpty || bridge.lastTitle != null)
                const SizedBox(height: 8),
              if (bridge.lastTitle != null)
                Text('标题：${bridge.lastTitle}', style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
              for (final e in bridge.statusText.entries)
                Text('状态 ${e.key}：${e.value}', style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
              for (final w in bridge.widgets.entries)
                for (final line in w.value)
                  Text(line, style: TextStyle(fontSize: 11.5, fontFamily: 'monospace', color: p.onSurfaceDim)),
            ]),
          ),
        );
      },
    );
  }
}
