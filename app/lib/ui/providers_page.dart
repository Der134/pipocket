/// 供应商凭证目录页（设计 D.3）：已配置行 + OAuth 说明 + 38 家目录 + 抽屉式表单。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine_service.dart';
import '../engine_log.dart';
import '../key_parse.dart';
import '../providers.dart';
import '../settings_manager.dart';
import '../theme.dart';
import 'primitives.dart';

class ProviderCatalogPage extends StatefulWidget {
  const ProviderCatalogPage({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
        builder: (_) => const ProviderCatalogPage(),
      );

  @override
  State<ProviderCatalogPage> createState() => _ProviderCatalogPageState();
}

class _ProviderCatalogPageState extends State<ProviderCatalogPage> {
  final _settings = SettingsManager.instance;
  Map<String, String?> _configured = {};
  String _query = '';
  String? _configError;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final c = await _settings.configuredProviders();
      if (mounted) setState(() { _configured = c; _configError = null; });
    } catch (e) {
      if (mounted) setState(() => _configError = redactForUi(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final filtered = _query.isEmpty
        ? kProviders
        : kProviders
            .where((p) =>
                p.name.toLowerCase().contains(_query.toLowerCase()) ||
                p.id.toLowerCase().contains(_query.toLowerCase()))
            .toList();
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        title: Text('供应商凭证',
            style: piTitle(t,
                size: 17, weight: FontWeight.w700, color: t.text, applyScale: false)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: t.text2),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width < 400 ? 14 : 24, 8,
                MediaQuery.sizeOf(context).width < 400 ? 14 : 24, 32),
            children: [
              if (_configError != null) Text(_configError!),
              Text(
                'Key 只落 App 私有目录 pihome/auth.json，永不外传、界面永不回显；'
                '支持剪贴板导入 export K=… 格式。',
                style: piText(t, size: 11.5, height: 1.6, color: t.text3),
              ),
              const SizedBox(height: 14),
              if (_configured.isNotEmpty) ...[
                PiSectionLabel('已配置（${_configured.length}）'),
                const SizedBox(height: 8),
                for (final e in _configured.entries)
                  _configuredRow(t, e.key, e.value),
                const SizedBox(height: 16),
              ],
              PiSectionLabel('供应商目录（${kProviders.length} 家）'),
              const SizedBox(height: 8),
              Container(
                height: 34,
                decoration: BoxDecoration(
                  color: t.fieldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.border, width: t.cardBorderWidth),
                ),
                child: Row(children: [
                  const SizedBox(width: 10),
                  Icon(Icons.search, size: 15, color: t.text3),
                  const SizedBox(width: 7),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v.trim()),
                      style: piText(t, size: 12.5, color: t.text),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 9),
                        hintText: '搜索供应商（名称 / id）',
                        hintStyle: piText(t, size: 12.5, color: t.text3),
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              for (final p in filtered) _catalogRow(t, p),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: t.bgSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(oauthOnlyNote,
                    style: piText(t, size: 11, height: 1.6, color: t.text2)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _configuredRow(PiTokens t, String id, String? baseUrl) {
    final spec = providerById(id);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: t.bgRaised,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
        boxShadow: t.shadow,
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(spec.name,
                style: piText(t, size: 13.5, weight: FontWeight.w600, color: t.text)),
            const SizedBox(height: 3),
            Text(
              '••••••••  ·  Key 已配置 · 界面永不回显'
              '${baseUrl != null && baseUrl.isNotEmpty ? ' · Base URL 已覆盖' : ''}',
              style: piText(t, size: 11, mono: true, color: t.text2),
            ),
          ]),
        ),
        PiBadge(label: '已配置', fg: t.ok, mono: false),
        const SizedBox(width: 8),
        PiGhostButton(
          label: '删除',
          expand: false,
          height: 30,
          danger: true,
          onTap: () => _delete(id, spec.name),
        ),
      ]),
    );
  }

  Widget _catalogRow(PiTokens t, ProviderSpec p) {
    final configured = _configured.containsKey(p.id);
    final oauth = p.id == 'kimi-coding' || (p.note?.contains('OAuth') ?? false);
    final auth = p.extraEnv.isEmpty
        ? 'API Key 认证'
        : '特有参数 · ${p.extraEnv.map((e) => e.label).join(' / ')}';
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.bgRaised,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, style: piText(t, size: 13, color: t.text)),
            const SizedBox(height: 2),
            Text(oauth ? '订阅 OAuth 专用，不接受开放平台 key（仅展示说明）' : auth,
                style: piText(t, size: 10.5, color: t.text3)),
          ]),
        ),
        if (oauth)
          PiBadge(label: 'OAuth', fg: t.warn, bg: t.warnSoft, mono: false)
        else if (configured)
          PiBadge(label: '已配置', fg: t.ok, mono: false)
        else
          PiBadge(label: '未配置', fg: t.text3, mono: false),
        const SizedBox(width: 8),
        PiGhostButton(
          label: oauth ? '说明' : (configured ? '更新' : '配置'),
          expand: false,
          height: 30,
          onTap: oauth ? () => _showOauthNote(p) : () => _openForm(p),
        ),
      ]),
    );
  }

  void _showOauthNote(ProviderSpec p) {
    final t = PiTokens.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.name),
        content: Text(
          p.note ?? oauthOnlyNote,
          style: piText(t, size: 12.5, height: 1.6, color: t.text2),
        ),
        actions: [
          PiPrimaryButton(
            label: '知道了',
            expand: false,
            height: 36,
            onTap: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(String id, String name) async {
    final ok = await piConfirm(
      context,
      title: '删除 $name 的凭证？',
      body: '将删除 auth.json 中的该条目与 models.json 的 Base URL 覆盖。删除后需重新录入 Key。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    try {
      await _settings.deleteProviderCredential(id);
      await _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(redactForUi(e))));
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已删除 $name 的凭证与 Base URL 覆盖')));
    }
  }

  Future<void> _openForm(ProviderSpec spec) async {
    final t = PiTokens.of(context);
    final keyCtrl = TextEditingController();
    final baseCtrl = TextEditingController();
    final envCtrls = {
      for (final f in spec.extraEnv) f.key: TextEditingController(),
    };
    var advanced = false;
    var saving = false;
    var obscure = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.bgRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) {
        Future<void> save() async {
          final key = keyCtrl.text.trim();
          if (key.isEmpty) return;
          setSt(() => saving = true);
          try {
            await _settings.saveProviderCredential(
              spec.id,
              key,
              baseUrl: baseCtrl.text.trim(),
              extraEnv: {for (final e in envCtrls.entries) e.key: e.value.text.trim()},
            );
            if (ctx.mounted) Navigator.pop(ctx);
            await _reload();
            if (mounted) {
              final needRestart = EngineService.instance.isRunning;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(needRestart
                    ? '${spec.name} 凭证已保存 —— 请到引擎页「停止」再「启动引擎」使其生效'
                    : '${spec.name} 凭证已保存到本机私有目录'),
                duration: Duration(seconds: needRestart ? 6 : 4),
              ));
            }
            } catch (e) {
              if (mounted && ctx.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(redactForUi(e))));
              }
            } finally {
            if (ctx.mounted) setSt(() => saving = false);
          }
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: 16 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('配置 ${spec.name}',
                      style: piText(t, size: 15, weight: FontWeight.w600, color: t.text)),
                  const SizedBox(height: 4),
                  Text('id: ${spec.id}',
                      style: piText(t, size: 10.5, mono: true, color: t.text3)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: keyCtrl,
                        obscureText: obscure,
                        style: piText(t, size: 13.5, color: t.text),
                        decoration: InputDecoration(
                          hintText: spec.keyHint,
                          hintStyle: piText(t, size: 12.5, color: t.text3),
                          suffixIcon: IconButton(
                            icon: Icon(
                                obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                size: 18, color: t.text3),
                            onPressed: () => setSt(() => obscure = !obscure),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PiGhostButton(
                      label: '剪贴板',
                      expand: false,
                      height: 44,
                      icon: Icons.content_paste,
                      onTap: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        final raw = data?.text?.trim() ?? '';
                        final key = parsePastedKey(raw);
                        if (key == null) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(content: Text('剪贴板里没有可识别的 Key')));
                          }
                          return;
                        }
                        setSt(() => keyCtrl.text = key);
                      },
                    ),
                  ]),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () => setSt(() => advanced = !advanced),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        AnimatedRotation(
                          turns: advanced ? .5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(Icons.keyboard_arrow_down, size: 16, color: t.text3),
                        ),
                        const SizedBox(width: 6),
                        Text('高级设置（Base URL / 供应商参数）',
                            style: piText(t, size: 12, color: t.text2)),
                      ]),
                    ),
                  ),
                  if (advanced) ...[
                    TextField(
                      controller: baseCtrl,
                      style: piText(t, size: 13, mono: true, color: t.text),
                      decoration: const InputDecoration(hintText: 'Base URL 覆盖（可留空）'),
                    ),
                    for (final f in spec.extraEnv) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: envCtrls[f.key],
                        style: piText(t, size: 13, mono: true, color: t.text),
                        decoration: InputDecoration(labelText: f.label, hintText: f.hint),
                      ),
                    ],
                  ],
                  if (spec.note != null) ...[
                    const SizedBox(height: 10),
                    Text(spec.note!,
                        style: piText(t, size: 11, height: 1.5, color: t.text3)),
                  ],
                  const SizedBox(height: 14),
                  PiPrimaryButton(
                    label: saving ? '保存中…' : '保存',
                    onTap: saving ? null : save,
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
    keyCtrl.dispose();
    baseCtrl.dispose();
    for (final c in envCtrls.values) {
      c.dispose();
    }
  }
}
