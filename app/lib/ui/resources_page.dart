// ISSUE-084（F4）— 设置页「扩展与技能」组的资源页：技能 / 提示模板 / 主题**只读**清单 + 原文查看。
//
// 为什么只读（详见 `pipocket/issues/ISSUE-084.md` §4）：
// ① 写入等于**自己重做 pi 的目录扫描 + frontmatter 校验**（`core/skills.js:58-88`、`core/prompt-templates.js:92-128`）
//    ⇒ 正是 D19 的教训面（绕过语义收敛点，引擎一升级就漂移）；
// ② 写文件后必须重启引擎才生效，而 App 内**没有文件选择器**（`dir_picker.dart` 只能选目录，root 固定 App 专属目录）；
// ③ 用户已有等价零风险通道：设置页的 `skills`/`prompts`/`themes` **路径列表**可指向 App 工作区目录。
//
// 数据源：技能/提示模板 = RPC `get_commands`（pi 自己解析+校验的权威清单，App 已有缓存）；
//        主题 = `<pihome>/themes` 目录文件名（**pi 的终端界面消费，对 App 是否生效未验证** ⇒ 页面如实标注）。
import 'dart:io';

import 'package:flutter/material.dart';

import '../engine_service.dart';
import '../engine_setup.dart';
import '../resource_catalog.dart';
import '../settings_manager.dart';
import '../theme.dart';
import 'primitives.dart';

class ResourcesPage extends StatefulWidget {
  const ResourcesPage({super.key});

  @override
  State<ResourcesPage> createState() => _ResourcesPageState();
}

class _ResourcesPageState extends State<ResourcesPage> {
  bool _busy = false;
  List<PiResourceEntry> _items = const <PiResourceEntry>[];
  List<PiResourceEntry> _themes = const <PiResourceEntry>[];
  String _piHome = '';
  String _log = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _busy = true);
    try {
      var note = '';
      final svc = EngineService.instance;
      if (svc.isRunning) {
        final before = svc.piCommands.length;
        await svc.refreshCommands();
        final after = svc.piCommands.length;
        note = '命令表：$after 条（本次刷新 ${after - before >= 0 ? '+' : ''}${after - before}）';
      } else {
        note = '引擎未运行 ⇒ 显示上次缓存的命令表（技能/模板由引擎在会话启动时装配）';
      }
      final cmds = svc.piCommands;
      final home = await EngineSetup.piHome();
      // 主题：`<pihome>/themes`（用户级）+ `settings.themes` 里的显式目录（pi 的资源路径列表）。
      final names = <String>[];
      final themeDir = Directory('${home.path}/themes');
      if (themeDir.existsSync()) {
        for (final f in themeDir.listSync()) {
          if (f is File) names.add(f.uri.pathSegments.last);
        }
      }
      final explicitNames = <String>[];
      final explicitDir = <String>[];
      final settings = await SettingsManager.instance.readSettings();
      for (final raw in (settings['themes'] as List?) ?? const <dynamic>[]) {
        final path = '$raw'.trim();
        final dir = Directory(path);
        try {
          if (path.isEmpty || !dir.existsSync()) continue;
          var n = 0;
          for (final f in dir.listSync()) {
            if (f is File) {
              explicitNames.add(f.uri.pathSegments.last);
              n++;
            }
          }
          if (n > 0) explicitDir.add(path);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _items = resourcesFromCommands(cmds);
        _themes = <PiResourceEntry>[
          ...themeEntriesFrom(names, dir: '${home.path}/themes'),
          // 显式目录：逐目录填出真实路径（不编造 <pihome>/themes/...）
          ...explicitDir.expand((d) => themeEntriesFrom(
                explicitNames.where((n) => File('$d/$n').existsSync()).toList(),
                scope: 'path',
                dir: d,
              )),
        ];
        _piHome = home.path;
        _log = note;
      });
    } catch (e) {
      if (mounted) setState(() => _log = '读取失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 打开原文抽屉：读 `sourceInfo.path` 指向的真实文件（读不到要说清原因，不静默）。
  Future<void> _open(PiResourceEntry e) async {
    String? text;
    String? err;
    if (!e.hasPath) {
      err = 'pi 未给出该资源的文件路径（可能是内置/内联条目）。';
    } else {
      try {
        final f = File(e.path!);
        if (!f.existsSync()) {
          err = '文件不存在（可能已被移动或删除）：${e.path}';
        } else {
          text = await f.readAsString();
          if (text.length > 200000) {
            text = '${text.substring(0, 200000)}\n\n（原文过长，已截断显示前 200,000 字符）';
          }
        }
      } catch (e2) {
        err = '读取失败：$e2';
      }
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final t = PiTokens.of(ctx);
        final bottom = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(e.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: piTitle(t, size: 17, weight: FontWeight.w700, applyScale: false)),
                const SizedBox(height: 4),
                Text('${resourceKindLabel(e.kind)} · ${resourceScopeLabel(e.scope)}'
                    '${e.argumentHint == null || e.argumentHint!.isEmpty ? '' : ' · 参数 ${e.argumentHint}'}',
                    style: piText(t, size: 11.5, color: t.text3)),
                if (e.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(e.description, style: piText(t, size: 13, color: t.text2, height: 1.45)),
                ],
                const SizedBox(height: 10),
                SelectableText(e.path ?? '（无路径）',
                    style: piText(t, size: 11.5, mono: true, color: t.text3)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: t.codeBg,
                    borderRadius: BorderRadius.circular(t.codeRadius),
                    border: Border.all(color: t.border),
                  ),
                  child: SelectableText(
                    err ?? (text?.isEmpty == true ? '（文件为空）' : (text ?? '')),
                    // codeBg 可能是彩色实底（06 强调蓝 / 04·16 黄）⇒ 按亮度自适应（F-18/F-20 口径）
                    style: piText(t,
                        size: 11.5,
                        mono: true,
                        color: t.codeBg.computeLuminance() < 0.5 ? Colors.white : t.text2,
                        height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final skills = _items.where((e) => e.kind == PiResourceKind.skill).toList();
    final prompts = _items.where((e) => e.kind == PiResourceKind.prompt).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('资源（技能 / 提示模板 / 主题）'),
        actions: [
          IconButton(
            tooltip: '刷新（重新拉取 pi 命令表）',
            onPressed: _busy ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (_log.isNotEmpty)
            Text(_log, style: piText(t, size: 11.5, color: t.text3)),
          const SizedBox(height: 6),
          _section(t, PiResourceKind.skill, skills),
          _section(t, PiResourceKind.prompt, prompts),
          _section(t, PiResourceKind.theme, _themes, theme: true),
          const SizedBox(height: 6),
          Text('资源由 pi 在**会话启动时**装配 ⇒ 新增/删除文件后重启引擎生效。\n'
              '技能/提示模板的清单来自 pi 的 `get_commands`（pi 自己扫描并校验），'
              'App 只读不写（原因见 ISSUE-084 §4）；调用方式：`/skill:<名字>`、`/<模板名>`。',
              style: piText(t, size: 11.5, color: t.text3, height: 1.5)),
        ],
      ),
    );
  }

  Widget _section(PiTokens t, PiResourceKind kind, List<PiResourceEntry> list, {bool theme = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Row(children: [
            Text(resourceKindLabel(kind),
                style: piText(t, size: 12.5, weight: FontWeight.w700, color: t.text2)),
            const SizedBox(width: 6),
            Text('${list.length}', style: piText(t, size: 12, color: t.text3)),
            if (theme) ...[
              const Spacer(),
              PiBadge(label: 'TUI 专用', fg: t.errText, bg: t.errBg, mono: false),
            ],
          ]),
        ),
        if (list.isEmpty)
          _card(t,
              Text(resourceEmptyHint(kind, piHome: _piHome),
                  style: piText(t, size: 12, color: t.text2, height: 1.5)))
        else
          ...list.map((e) => _entryCard(t, e)),
      ],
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

  Widget _entryCard(PiTokens t, PiResourceEntry e) {
    return InkWell(
      onTap: _busy ? null : () => _open(e),
      borderRadius: BorderRadius.circular(t.cardRadius),
      child: _card(
        t,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(e.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t, size: 13.5, weight: FontWeight.w700, mono: true)),
              ),
              if (e.scope.isNotEmpty)
                PiBadge(
                  label: resourceScopeLabel(e.scope),
                  fg: t.accent,
                  bg: t.accentSoft,
                  mono: false,
                ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 16, color: t.text3),
            ]),
            if (e.description.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(e.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 12, color: t.text2, height: 1.4)),
            ] else if (e.kind == PiResourceKind.theme) ...[
              const SizedBox(height: 5),
              Text('（主题文件；App 不消费，见下方说明）', style: piText(t, size: 12, color: t.text3)),
            ],
            const SizedBox(height: 4),
            Text(
              e.path ?? '（pi 未给出路径）',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: piText(t, size: 11, mono: true, color: t.text3),
            ),
          ],
        ),
      ),
    );
  }
}
