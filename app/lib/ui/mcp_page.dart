// ISSUE-080（MCP 管理 UI）— 设置页「MCP 服务器」组的落地页。
//
// 范围（用户 2026-10-08 拍板）：新增/删除 stdio 与 HTTP、暴露模式、OAuth「复制 URL + 由 pi 尝试拉起浏览器」、
// 项目级 `.pi/mcp.json` **只读**展示、变更后提示「重启引擎生效」。
// 不做：项目级写入、`pi mcp add` 之外的配置字段（env/header 走 CLI 但首版 UI 不暴露）。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../mcp_config.dart';
import '../mcp_manager.dart';
import '../theme.dart';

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

  Future<void> _add({required bool http}) async {
    final spec = await showDialog<_AddSpec>(
      context: context,
      builder: (_) => _AddDialog(http: http),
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
        description: spec.description,
      );
      if (!mounted) return;
      _snack(r.code == 0 ? '已保存：${spec.name}（重启引擎生效）' : '保存失败（退出码 ${r.code}）');
      await _reload();
    } catch (e) {
      if (mounted) _snack('保存失败：$e');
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
    }
  }

  Future<void> _login(McpServer s) async {
    setState(() => _busy = true);
    try {
      final r = await McpManager.login(s.name);
      final url = extractLoginUrl(r.output);
      if (url != null) {
        await Clipboard.setData(ClipboardData(text: url));
      }
      if (!mounted) return;
      setState(() => _log = r.output.trim());
      _snack(url == null
          ? '已发起登录（未解析到 URL，见下方原始输出）'
          : '授权 URL 已复制；pi 已尝试拉起浏览器，未打开就粘贴到浏览器完成授权');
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
      .showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 5)));

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('MCP 服务器'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _busy ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _hint(t, '由 pi 1.0.4 内建提供。新增/删除会写入 pihome/mcp.json；'
              '**变更需重启引擎生效**（会话启动时读取配置）。'),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : () => _add(http: false),
                icon: const Icon(Icons.terminal),
                label: const Text('新增 stdio'),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _add(http: true),
                icon: const Icon(Icons.link),
                label: const Text('新增 HTTP'),
              ),
              const Spacer(),
              if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 14),
          if (_servers.isEmpty)
            _hint(t, '未配置 MCP 服务器。')
          else
            ..._servers.map((s) => _serverCard(t, s)),
          const SizedBox(height: 18),
          _projectSection(t),
          const SizedBox(height: 18),
          _logSection(t),
        ],
      ),
    );
  }

  Widget _hint(PiTokens t, String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.bgRaised,
          borderRadius: BorderRadius.circular(t.cardRadius),
          border: Border.all(color: t.border),
        ),
        child: Text(text, style: piText(t, size: 13, color: t.text2, height: 1.5)),
      );

  Widget _serverCard(PiTokens t, McpServer s) {
    final stateColor = s.isOk ? t.ok : (s.error != null ? t.errText : t.text2);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgRaised,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(s.name,
                    style: piTitle(t, size: 15, weight: FontWeight.w700, color: t.text)),
              ),
              _chip(t, s.exposure, t.text2),
              const SizedBox(width: 6),
              _chip(t, s.scope == 'project' ? '项目级' : '全局', t.text2),
              const SizedBox(width: 6),
              _chip(t, s.state, stateColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(s.isHttp ? 'HTTP · ${s.transport}' : 'stdio · ${s.transport}',
              style: piText(t, size: 12.5, color: t.text2, mono: true)),
          if (s.tools.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('工具 ×${s.tools.length}：${s.tools.take(6).join('、')}'
                '${s.tools.length > 6 ? ' …' : ''}', style: piText(t, size: 12, color: t.text2)),
          ],
          if (s.error != null) ...[
            const SizedBox(height: 6),
            Text(s.error!, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: piText(t, size: 12, color: t.errText, height: 1.4)),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              if (s.isHttp)
                TextButton(onPressed: _busy ? null : () => _login(s), child: const Text('登录 OAuth')),
              if (s.isHttp)
                TextButton(onPressed: _busy ? null : () => _logout(s), child: const Text('退出登录')),
              const Spacer(),
              TextButton(
                onPressed: _busy ? null : () => _remove(s),
                child: Text('删除', style: TextStyle(color: t.errText)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(PiTokens t, String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: t.bg,
          borderRadius: BorderRadius.circular(t.chipRadius),
          border: Border.all(color: t.border),
        ),
        child: Text(text, style: piText(t, size: 11.5, color: color, mono: true)),
      );

  Widget _projectSection(PiTokens t) {
    final p = _project;
    final names = p?.text == null ? const <String>[] : mcpConfigNames(p!.text!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('项目级配置（只读）', style: piTitle(t, size: 14, weight: FontWeight.w700, color: t.text)),
        const SizedBox(height: 6),
        if (p == null || p.text == null)
          _hint(t, '未找到 ${p?.path ?? '.pi/mcp.json'}（项目级 MCP 需该文件存在且项目被信任）。')
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.codeBg,
              borderRadius: BorderRadius.circular(t.codeRadius),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p.path} · ${names.length} 个服务器', style: piText(t, size: 12, color: t.text2)),
                const SizedBox(height: 6),
                SelectableText(p.text!, style: piText(t, size: 12, color: t.text, mono: true, height: 1.45)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _logSection(PiTokens t) {
    if (_log.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('最近一次 CLI 输出', style: piTitle(t, size: 14, weight: FontWeight.w700, color: t.text)),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: t.codeBg,
            borderRadius: BorderRadius.circular(t.codeRadius),
            border: Border.all(color: t.border),
          ),
          child: SelectableText(_log, style: piText(t, size: 11.5, color: t.text2, mono: true, height: 1.4)),
        ),
      ],
    );
  }
}

/// 新增对话框的返回值。
typedef _AddSpec = ({String name, String target, List<String> args, String exposure, String? description});

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.http});
  final bool http;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  final _args = TextEditingController();
  final _desc = TextEditingController();
  String _exposure = 'codemode';
  String? _err;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _args.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final target = _target.text.trim();
    if (name.isEmpty) {
      setState(() => _err = '名称不能为空');
      return;
    }
    if (target.isEmpty) {
      setState(() => _err = widget.http ? 'URL 不能为空' : '命令不能为空');
      return;
    }
    final args = widget.http
        ? const <String>[]
        : _args.text.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    Navigator.pop(context, (
      name: name,
      target: target,
      args: args,
      exposure: _exposure,
      description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return AlertDialog(
      title: Text(widget.http ? '新增 HTTP MCP 服务器' : '新增 stdio MCP 服务器'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: '名称（唯一，同名即替换）'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _target,
                decoration: InputDecoration(
                  labelText: widget.http ? 'URL（Streamable HTTP）' : '命令（如 npx / node / /system/bin/sh）',
                  hintText: widget.http ? 'https://example.com/mcp' : 'npx',
                ),
              ),
              if (!widget.http) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _args,
                  decoration: const InputDecoration(labelText: '参数（空格分隔，可留空）'),
                ),
              ],
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _exposure,
                decoration: const InputDecoration(labelText: '暴露模式'),
                items: mcpExposures
                    .map((m) => DropdownMenuItem(value: m, child: Text(mcpExposureLabel(m))))
                    .toList(),
                onChanged: (v) => setState(() => _exposure = v ?? 'codemode'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _desc,
                decoration: const InputDecoration(labelText: '描述（可选，会进系统提示）'),
              ),
              if (_err != null) ...[
                const SizedBox(height: 8),
                Text(_err!, style: piText(t, size: 12, color: t.errText)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(onPressed: _submit, child: const Text('保存')),
      ],
    );
  }
}
