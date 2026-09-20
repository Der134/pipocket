/// 其余三页（连接 / 会话 / 设置）：静态假数据，交互仅演示形态。
library;
import 'package:flutter/material.dart';
import 'engine_service.dart';
import 'engine_setup.dart';
import 'engine_test.dart';
import 'session_manager.dart';
import 'settings_manager.dart';
import 'theme.dart';
import 'widgets.dart';

/// P1 引擎页（v2）：引擎启停 + key 录入 + 工作目录。远程配对已随架构变更移除。
class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key});
  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _svc = EngineService.instance;
  final _settings = SettingsManager.instance;
  final _keyCtrl = TextEditingController();
  List<String> _providers = const [];

  @override
  void initState() {
    super.initState();
    _svc.status.addListener(_onStatus);
    _loadAuth();
  }

  @override
  void dispose() {
    _svc.status.removeListener(_onStatus);
    _keyCtrl.dispose();
    super.dispose();
  }

  void _onStatus() { if (mounted) setState(() {}); }

  Future<void> _loadAuth() async {
    final p = await _settings.authProviders();
    if (mounted) setState(() => _providers = p);
  }

  Future<void> _saveKey() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) return;
    await _settings.saveApiKey(key);
    _keyCtrl.clear();
    await _loadAuth();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Key 已保存到本机私有目录')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final status = _svc.status.value;
    final statusText = switch (status) {
      EngineStatus.running => '引擎运行中',
      EngineStatus.starting => '启动中…',
      EngineStatus.crashed => '引擎异常',
      EngineStatus.stopped => '引擎已停止',
    };
    final dotColor = switch (status) {
      EngineStatus.running => const Color(0xFF3FB950),
      EngineStatus.starting => const Color(0xFFE3B341),
      EngineStatus.stopped => p.onSurfaceDim,
      EngineStatus.crashed => p.danger,
    };
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                StatusDot(color: dotColor),
                const SizedBox(width: 10),
                Text(statusText, style: TextStyle(fontWeight: FontWeight.w600, color: p.onSurface)),
                const Spacer(),
                Text('node 26.4.0 · pi 0.85.1（内置）', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
              ]),
              const SizedBox(height: 6),
              Text('完全独立运行：引擎内嵌于本 APK，无需电脑与 Termux。'
                    '默认模型 deepseek-v4-flash · 思考档位 off（随资产下发，可在设置中修改）。',
                  style: TextStyle(fontSize: 12, color: p.onSurfaceDim, height: 1.6)),
              const SizedBox(height: 10),
              Row(children: [
                if (_svc.lastError.value != null)
                  Expanded(child: Text('错误：${_svc.lastError.value}', style: TextStyle(fontSize: 11.5, color: p.danger))),
                const Spacer(),
                OutlinedButton(
                  onPressed: status == EngineStatus.running || status == EngineStatus.starting
                      ? () => _svc.stop()
                      : () => _svc.start(),
                  child: Text(status == EngineStatus.running || status == EngineStatus.starting ? '停止' : '启动引擎'),
                ),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('API Key（一次性录入）', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _keyCtrl,
                    obscureText: true,
                    style: TextStyle(fontSize: 14, color: p.onSurface),
                    decoration: InputDecoration(
                      hintText: '粘贴 DeepSeek API Key（sk-…）',
                      hintStyle: TextStyle(fontSize: 12.5, color: p.onSurfaceDim),
                      filled: true,
                      fillColor: p.scaffold,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(p.radius), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: _saveKey, child: const Text('保存')),
              ]),
              const SizedBox(height: 10),
              Text('凭证状态：${_providers.isEmpty ? "未配置" : _providers.map((e) => "$e ✅ 已配置").join("，")}。'
                    'Key 保存在本机 App 私有目录（auth.json），任何界面与日志都不会显示完整 Key。',
                  style: TextStyle(fontSize: 12, color: p.onSurfaceDim, height: 1.6)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('工作目录', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: p.scaffold, borderRadius: BorderRadius.circular(p.radius)),
                    child: Text('/storage/emulated/0/Documents', style: TextStyle(fontSize: 14, color: p.onSurface)),
                  ),
                ),
                const SizedBox(width: 8),
                Text('更换', style: TextStyle(fontSize: 12, color: p.accent)),
              ]),
              const SizedBox(height: 10),
              const _TrustRow(),
            ]),
          ),
        ),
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

/// ISSUE-017 闸门C 自检：App 沙盒内 exec jniLibs 的 node（B1 内嵌引擎可行性）。
class _EngineProbeTile extends StatefulWidget {
  const _EngineProbeTile();
  @override
  State<_EngineProbeTile> createState() => _EngineProbeTileState();
}

class _EngineProbeTileState extends State<_EngineProbeTile> {
  final probe = EngineProbe();
  bool running = false;
  bool installing = false;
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

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('内嵌引擎自检（实验）', style: TextStyle(fontSize: 13.5, color: p.onSurface, fontWeight: FontWeight.w600)),
            const Spacer(),
            if (ok != null)
              Icon(ok! ? Icons.check_circle : Icons.cancel, size: 18, color: ok! ? p.ok : p.danger),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: running ? null : _run, child: Text(running ? '运行中…' : '运行')),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            OutlinedButton.icon(
              icon: Icon(Icons.download_outlined, size: 18, color: p.accent),
              label: Text(installing ? '安装中…' : '安装引擎资产', style: TextStyle(color: p.accent)),
              onPressed: installing ? null : _install,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(installMsg, style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim))),
          ]),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 60, maxHeight: 220),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: p.scaffold, borderRadius: BorderRadius.circular(8)),
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              reverse: true,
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

class _TrustRow extends StatefulWidget {
  const _TrustRow();
  @override
  State<_TrustRow> createState() => __TrustRowState();
}

class __TrustRowState extends State<_TrustRow> {
  bool on = true;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('信任该项目（--approve）', style: TextStyle(fontSize: 13.5, color: p.onSurface)),
        Text('加载项目级 .pi 设置与扩展', style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
      ])),
      Switch(value: on, onChanged: (v) => setState(() => on = v)),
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

  @override
  void initState() {
    super.initState();
    _load();
    _sess.sessionChanged.addListener(_load);
  }

  @override
  void dispose() {
    _sess.sessionChanged.removeListener(_load);
    super.dispose();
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
      Expanded(
        child: _sessions == null
            ? const Center(child: CircularProgressIndicator())
            : _sessions!.isEmpty
                ? Center(child: Text('还没有会话——去聊天页开始第一段对话吧。', style: TextStyle(color: p.onSurfaceDim, fontSize: 13)))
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
                                      PopupMenuItem(value: 'export', height: 42, child: Text('导出 HTML', style: TextStyle(fontSize: 13.5))),
                                      PopupMenuItem(value: 'delete', height: 42, child: Text('删除', style: TextStyle(fontSize: 13.5, color: Color(0xFFB3261E)))),
                                    ],
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 5),
                              Text(when,
                                  style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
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

/// P4 设置页：模型/思考/8 工具开关/压缩/扩展/关于。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _settings = SettingsManager.instance;
  Map<String, bool> _tools = {};
  bool autoCompact = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  /// 从 settings.json 加载真实工具状态和压缩开关（替代旧的 fakeTools 假数据）
  Future<void> _loadAll() async {
    final tools = await _settings.toolStates();
    final s = await _settings.readSettings();
    final comp = s['compaction'] as Map<String, dynamic>?;
    if (mounted) {
      setState(() {
        _tools = tools;
        autoCompact = comp?['enabled'] as bool? ?? true;
        _loading = false;
      });
    }
  }

  Future<void> _loadTools() async {
    final tools = await _settings.toolStates();
    if (mounted) setState(() => _tools = tools);
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        _group(context, '模型与思考', [
          Row(children: [
            Text('默认模型 / 思考档位', style: TextStyle(color: p.onSurface, fontSize: 14)),
            const Spacer(),
            Text('聊天页顶部 chips 实时切换', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
          ]),
        ]),
        _group(context, '内置工具（defaultTools · 重启引擎后生效）', [
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
            )
          else
            GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 3.4,
            mainAxisSpacing: 4,
            crossAxisSpacing: 28,
            children: [
              for (final e in _tools.entries)
                Row(children: [
                  Text(e.key, style: TextStyle(fontSize: 13.5, color: p.onSurface)),
                  const Spacer(),
                  Switch(
                    value: e.value,
                    onChanged: (v) async {
                      await _settings.setToolEnabled(e.key, v);
                      await _loadTools();
                    },
                  ),
                ]),
            ],
          ),
          const SizedBox(height: 4),
          Text('关闭中的工具下次启动引擎时不再注册；正在运行的引擎不受影响。',
              style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
        ]),
        _group(context, '会话与压缩', [
          Row(children: [
            Text('自动压缩（compaction.enabled）', style: TextStyle(color: p.onSurface, fontSize: 14)),
            const Spacer(),
            Switch(
              value: autoCompact,
              onChanged: (v) async {
                await _settings.setAutoCompaction(v); // 实时生效 + 持久化
                setState(() => autoCompact = v);
              },
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Text('手动压缩', style: TextStyle(color: p.onSurface, fontSize: 14)),
            const Spacer(),
            Text('聊天页内发起（当前会话）', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
          ]),
        ]),
        _group(context, '外观（A2 已锁定 C 风格 Material You）', [
          Row(children: [
            Text('主题颜色', style: TextStyle(color: p.onSurface, fontSize: 14)),
            const Spacer(),
            TextButton.icon(
              icon: Icon(Icons.palette_outlined, size: 18, color: p.accent),
              label: Text('选取颜色', style: TextStyle(color: p.accent)),
              onPressed: () => _pickTheme(context),
            ),
          ]),
        ]),
        Card(
          color: p.surfaceAlt,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text('关于：基于 MIT 开源项目 pi 构建，非官方客户端 · pi 0.85.1 · 桥接 v0.1 · 检查更新',
                style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
          ),
        ),
      ],
    );
  }

  Widget _group(BuildContext context, String title, List<Widget> children) {
    final p = PaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(title, style: TextStyle(fontSize: 12.5, letterSpacing: 1, color: p.accent)),
        ),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: children))),
      ]),
    );
  }

  /// 主题颜色选择（用户拍板的 6 项）：前 3 项调亮度，后 3 项调种子色。
  /// 卡顿修复：先让底部弹层播完关闭动画，再全量切换主题，避免同一帧内双重重建。
  void _applyThemeAfterPop(BuildContext ctx, ThemeConfig next) {
    Navigator.of(ctx).pop();
    Future<void>.delayed(const Duration(milliseconds: 280), () {
      themeNotifier.value = next;
      themeNotifier.value.save();
    });
  }

  void _pickTheme(BuildContext context) {
    final cfg = themeNotifier.value;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('选取颜色')),
          for (final mode in BrightnessMode.values)
            ListTile(
              leading: const Icon(Icons.brightness_6_outlined),
              title: Text(switch (mode) {
                BrightnessMode.light => '浅色',
                BrightnessMode.dark => '深色',
                BrightnessMode.system => '跟随系统',
              }),
              trailing: cfg.mode == mode ? const Icon(Icons.check) : null,
              onTap: () => _applyThemeAfterPop(ctx, ThemeConfig(mode, cfg.seed)),
            ),
          for (final entry in ThemeSeed.named.entries)
            ListTile(
              leading: Container(width: 22, height: 22, decoration: BoxDecoration(color: entry.value, shape: BoxShape.circle)),
              title: Text(entry.key),
              trailing: cfg.seed == entry.value ? const Icon(Icons.check) : null,
              onTap: () => _applyThemeAfterPop(ctx, ThemeConfig(cfg.mode, entry.value)),
            ),
        ]),
      ),
    );
  }
}
