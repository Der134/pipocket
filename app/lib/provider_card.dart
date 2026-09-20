/// 供应商凭证卡片（phase-13）：pi 全部 API-key 供应商的录入/管理。
/// 供应商下拉 → key（不回显）→ 高级（Base URL + 供应商特有参数）→ 保存。
/// 已配置列表支持删除；OAuth 类供应商按 pi 文档实话实说标注不支持。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine_service.dart';
import 'providers.dart';
import 'settings_manager.dart';
import 'theme.dart';
import 'widgets.dart';

/// 解析剪贴板文本，取出其中的 API Key；无法识别返回 null。
///
/// **保守优先**：宁可原样返回，也不能把有效 key 改坏。
/// 曾经的 bug：无条件 `split('=').last` —— base64 风格含 `=` 的 key 会被
/// 从第一个等号处截断成残废（`sk-a=b` → `b`），服务端只回 401，
/// 极难排查。所以只在**整串明确是赋值语句**时才剥壳。
///
/// 识别规则：
/// - 含换行的多行内容 → 不是单个 key，返回 null
/// - 整体形如 `[export] NAME=value`（NAME 全大写且含下划线，或带 export 前缀）
///   → 取等号右侧（右侧本身含等号时完整保留）
/// - 首尾成对引号 → 剥掉
/// - 其余情况原样返回（**不碰等号**）
String? parsePastedKey(String rawInput) {
  final raw = rawInput.trim();
  if (raw.isEmpty || raw.contains('\n')) return null;

  var key = raw;
  // 仅在"整体是一条环境变量赋值语句"时剥壳。
  // NAME 要求：可带 export 前缀，且名字本身由大写字母/数字/下划线组成
  // （如 KIMI_API_KEY）——这样用户兜里真正含 '=' 的 key（如 sk-a=b）不会被误剥。
  final assign = RegExp(r'^(?:export\s+)?[A-Z][A-Z0-9_]*\s*=\s*(.*)$');
  final m = assign.firstMatch(raw);
  if (m != null) {
    final value = m.group(1)!.trim();
    if (value.isEmpty) return null; // 形如 KIMI_API_KEY= 的残缺输入
    key = value;
  }

  // 剥首尾成对引号（只剥一层，且必须成对）
  if (key.length >= 2) {
    final first = key[0];
    final last = key[key.length - 1];
    if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
      key = key.substring(1, key.length - 1).trim();
    }
  }
  return key.isEmpty ? null : key;
}

class ProviderKeyCard extends StatefulWidget {
  const ProviderKeyCard({super.key});
  @override
  State<ProviderKeyCard> createState() => _ProviderKeyCardState();
}

class _ProviderKeyCardState extends State<ProviderKeyCard> {
  final _settings = SettingsManager.instance;
  final _keyCtrl = TextEditingController();
  final _baseUrlCtrl = TextEditingController();
  final Map<String, TextEditingController> _envCtrls = {};

  ProviderSpec _selected = kProviders.first;
  Map<String, String?> _configured = {};
  bool _advanced = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    _baseUrlCtrl.dispose();
    for (final c in _envCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final c = await _settings.configuredProviders();
    if (mounted) setState(() => _configured = c);
  }

  void _select(ProviderSpec? s) {
    if (s == null) return;
    setState(() {
      _selected = s;
      _keyCtrl.clear();
      _baseUrlCtrl.clear();
      for (final c in _envCtrls.values) {
        c.dispose();
      }
      _envCtrls
        ..clear()
        ..addEntries(
            s.extraEnv.map((f) => MapEntry(f.key, TextEditingController())));
    });
  }

  /// ISSUE-022：从剪贴板导入 key。
  /// 为什么需要：key 通常存在电脑/手机上，在平板上手打 40+ 位容易出错；
  /// 剪贴板是唯一不需要额外权限、也不用手打的通道。
  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (raw.isEmpty) {
      _snack('剪贴板里没有文本');
      return;
    }
    final key = parsePastedKey(raw);
    if (key == null) {
      _snack('剪贴板内容不像一个 API Key，请检查后重试');
      return;
    }
    setState(() => _keyCtrl.text = key);
    final changed = key != raw;
    _snack('已从剪贴板导入（${key.length} 字符）${changed ? '，已剥离外层包装' : ''}，确认后点保存');
  }

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _save() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) return;
    setState(() => _saving = true);
    try {
      final extra = {
        for (final e in _envCtrls.entries) e.key: e.value.text.trim(),
      };
      await _settings.saveProviderCredential(_selected.id, key,
          baseUrl: _baseUrlCtrl.text.trim(), extraEnv: extra);
      _keyCtrl.clear();
      await _reload();
      if (mounted) {
        // pi 只在启动时读 auth.json/models.json → 引擎在跑时必须提醒重启
        final needRestart = EngineService.instance.isRunning;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(needRestart
              ? '${_selected.name} 凭证已保存 —— 请到引擎页「停止」再「启动引擎」使其生效'
              : '${_selected.name} 凭证已保存到本机私有目录'),
          duration: Duration(seconds: needRestart ? 6 : 4),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(String id) async {
    await _settings.deleteProviderCredential(id);
    await _reload();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已删除 $id 的凭证与 Base URL 覆盖')));
    }
  }

  InputDecoration _deco(String hint, Palette p) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 12.5, color: p.onSurfaceDim),
        filled: true,
        fillColor: p.scaffold,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(p.radius),
            borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('供应商凭证（API Key）',
              style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
          const SizedBox(height: 8),
          // 供应商选择
          DropdownButtonFormField<ProviderSpec>(
            initialValue: _selected,
            isExpanded: true,
            decoration: _deco('选择供应商', p),
            dropdownColor: p.scaffold,
            items: [
              for (final s in kProviders)
                DropdownMenuItem(
                    value: s,
                    child: Text(s.name,
                        style:
                            TextStyle(fontSize: 14, color: p.onSurface))),
            ],
            onChanged: _select,
          ),
          const SizedBox(height: 8),
          // key 输入（ISSUE-022：支持从剪贴板一键导入，免手打）
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _keyCtrl,
                obscureText: true,
                style: TextStyle(fontSize: 14, color: p.onSurface),
                decoration: _deco('粘贴 ${_selected.name} API Key（${_selected.keyHint}）', p),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: OutlinedButton.icon(
                icon: Icon(Icons.content_paste_go, size: 17, color: p.accent),
                label: Text('剪贴板', style: TextStyle(fontSize: 12.5, color: p.accent)),
                onPressed: _pasteFromClipboard,
              ),
            ),
          ]),
          if (_selected.note != null) ...[
            const SizedBox(height: 6),
            Text(_selected.note!,
                style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim, height: 1.5)),
          ],
          // 高级：baseUrl + 供应商参数
          const SizedBox(height: 4),
          InkWell(
            onTap: () => setState(() => _advanced = !_advanced),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(_advanced ? Icons.expand_less : Icons.expand_more,
                    size: 18, color: p.onSurfaceDim),
                const SizedBox(width: 4),
                Text('高级设置（Base URL / 供应商参数）',
                    style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
              ]),
            ),
          ),
          if (_advanced) ...[
            TextField(
              controller: _baseUrlCtrl,
              style: TextStyle(fontSize: 13.5, color: p.onSurface),
              decoration: _deco(
                  '自定义 Base URL（可选，写 models.json 覆盖默认端点）', p),
            ),
            for (final f in _selected.extraEnv) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _envCtrls[f.key],
                style: TextStyle(fontSize: 13.5, color: p.onSurface),
                decoration: _deco('${f.label}（${f.hint}）', p),
              ),
            ],
            const SizedBox(height: 4),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中…' : '保存'),
            ),
          ),
          const SizedBox(height: 10),
          // 已配置列表
          Text('已配置（Key 绝不回显）：',
              style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
          const SizedBox(height: 6),
          if (_configured.isEmpty)
            Text('未配置', style: TextStyle(fontSize: 12.5, color: p.onSurfaceDim))
          else
            for (final e in _configured.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(Icons.check_circle, size: 15, color: p.ok),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      e.key + (e.value != null ? ' · ${e.value}' : ''),
                      style: TextStyle(fontSize: 12.5, color: p.onSurface),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InkWell(
                    onTap: () => _delete(e.key),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.delete_outline,
                          size: 16, color: p.danger),
                    ),
                  ),
                ]),
              ),
          const SizedBox(height: 8),
          Text(oauthOnlyNote,
              style: TextStyle(fontSize: 11, color: p.onSurfaceDim, height: 1.5)),
        ]),
      ),
    );
  }
}
