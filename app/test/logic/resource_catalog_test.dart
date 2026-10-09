// ISSUE-084（F4）：资源目录纯函数测试 —— `get_commands` 解析（技能/提示模板）与主题目录映射。
// 运行：powershell -File tools\run-logic-tests.ps1（本机 flutter test 起不来，走纯 dart）。
//
// 样本形状取自 pi 1.0.4 源码回源（`_scratch/pi-dist-inspect-2026-10-09/`）：
//   `get_commands` → `{commands:[{name, description, source, sourceInfo{path,scope,baseDir}}]}`
//   （`modes/rpc/rpc-mode.js` 的 get_commands case）；技能名带 `skill:` 前缀、`source: "skill"`。
import 'dart:io' show exit;

import '../../lib/resource_catalog.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

Map<String, dynamic> cmd(String name, String source, String description,
        {String? path, String? scope, String? baseDir, String? argumentHint}) =>
    {
      'name': name,
      'description': description,
      'source': source,
      'sourceInfo': {
        'path': path,
        'scope': scope,
        'baseDir': baseDir,
      },
      'argumentHint': ?argumentHint,
    };

void main() {
  print('== resourcesFromCommands：三类来源筛选 ==');
  final mixed = <Object?>[
    cmd('uidemo', 'extension', '弹出扩展 UI 演示'),
    cmd('review', 'prompt', '代码审查模板',
        path: '/data/x/pihome/prompts/review.md', scope: 'user', baseDir: '/data/x/pihome/prompts',
        argumentHint: '<路径>'),
    cmd('skill:pdf-tools', 'skill', 'PDF 处理技能',
        path: '/data/x/pihome/skills/pdf-tools/SKILL.md',
        scope: 'user',
        baseDir: '/data/x/pihome/skills'),
    cmd('skill:repo-audit', 'skill', '仓库审计',
        path: '/storage/emulated/0/pi agent/default/.pi/skills/repo-audit/SKILL.md',
        scope: 'project'),
  ];
  final list = resourcesFromCommands(mixed);
  check(list.length == 3, '只保留 skill/prompt（extension 不计）', '实际 ${list.length}');
  check(list[0].kind == PiResourceKind.prompt && list[0].name == 'review', '提示模板名 = 文件名');
  check(list[0].argumentHint == '<路径>', 'argument-hint 解析');
  check(list[0].path != null && list[0].path!.endsWith('review.md'), '提示模板 path 解析');
  check(list[1].kind == PiResourceKind.skill && list[1].name == 'pdf-tools', '技能名剥掉 skill: 前缀',
      list[1].name);
  check(list[1].scope == 'user', 'scope 解析');
  check(list[2].scope == 'project', '项目级 scope 解析');
  check(list[2].baseDir == null, '缺 baseDir ⇒ null（不造假路径）');

  print('== resourcesFromCommands：顺序 / 去重 / 容错 ==');
  check(list.first.name == 'review' && list[1].name == 'pdf-tools',
      '保持 pi 给的顺序（不重排）');
  final dup = resourcesFromCommands(<Object?>[
    cmd('a', 'prompt', 'x'),
    cmd('a', 'prompt', 'x2'),
    cmd('skill:a', 'skill', 'y'),
  ]);
  check(dup.length == 2, '同名同类去重（skill:a 与 prompt a 不同类，保留）', '实际 ${dup.length}');
  final noName = resourcesFromCommands(<Object?>[cmd('', 'prompt', 'x'), cmd('ok', 'prompt', 'y')]);
  check(noName.length == 1 && noName.first.name == 'ok', '空名字条目丢弃');
  final prefixed = resourcesFromCommands(<Object?>[cmd('skill:', 'skill', 'x')]);
  check(prefixed.isEmpty, 'skill: 前缀后为空 ⇒ 丢弃');
  check(resourcesFromCommands(null).isEmpty, 'null ⇒ 空');
  check(resourcesFromCommands('x').isEmpty, '非 List ⇒ 空');
  check(resourcesFromCommands(<Object?>[1, 'a', null]).isEmpty, '元素非 Map ⇒ 跳过');
  final noInfo = resourcesFromCommands(<Object?>[
    {'name': 's', 'source': 'skill', 'description': 'd'},
  ]);
  check(noInfo.length == 1 && noInfo.first.path == null && !noInfo.first.hasPath,
      '缺 sourceInfo ⇒ path=null 且 hasPath=false');
  check(noInfo.first.scope == '' && resourceScopeLabel('') == '未标注', '未知 scope ⇒ 未标注文案');

  print('== themeEntriesFrom ==');
  final th = themeEntriesFrom(['solar.json', 'nord.JSON', '.hidden.json', 'readme.md', 'a.json', 'a.json']);
  check(th.length == 3, '只认 .json 且去重（含大小写后缀）', '实际 ${th.length}');
  check(th.map((e) => e.name).join(',') == 'a,nord,solar', '名称去后缀 + 按名排序',
      th.map((e) => e.name).join(','));
  check(th.every((e) => e.kind == PiResourceKind.theme && e.source == 'theme'), '类别/来源固定');
  check(themeEntriesFrom(const []).isEmpty, '空目录 ⇒ 空');
  check(themeEntriesFrom(['.json', '   ']).isEmpty, '空名/全空白 ⇒ 跳过');
  final thPath = themeEntriesFrom(['x.json'], scope: 'path');
  check(thPath.length == 1 && thPath.first.scope == 'path', '显式目录 ⇒ scope=path（settings.themes）');
  check(!thPath.first.hasPath, '未传 dir ⇒ 不给路径（**不编造** <pihome>/themes/…）');
  final thDir = themeEntriesFrom(['x.json'],
      scope: 'path', dir: '/sdcard/Download/f4themes');
  check(thDir.first.path == '/sdcard/Download/f4themes/x.json', '传了 dir ⇒ 如实填全路径',
      thDir.first.path ?? 'null');
  final thDir2 = themeEntriesFrom(['x.json'], dir: '/a/b/');
  check(thDir2.first.path == '/a/b/x.json', 'dir 末尾带斜杠不重复', thDir2.first.path ?? 'null');

  print('== 文案 ==');
  check(resourceKindLabel(PiResourceKind.skill).contains('skills'), '技能标题');
  check(resourceKindLabel(PiResourceKind.prompt).contains('prompt'), '模板标题');
  check(resourceKindLabel(PiResourceKind.theme).contains('themes'), '主题标题');
  check(resourceScopeLabel('user') == '用户级' && resourceScopeLabel('project') == '项目级',
      '来源徽标文案');
  check(resourceScopeLabel('weird') == 'weird', '未知来源原样返回');
  final hint = resourceEmptyHint(PiResourceKind.skill, piHome: '/data/x/pihome');
  check(hint.contains('/data/x/pihome/skills') && hint.contains('SKILL.md'), '技能空态给目录与文件名');
  check(hint.contains('a-z'), '技能空态给命名规则');
  final ph = resourceEmptyHint(PiResourceKind.prompt, piHome: '/data/x/pihome');
  check(ph.contains('/data/x/pihome/prompts') && ph.contains('非递归'), '模板空态给目录与非递归');
  final thh = resourceEmptyHint(PiResourceKind.theme, piHome: '/data/x/pihome');
  check(thh.contains('未经验证'), '主题空态如实标注「对 App 是否生效未验证」');

  print('');
  if (failures > 0) {
    print('resource_catalog_test: $failures 项失败');
    exit(1);
  }
  print('resource_catalog_test: 全部通过');
}
