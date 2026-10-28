// ISSUE-080（MCP 管理 UI）— 设置页「MCP 协议生态」组的落地页。
// ISSUE-082（F2）— 「工具暴露管理」：卡片上的「暴露策略」行可点 ⇒ 抽屉里改服务器级 4 级 exposure +
// 工具级 toolExposure 覆盖；保存**直写 `<pihome>/mcp.json`**（归口 SettingsManager）+ 重启引擎生效。
// 为什么不像新增那样走 `pi mcp`：CLI 没有 `--tool-exposure`，且 `mcp add` 同名会整体替换条目（丢配置），
// 见 `mcp_config.dart` 顶部与 `pipocket/issues/ISSUE-082.md` §1/§5。
//
// 三页对齐设计稿 `renders/*_phone_portrait_mcp_{hub,drawer,oauth}.png`：
//   hub    = 服务器卡片（名称 / 命令或 URL / 暴露策略 / 连接状态徽标）+ 右上「＋ 添加 Server」
//   drawer = 底部抽屉表单（服务器标识 / 执行命令 / 命令行参数 / 工具暴露等级）+「保存并重启引擎生效」
//   oauth  = 设备授权弹窗（大号验证码 + 复制验证码 + 打开浏览器）
//
// 范围（用户 2026-10-08 拍板）：新增/删除 stdio 与 HTTP、暴露模式、OAuth「复制 + 打开浏览器」、
// 项目级 `.pi/mcp.json` **只读**（收进「诊断信息」折叠区）、变更后重启引擎生效。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../mcp_config.dart';
import '../mcp_manager.dart';
import '../settings_manager.dart';
import '../theme.dart';
import 'primitives.dart';

class McpPage extends StatefulWidget {
  const McpPage({super.key});

  @override
  State<McpPage> createState() => _McpPageState();
}

class _McpPageState extends State<McpPage> {
  bool _busy = false;
  List<McpServer> _servers = const <McpServer>[];
  String _log = '';
  ({String path, String? text})? _project;

  /// 全局 `pihome/mcp.json` 的配置视图（exposure/toolExposure 的**权威值**——
  /// `pi mcp list --json` 不回显用户配置的 toolExposure，见 mcp_config.dart 注释）。
  Map<String, McpFileEntry> _global = const <String, McpFileEntry>{};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _busy = true);
    try {
      final r = await McpManager.list();
      final entries = await SettingsManager.instance.mcpEntries();
      final p = await McpManager.projectConfig();
      if (!mounted) return;
      setState(() {
        _servers = r.servers;
        _global = entries;
        _log = r.result.output.trim();
        _project = p;
      });
    } catch (e) {
      if (mounted) setState(() => _log = '读取失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 设计稿 drawer：保存后**重启引擎生效**。
  Future<void> _add({required bool http}) async {
    final spec = await showModalBottomSheet<_AddSpec>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddDrawer(http: http),
    );
    if (spec == null) return;
    setState(() => _busy = true);
    try {
      final r = await McpManager.add(
        name: spec.name,
        url: http ? spec.target : null,
        command: http ? null : spec.target,
        args: http ? const [] : spec.args,
        exposure: spec.exposure,
      );
      if (!mounted) return;
      if (r.code != 0) {
        _snack('保存失败（退出码 ${r.code}）：${r.output.trim().split('\n').last}');
        await _reload();
        return;
      }
      _snack('已保存：${spec.name}，正在重启引擎…');
      await McpManager.restartEngine();
      await _reload();
      if (mounted) _snack('已保存并重启引擎：${spec.name}');
    } catch (e) {
      if (mounted) _snack('保存失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// ISSUE-082（F2）：改**既有**服务器的暴露策略 —— 直写 `<pihome>/mcp.json` + 重启引擎生效。
  ///
  /// 不走 `pi mcp add`：同名会整体替换条目 ⇒ 丢 url/command/args/env/headers（ISSUE-082 §1）。
  Future<void> _editExposure(McpServer s) async {
    final entry = _global[s.name];
    final writable = s.scope == 'global' && s.overridePath == null && entry != null;
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ExposureSheet(
        server: s.name,
        entry: entry ??
            const McpFileEntry(
                exposure: 'codemode', toolExposure: <String, String>{}, isOverride: false),
        writable: writable,
        reason: writable
            ? null
            : (s.overridePath != null
                ? '该项目级 .pi/mcp.json 覆盖了暴露策略 ⇒ 项目文件只读，这里只展示生效值。'
                : (s.scope != 'global'
                    ? '项目级服务器（.pi/mcp.json）⇒ 首版项目文件只读。'
                    : '全局 mcp.json 里没有该条目（读取失败或配置在别处）⇒ 只展示，不改写。')),
      ),
    );
    if (changed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      _snack('已保存暴露策略，正在重启引擎…');
      await McpManager.restartEngine();
      await _reload();
      if (mounted) _snack('已保存并重启引擎：${s.name}');
    } catch (e) {
      if (mounted) _snack('保存失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(McpServer s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除 MCP 服务器「${s.name}」？'),
        content: const Text('从 mcp.json 中移除该服务器。已存 OAuth 凭证请另行「退出登录」。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final r = await McpManager.remove(s.name);
      if (!mounted) return;
      _snack(r.code == 0 ? '已删除：${s.name}（重启引擎生效）' : '删除失败（退出码 ${r.code}）');
      await _reload();
    } catch (e) {
      if (mounted) _snack('删除失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 设计稿 oauth：设备授权弹窗（验证码/链接 + 复制 + 打开浏览器）。
  Future<void> _login(McpServer s) async {
    setState(() => _busy = true);
    try {
      final r = await McpManager.login(s.name);
      final code = extractDeviceCode(r.output);
      final url = extractLoginUrl(r.output);
      if (!mounted) return;
      setState(() => _log = r.output.trim());
      await showDialog<void>(
        context: context,
        builder: (ctx) => _OAuthDialog(
          server: s.name,
          code: code,
          url: url,
          raw: r.output.trim(),
        ),
      );
      if (mounted) await _reload();
    } catch (e) {
      if (mounted) _snack('登录失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout(McpServer s) async {
    setState(() => _busy = true);
    try {
      final r = await McpManager.logout(s.name);
      if (!mounted) return;
      _snack(r.code == 0 ? '已清除 ${s.name} 的 OAuth 凭证' : '退出登录失败（退出码 ${r.code}）');
      setState(() => _log = r.output.trim());
    } catch (e) {
      if (mounted) _snack('退出登录失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 4)));

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('MCP 服务器管理'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _busy ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
          PopupMenuButton<bool>(
            tooltip: '添加 Server',
            enabled: !_busy,
            onSelected: (http) => _add(http: http),
            itemBuilder: (_) => const [
              PopupMenuItem(value: false, child: Text('添加 stdio Server')),
              PopupMenuItem(value: true, child: Text('添加 HTTP Server')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add, size: 16, color: t.accent),
                const SizedBox(width: 5),
                Text('添加 Server',
                    style: piText(t, size: 13, weight: FontWeight.w700, color: t.accent)),
              ]),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (_servers.isEmpty)
            _card(t, Text('未配置 MCP 服务器。点击右上「＋ 添加 Server」新增（stdio 或 HTTP）。',
                style: piText(t, size: 13, color: t.text2, height: 1.5)))
          else
            ..._servers.map((s) => _serverCard(t, s)),
          const SizedBox(height: 6),
          _diagnostics(t),
        ],
      ),
    );
  }

  Widget _card(PiTokens t, Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: t.bgRaised,
          borderRadius: BorderRadius.circular(t.cardRadius),
          border: Border.all(color: t.border),
          boxShadow: t.shadow,
        ),
        child: child,
      );

  /// hub 卡片：名称 / 命令或 URL / 暴露策略 / 状态徽标（设计稿逐项对齐）。
  Widget _serverCard(PiTokens t, McpServer s) {
    final stateOk = s.isOk;
    return _card(
      t,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(s.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piTitle(t, size: 15, weight: FontWeight.w700, applyScale: false)),
            ),
            if (s.isHttp) ...[
              PiBadge(label: 'http', fg: t.accent, bg: t.accentSoft, mono: false),
              const SizedBox(width: 6),
            ],
            if (s.resources) ...[
              PiBadge(label: 'resources', fg: t.text2, bg: t.bgSoft, mono: false),
              const SizedBox(width: 6),
            ],
            PiBadge(
              label: stateOk ? '已连接' : (s.error == null ? '未连接' : '连接失败'),
              fg: stateOk ? t.ok : t.errText,
              bg: stateOk ? t.okSoft : t.errBg,
              mono: false,
            ),
          ]),
          const SizedBox(height: 7),
          Text(s.isHttp ? 'URL: ${s.transport}' : '命令: ${s.transport}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: piText(t, size: 12, mono: true, color: t.text2, height: 1.45)),
          const SizedBox(height: 4),
          _exposureRow(t, s),
          if (s.error != null) ...[
            const SizedBox(height: 6),
            Text(s.error!, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: piText(t, size: 11.5, color: t.errText, height: 1.4)),
          ],
          const SizedBox(height: 6),
          Row(children: [
            if (s.isHttp)
              TextButton(
                  onPressed: _busy ? null : () => _login(s), child: const Text('登录 OAuth')),
            if (s.isHttp)
              TextButton(
                  onPressed: _busy ? null : () => _logout(s), child: const Text('退出登录')),
            const Spacer(),
            TextButton(
              onPressed: _busy ? null : () => _remove(s),
              child: Text('删除', style: TextStyle(color: t.errText)),
            ),
          ]),
        ],
      ),
    );
  }

  /// 暴露策略行（ISSUE-082）：值取**配置文件**（`pi mcp list --json` 不回显用户配置的
  /// toolExposure ⇒ 文件才是权威；读不到时才退回 CLI 值）；点击打开编辑抽屉。
  Widget _exposureRow(PiTokens t, McpServer s) {
    final entry = _global[s.name];
    final exposure = entry?.exposure ?? s.exposure;
    final overrides = entry?.overrideCount ?? 0;
    final sub = <String>[
      if (exposure == 'hidden') '不暴露 = 停用',
      if (overrides > 0) '工具级覆盖 ×$overrides',
      if (s.tools.isNotEmpty) '运行态工具 ×${s.tools.length}',
    ];
    return InkWell(
      onTap: _busy ? null : () => _editExposure(s),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(
            child: Text(
              '暴露策略: $exposure${sub.isEmpty ? '' : ' · ${sub.join(' · ')}'}',
              style: piText(t, size: 12, color: t.text2),
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: t.text3),
        ]),
      ),
    );
  }

  /// 项目级只读 + CLI 原文（设计稿 hub 不含这两块 ⇒ 收进折叠区，不干扰主视图）。
  Widget _diagnostics(PiTokens t) {
    final p = _project;
    final names = p?.text == null ? const <String>[] : mcpConfigNames(p!.text!);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text('诊断信息（项目级配置 · CLI 原文）',
            style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.text2)),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              p == null || p.text == null
                  ? '项目级：未找到 ${p?.path ?? '.pi/mcp.json'}（需文件存在且项目被信任）。'
                  : '项目级 ${p.path} · ${names.length} 个服务器（只读）',
              style: piText(t, size: 11.5, color: t.text3),
            ),
          ),
          if (p?.text != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: t.codeBg,
                borderRadius: BorderRadius.circular(t.codeRadius),
                border: Border.all(color: t.border),
              ),
              child: SelectableText(p!.text!,
                  style: piText(t,
                      size: 11,
                      mono: true,
                      // codeBg 可能是彩色实底（06 强调蓝 / 04·16 黄）⇒ 按亮度自适应
                      color: t.codeBg.computeLuminance() < 0.5 ? Colors.white : t.text2,
                      height: 1.4)),
            ),
          ],
          if (_log.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: t.codeBg,
                borderRadius: BorderRadius.circular(t.codeRadius),
                border: Border.all(color: t.border),
              ),
              child: SelectableText(_log,
                  style: piText(t,
                      size: 11,
                      mono: true,
                      color: t.codeBg.computeLuminance() < 0.5 ? Colors.white : t.text2,
                      height: 1.4)),
            ),
          ],
        ],
      ),
    );
  }
}

/// 新增抽屉的返回值。
typedef _AddSpec = ({String name, String target, List<String> args, String exposure});

/// ISSUE-082（F2）：暴露策略抽屉 —— 服务器级 4 级 `exposure` + 工具级 `toolExposure` 覆盖（增/改/删）。
///
/// 保存 = 依次调用 `SettingsManager.setMcpExposure` / `setMcpToolExposure`（每次「读 → 改 → 写」整份
/// `mcp.json`）；保存成功后 pop(true)，由页面负责重启引擎并重载。
class _ExposureSheet extends StatefulWidget {
  const _ExposureSheet({
    required this.server,
    required this.entry,
    required this.writable,
    this.reason,
  });

  final String server;
  final McpFileEntry entry;
  final bool writable;
  final String? reason;

  @override
  State<_ExposureSheet> createState() => _ExposureSheetState();
}

class _ExposureSheetState extends State<_ExposureSheet> {
  late String _exposure = widget.entry.exposure;
  late final Map<String, String> _overrides =
      Map<String, String>.from(widget.entry.toolExposure);
  bool _saving = false;
  String? _err;

  bool get _dirty {
    if (_exposure != widget.entry.exposure) return true;
    if (_overrides.length != widget.entry.toolExposure.length) return true;
    for (final e in _overrides.entries) {
      if (widget.entry.toolExposure[e.key] != e.value) return true;
    }
    return false;
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _err = null;
    });
    try {
      final sm = SettingsManager.instance;
      if (_exposure != widget.entry.exposure) {
        await sm.setMcpExposure(widget.server, _exposure);
      }
      // 先删（原文有、现在没有），再写（新增或改值）——每次调用都重读整份文件，顺序无关。
      for (final k in widget.entry.toolExposure.keys) {
        if (!_overrides.containsKey(k)) {
          await sm.setMcpToolExposure(widget.server, k, null);
        }
      }
      for (final e in _overrides.entries) {
        if (widget.entry.toolExposure[e.key] != e.value) {
          await sm.setMcpToolExposure(widget.server, e.key, e.value);
        }
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _err = '保存失败：$e';
        });
      }
    }
  }

  Future<void> _addOverride() async {
    final spec = await showDialog<({String pattern, String exposure})>(
      context: context,
      builder: (_) => const _OverrideDialog(),
    );
    if (spec == null || !mounted) return;
    setState(() => _overrides[spec.pattern] = spec.exposure);
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final patterns = _overrides.keys.toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('暴露策略 · ${widget.server}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piTitle(t, size: 17, weight: FontWeight.w700, applyScale: false)),
            const SizedBox(height: 5),
            Text('写入全局 mcp.json（pihome）；**重启引擎生效**。',
                style: piText(t, size: 11.5, color: t.text3)),
            if (!widget.writable) ...[
              const SizedBox(height: 8),
              Text(widget.reason ?? '只读展示。', style: piText(t, size: 11.5, color: t.errText)),
            ],
            const SizedBox(height: 14),
            Text('服务器级 exposure：', style: piText(t, size: 12.5, color: t.text2)),
            const SizedBox(height: 5),
            if (widget.writable)
              DropdownButtonFormField<String>(
                initialValue: _exposure,
                decoration: const InputDecoration(isDense: true),
                items: mcpExposures
                    .map((m) => DropdownMenuItem(value: m, child: Text(mcpExposureLabel(m))))
                    .toList(),
                onChanged: _saving
                    ? null
                    : (v) => setState(() => _exposure = v ?? _exposure),
              )
            else
              Text('${mcpExposureLabel(_exposure)}（当前生效值）',
                  style: piText(t, size: 12.5, color: t.text2)),
            const SizedBox(height: 14),
            Divider(height: 1, color: t.border),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Text('工具级覆盖（toolExposure）：',
                    style: piText(t, size: 12.5, color: t.text2)),
              ),
              if (widget.writable)
                TextButton(
                  onPressed: _saving ? null : _addOverride,
                  child: const Text('＋ 添加'),
                ),
            ]),
            if (patterns.isEmpty)
              Text('无覆盖 ⇒ 该服务器的工具都按上面的服务器级 exposure 生效。',
                  style: piText(t, size: 11.5, color: t.text3))
            else
              ...patterns.map((p) => _overrideRow(t, p)),
            if (_err != null) ...[
              const SizedBox(height: 8),
              Text(_err!, style: piText(t, size: 12, color: t.errText)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (!widget.writable || _saving || !_dirty) ? null : _save,
                child: const Text('保存并重启引擎生效'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 一条工具级覆盖：`匹配式 | exposure 下拉 | 删除`。
  Widget _overrideRow(PiTokens t, String pattern) {
    final value = _overrides[pattern] ?? 'codemode';
    final shown = mcpExposures.contains(value) ? value : 'codemode';
    return Row(children: [
      Expanded(
        child: Text(pattern,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: piText(t, size: 12.5, mono: true, color: t.text)),
      ),
      DropdownButton<String>(
        value: shown,
        isDense: true,
        underline: const SizedBox.shrink(),
        style: piText(t, size: 12.5, color: t.text2),
        items: mcpExposures
            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
            .toList(),
        onChanged: (!widget.writable || _saving)
            ? null
            : (v) => setState(() => _overrides[pattern] = v ?? shown),
      ),
      IconButton(
        tooltip: '删除该覆盖',
        onPressed: (!widget.writable || _saving)
            ? null
            : () => setState(() => _overrides.remove(pattern)),
        icon: Icon(Icons.close, size: 16, color: t.errText),
      ),
    ]);
  }
}

/// ISSUE-082：新增一条工具级覆盖（工具名 / 含 `*` 的匹配式 + exposure）。
class _OverrideDialog extends StatefulWidget {
  const _OverrideDialog();

  @override
  State<_OverrideDialog> createState() => _OverrideDialogState();
}

class _OverrideDialogState extends State<_OverrideDialog> {
  final _pattern = TextEditingController();
  String _exposure = 'direct';

  @override
  void dispose() {
    _pattern.dispose();
    super.dispose();
  }

  void _ok() {
    final p = _pattern.text.trim();
    if (p.isEmpty) return;
    Navigator.pop(context, (pattern: p, exposure: _exposure));
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return AlertDialog(
      title: Text('添加工具级覆盖',
          style: piTitle(t, size: 16, weight: FontWeight.w700, applyScale: false)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _pattern,
            autofocus: true,
            decoration: const InputDecoration(
                isDense: true, hintText: '工具名或匹配式（* 通配，如 mcp_*）'),
            style: piText(t, size: 13.5, mono: true),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _exposure,
            decoration: const InputDecoration(isDense: true),
            items: mcpExposures
                .map((m) => DropdownMenuItem(value: m, child: Text(mcpExposureLabel(m))))
                .toList(),
            onChanged: (v) => setState(() => _exposure = v ?? 'direct'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(onPressed: _ok, child: const Text('添加')),
      ],
    );
  }
}


/// 设计稿 `mcp_drawer`：底部抽屉表单（字段名与按钮文案逐字对齐）。
class _AddDrawer extends StatefulWidget {
  const _AddDrawer({required this.http});
  final bool http;

  @override
  State<_AddDrawer> createState() => _AddDrawerState();
}

class _AddDrawerState extends State<_AddDrawer> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  final _args = TextEditingController();
  String _exposure = 'direct';
  String? _err;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _args.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final target = _target.text.trim();
    if (name.isEmpty) {
      setState(() => _err = '请填写服务器标识');
      return;
    }
    if (target.isEmpty) {
      setState(() => _err = widget.http ? '请填写 URL' : '请填写执行命令');
      return;
    }
    final args = widget.http
        ? const <String>[]
        : _args.text.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    Navigator.pop(context, (name: name, target: target, args: args, exposure: _exposure));
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.http ? '添加 MCP 服务器（HTTP）' : '添加 MCP 服务器（stdio）',
              style: piTitle(t, size: 17, weight: FontWeight.w700, applyScale: false)),
          const SizedBox(height: 14),
          _field(t, '服务器标识：', _name, hint: 'my-python-mcp'),
          const SizedBox(height: 10),
          _field(t, widget.http ? 'URL（Streamable HTTP）：' : '执行命令（Command）：', _target,
              hint: widget.http ? 'https://api.example.com/mcp' : 'python'),
          if (!widget.http) ...[
            const SizedBox(height: 10),
            _field(t, '命令行参数（Args）：', _args, hint: '-m mcp_server --port=8080'),
          ],
          const SizedBox(height: 10),
          Text('工具暴露等级：', style: piText(t, size: 12.5, color: t.text2)),
          const SizedBox(height: 5),
          DropdownButtonFormField<String>(
            initialValue: _exposure,
            decoration: const InputDecoration(isDense: true),
            items: mcpExposures
                .map((m) => DropdownMenuItem(value: m, child: Text(mcpExposureLabel(m))))
                .toList(),
            onChanged: (v) => setState(() => _exposure = v ?? 'direct'),
          ),
          if (_err != null) ...[
            const SizedBox(height: 8),
            Text(_err!, style: piText(t, size: 12, color: t.errText)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submit,
              child: const Text('保存并重启引擎生效'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(PiTokens t, String label, TextEditingController c, {String? hint}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: piText(t, size: 12.5, color: t.text2)),
          const SizedBox(height: 5),
          TextField(
            controller: c,
            decoration: InputDecoration(isDense: true, hintText: hint),
            style: piText(t, size: 13.5, mono: true),
          ),
        ],
      );
}

/// 设计稿 `mcp_oauth`：设备授权弹窗。
class _OAuthDialog extends StatelessWidget {
  const _OAuthDialog({
    required this.server,
    required this.code,
    required this.url,
    required this.raw,
  });

  final String server;
  final String? code;
  final String? url;
  final String raw;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final shown = code ?? url;
    return AlertDialog(
      title: Column(children: [
        const Text('🔑', style: TextStyle(fontSize: 26)),
        const SizedBox(height: 6),
        Text('MCP OAuth 设备授权',
            style: piTitle(t, size: 16, weight: FontWeight.w700, applyScale: false)),
      ]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(code != null ? '请在浏览器中输入下列验证码完成授权：' : '请打开下列链接完成授权：',
              textAlign: TextAlign.center, style: piText(t, size: 12.5, color: t.text2)),
          const SizedBox(height: 12),
          if (shown != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(t.cardRadius),
                border: Border.all(color: t.accent),
              ),
              child: SelectableText(shown,
                  textAlign: TextAlign.center,
                  style: piText(t,
                      size: code != null ? 22 : 12.5,
                      weight: code != null ? FontWeight.w800 : FontWeight.w400,
                      mono: true,
                      letterSpacing: code != null ? 2 : null,
                      color: t.text)),
            )
          else
            SelectableText(raw.isEmpty ? '（未解析到授权码/链接，见下方原始输出）' : raw,
                style: piText(t, size: 11.5, mono: true, color: t.text2, height: 1.4)),
          const SizedBox(height: 8),
          Text('服务器：$server',
              style: piText(t, size: 11.5, mono: true, color: t.text3)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final text = shown;
            if (text != null) {
              await Clipboard.setData(ClipboardData(text: text));
            }
          },
          child: Text(code != null ? '复制验证码' : '复制链接'),
        ),
        FilledButton(
          onPressed: url == null
              ? null
              : () async {
                  final ok = await McpManager.openInBrowser(url!);
                  if (!context.mounted) return;
                  if (!ok) {
                    await Clipboard.setData(ClipboardData(text: url!));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('未能拉起浏览器，链接已复制，请手动粘贴打开')));
                  }
                },
          child: const Text('打开浏览器'),
        ),
      ],
    );
  }
}
