/// 供应商凭证卡片（phase-13）：pi 全部 API-key 供应商的录入/管理。
/// 供应商下拉 → key（不回显）→ 高级（Base URL + 供应商特有参数）→ 保存。
/// 已配置列表支持删除；OAuth 类供应商按 pi 文档实话实说标注不支持。
library;

import 'package:flutter/material.dart';

import 'providers.dart';
import 'settings_manager.dart';
import 'theme.dart';
import 'widgets.dart';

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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${_selected.name} 凭证已保存到本机私有目录')));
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
          // key 输入
          TextField(
            controller: _keyCtrl,
            obscureText: true,
            style: TextStyle(fontSize: 14, color: p.onSurface),
            decoration: _deco('粘贴 ${_selected.name} API Key（${_selected.keyHint}）', p),
          ),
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
