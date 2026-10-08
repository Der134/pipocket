// ISSUE-080（MCP 管理 UI）— 设置页「MCP 协议生态」组的落地页。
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

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _busy = true);
    try {
      final r = await McpManager.list();
      final p = await McpManager.projectConfig();
      if (!mounted) return;
      setState(() {
        _servers = r.servers;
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
          Text('暴露策略: ${s.exposure}${s.exposure == 'hidden' ? '（不暴露 = 停用）' : ''}'
              '${s.tools.isEmpty ? '' : ' · 工具 ×${s.tools.length}'}',
              style: piText(t, size: 12, color: t.text2)),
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
