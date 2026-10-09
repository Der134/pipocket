/// 资源目录纯函数（ISSUE-084 F4）——**无 flutter 依赖**，纯 dart 测试直接 import。
///
/// 数据源与 pi 一致（回源 `_scratch/pi-dist-inspect-2026-10-09/`）：
/// - 技能 / 提示模板的**权威清单来自 RPC `get_commands`**（pi 自己扫描 + frontmatter 校验后的结果，
///   `modes/rpc/rpc-mode.js` 的 `get_commands` case）⇒ App 不重复实现目录扫描与校验（避免 D19 类漂移）。
///   技能在命令表里名字带 `skill:` 前缀（`name: "skill:<名字>"`，`source: "skill"`，
///   `sourceInfo{path,scope,baseDir}`）；提示模板 `source: "prompt"`、名字即文件名（`core/prompt-templates.js:102`）。
/// - 主题（`<pihome>/themes`）**不在命令表里**（`core/config.js:500`；消费方是 TUI）⇒ 由调用方传目录文件名进来，
///   本文件只做映射；**对 RPC 宿主是否生效 = UNKNOWN**（页面必须如实标注，见 ISSUE-084 §1.3）。
library;

/// 资源类别。
enum PiResourceKind { skill, prompt, theme }

/// 一条资源条目（页面展示用；原文由调用方按 [path] 读）。
class PiResourceEntry {
  const PiResourceEntry({
    required this.name,
    required this.kind,
    required this.source,
    required this.scope,
    required this.description,
    this.path,
    this.baseDir,
    this.argumentHint,
  });

  /// 展示名（技能已去掉 `skill:` 前缀；主题为文件名）。
  final String name;
  final PiResourceKind kind;

  /// pi 的 `source` 字段（`skill` / `prompt` / 主题固定 `theme`）。
  final String source;

  /// `sourceInfo.scope`（`user` / `project` / `path` / `temporary` …）。
  final String scope;

  final String description;

  /// `sourceInfo.path` —— 原文所在文件；pi 未给出时（内联/合成）为 null。
  final String? path;

  /// `sourceInfo.baseDir`。
  final String? baseDir;

  /// 提示模板的 `argument-hint`（技能无）。
  final String? argumentHint;

  bool get hasPath => path != null && path!.trim().isNotEmpty;
}

/// 从 `get_commands` 的原始 `data.commands`（`List<Map>`）里筛出**技能**与**提示模板**。
///
/// - 只认 `source == "skill"` / `"prompt"`；其余（extension 等）忽略——那不是本页范围。
/// - 技能名去掉 `skill:` 前缀；缺少 name 的条目丢弃。
/// - **保持 pi 给的原顺序**（不重排：顺序是 pi 的装配顺序，重排等于发明语义）。
/// - 同名同类去重（保留首个）。
/// - 入参不是 List / 元素不是 Map ⇒ 返回空列表（展示层不猜）。
List<PiResourceEntry> resourcesFromCommands(Object? commands) {
  if (commands is! List) return const <PiResourceEntry>[];
  final out = <PiResourceEntry>[];
  final seen = <String>{};
  for (final raw in commands) {
    if (raw is! Map) continue;
    final source = '${raw['source'] ?? ''}';
    final PiResourceKind kind;
    if (source == 'skill') {
      kind = PiResourceKind.skill;
    } else if (source == 'prompt') {
      kind = PiResourceKind.prompt;
    } else {
      continue;
    }
    var name = '${raw['name'] ?? ''}'.trim();
    if (kind == PiResourceKind.skill && name.startsWith('skill:')) {
      name = name.substring('skill:'.length);
    }
    if (name.isEmpty) continue;
    if (!seen.add('${kind.name}:$name')) continue;
    final info = raw['sourceInfo'];
    final m = info is Map ? info : const <String, dynamic>{};
    out.add(PiResourceEntry(
      name: name,
      kind: kind,
      source: source,
      scope: '${m['scope'] ?? ''}',
      description: '${raw['description'] ?? ''}'.trim(),
      path: m['path'] == null ? null : '${m['path']}',
      baseDir: m['baseDir'] == null ? null : '${m['baseDir']}',
      argumentHint: raw['argumentHint'] == null ? null : '${raw['argumentHint']}',
    ));
  }
  return out;
}

/// 目录里的文件名 → 主题条目（只认 `.json`；pi 的主题是 JSON，见 `package-manager.js` 的 themes 资源类型）。
///
/// 入参是**文件名**（不含目录）；目录由调用方传入 —— 传了 [dir] 就**如实填出文件全路径**，
/// 不传则 `path=null`（页面据此显示「无路径」，**绝不编造 `<pihome>/themes/...`**：那在显式目录场景下是错的）。
/// 名称去 `.json` 后缀（pi 侧主题名约束见 `modes/interactive/theme`；本文件不发明规则，只做展示）。
/// [scope] 标记来源（`user` = `<pihome>/themes`；`path` = `settings.themes` 显式目录）。
List<PiResourceEntry> themeEntriesFrom(List<String> fileNames,
    {String scope = 'user', String? dir}) {
  final base = dir?.trim() ?? '';
  final out = <PiResourceEntry>[];
  final seen = <String>{};
  for (final raw in fileNames) {
    final f = raw.trim();
    if (f.isEmpty) continue;
    if (!f.toLowerCase().endsWith('.json')) continue;
    if (f.startsWith('.')) continue;
    final name = f.substring(0, f.length - '.json'.length);
    if (name.isEmpty || !seen.add(name)) continue;
    out.add(PiResourceEntry(
      name: name,
      kind: PiResourceKind.theme,
      source: 'theme',
      scope: scope,
      description: '',
      path: base.isEmpty ? null : (base.endsWith('/') ? '$base$f' : '$base/$f'),
    ));
  }
  out.sort((a, b) => a.name.compareTo(b.name));
  return out;
}

/// 页面上的分组标题。
String resourceKindLabel(PiResourceKind kind) => switch (kind) {
      PiResourceKind.skill => '技能（skills）',
      PiResourceKind.prompt => '提示模板（prompt templates）',
      PiResourceKind.theme => '主题（themes）',
    };

/// 来源徽标文案（pi 的 scope 值 → 中文；未知值原样返回）。
String resourceScopeLabel(String scope) => switch (scope) {
      'user' => '用户级',
      'project' => '项目级',
      'path' => '显式路径',
      'temporary' => '临时',
      '' => '未标注',
      _ => scope,
    };

/// 空态文案：告诉用户**该往哪放**（文案里的路径规则与 pi 一致，见 ISSUE-084 §1）。
String resourceEmptyHint(PiResourceKind kind, {required String piHome}) => switch (kind) {
      PiResourceKind.skill =>
        '没有装载技能。\n放入 `<pihome>/skills/<名字>/SKILL.md`（这一层：$piHome/skills），'
            '名字只能用 a-z、0-9、连字符，且 frontmatter 必须有 description；'
            '也可以在设置页把技能目录加到 `skills` 路径列表。新增后重启引擎生效。',
      PiResourceKind.prompt =>
        '没有装载提示模板。\n放入 `<pihome>/prompts/<名字>.md`（这一层：$piHome/prompts，非递归），'
            'frontmatter 可写 description / argument-hint；名称就是文件名。新增后重启引擎生效。',
      PiResourceKind.theme =>
        '目录里没有主题文件（`<pihome>/themes`：$piHome/themes）。\n'
            '注意：主题由 pi 的**终端界面**消费，对 App（RPC 宿主 + 自带 22 套主题）是否生效**未经验证**。',
    };
