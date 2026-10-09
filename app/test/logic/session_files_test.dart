// ISSUE-083（F3）：会话文件纯函数测试 —— `/import` 的头行校验与落位路径、`/tree` 的树汇总。
// 运行：powershell -File tools\run-logic-tests.ps1（本机 flutter test 起不来，走纯 dart）。
//
// 样本形状取自 pi 1.0.4 源码回源（`_scratch/pi-dist-inspect-2026-10-09/`）：
//   会话头行 = `{"type":"session",version,id,timestamp,cwd}`（`core/session-manager.js` / ISSUE-006 实测）；
//   `get_tree` = `{tree:[{entry:{id,parentId,…},children:[…]},…], leafId}`（`core/session-manager.js:1115-1151`）。
import 'dart:io' show exit;

import '../../lib/session_files.dart';
import '../../lib/workspace_paths.dart' show sessionSlug;

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 造一个 get_tree 节点：`entry` 至少要有 id / parentId。
Map<String, dynamic> node(String id, String? parentId, List<Map<String, dynamic>> kids) => {
      'entry': {'id': id, 'parentId': parentId, 'type': 'message'},
      'children': kids,
    };

void main() {
  print('== parseSessionHeader：头行校验 ==');
  final h = parseSessionHeader(
      '{"type":"session","version":3,"id":"01a1-x","timestamp":"2026-10-09T13:15:29.232Z",'
      '"cwd":"/storage/emulated/0/pi agent/default"}');
  check(h != null, '合法头行解析成功');
  check(h?.version == 3, 'version 解析', '${h?.version}');
  check(h?.cwd == '/storage/emulated/0/pi agent/default', 'cwd 逐字保留', h?.cwd ?? '');
  check(parseSessionHeader('{"type":"message","cwd":"/x"}') == null, 'type≠session ⇒ null');
  check(parseSessionHeader('{"type":"session"}') == null, '缺 cwd ⇒ null');
  check(parseSessionHeader('{"type":"session","cwd":"  "}') == null, 'cwd 全空白 ⇒ null');
  check(parseSessionHeader('{ bad json') == null, '坏 JSON ⇒ null（不抛）');
  check(parseSessionHeader('[1,2]') == null, '顶层非对象 ⇒ null');
  check(parseSessionHeader('') == null, '空行 ⇒ null');
  check(parseSessionHeader('  {"type":"session","cwd":"/a"}  ') != null, '首尾空白容忍');

  print('== importTargetPath：落位与重名 ==');
  const root = '/data/user/0/com.pipocket.pipoc/files/pihome/sessions';
  const cwd = '/storage/emulated/0/pi agent/default';
  final none = <String>{};
  final p1 = importTargetPath(
      sessionsRoot: root, cwd: cwd, sourceName: 's1.jsonl', exists: none.contains);
  check(p1 == '$root/${sessionSlug(cwd)}/s1.jsonl', '落位 = sessionsRoot/slug/原名', p1);
  check(sessionSlug(cwd) == '--storage-emulated-0-pi agent-default--', 'slug 复用 workspace_paths 规则',
      sessionSlug(cwd));
  final taken = <String>{'$root/${sessionSlug(cwd)}/s1.jsonl'};
  final p2 = importTargetPath(
      sessionsRoot: root, cwd: cwd, sourceName: 's1.jsonl', exists: taken.contains);
  check(p2 == '$root/${sessionSlug(cwd)}/s1-2.jsonl', '重名 ⇒ -2 后缀', p2);
  taken.add(p2);
  final p3 = importTargetPath(
      sessionsRoot: root, cwd: cwd, sourceName: 's1.jsonl', exists: taken.contains);
  check(p3 == '$root/${sessionSlug(cwd)}/s1-3.jsonl', '再重名 ⇒ -3', p3);
  final p4 = importTargetPath(
      sessionsRoot: root, cwd: cwd, sourceName: 'dump.txt', exists: none.contains);
  check(p4.endsWith('/dump.txt.jsonl'), '非 .jsonl 名字补后缀', p4);
  final p5 = importTargetPath(
      sessionsRoot: root, cwd: cwd, sourceName: '   ', exists: none.contains);
  check(p5.endsWith('/imported.jsonl'), '空文件名 ⇒ imported.jsonl', p5);
  final p6 = importTargetPath(
      sessionsRoot: root, cwd: cwd, sourceName: 'S1.JSONL', exists: none.contains);
  check(p6.endsWith('/S1.JSONL'), '后缀大小写不误判', p6);

  print('== summarizeSessionTree：线性会话 ==');
  final linear = {
    'leafId': 'c',
    'tree': [
      node('a', null, [node('b', 'a', [node('c', 'b', [])])]),
    ],
  };
  final s1 = summarizeSessionTree(linear);
  check(s1 != null, '结构合法 ⇒ 有汇总');
  check(s1?.entryCount == 3, '条目数 3', '${s1?.entryCount}');
  check(s1?.rootCount == 1, '根数 1');
  check(s1?.branchTips == 1, '分支端点 1');
  check(s1?.forkPoints == 0, '分叉点 0');
  check(s1?.currentPathLength == 3, '当前分支长度 3', '${s1?.currentPathLength}');
  check(s1?.offPathEntries == 0, '无旁支条目', '${s1?.offPathEntries}');
  check(s1?.hasBranches == false, '无分支');

  print('== summarizeSessionTree：分叉会话 ==');
  final forked = {
    'leafId': 'b',
    'tree': [
      node('a', null, [
        node('b', 'a', []),
        node('c', 'a', []),
      ]),
    ],
  };
  final s2 = summarizeSessionTree(forked);
  check(s2?.entryCount == 3, '条目数 3（两条分支都算）', '${s2?.entryCount}');
  check(s2?.forkPoints == 1, '分叉点 1');
  check(s2?.branchTips == 2, '分支端点 2', '${s2?.branchTips}');
  check(s2?.currentPathLength == 2, '当前分支 a→b 长度 2', '${s2?.currentPathLength}');
  check(s2?.offPathEntries == 1, '当前分支之外 1 条（c）', '${s2?.offPathEntries}');
  check(s2?.hasBranches == true, '有分支');

  final s3 = summarizeSessionTree({'leafId': 'c', 'tree': forked['tree']});
  check(s3?.currentPathLength == 2 && s3?.offPathEntries == 1, '叶换到 c ⇒ 路径长 2、旁支仍是 b');

  print('== summarizeSessionTree：异常与容错 ==');
  check(summarizeSessionTree(null) == null, 'null ⇒ null');
  check(summarizeSessionTree('x') == null, '非 Map ⇒ null');
  check(summarizeSessionTree({'leafId': 'a'}) == null, '缺 tree ⇒ null');
  check(summarizeSessionTree({'tree': 'x'}) == null, 'tree 非数组 ⇒ null');
  final orphan = {
    'leafId': 'z',
    'tree': [
      node('a', null, []),
      node('z', null, []),
    ],
  };
  final s4 = summarizeSessionTree(orphan);
  check(s4?.rootCount == 2, '断链条目成为第二个根 ⇒ rootCount=2');
  final unknownLeaf = summarizeSessionTree({
    'leafId': 'nope',
    'tree': [
      node('a', null, []),
    ],
  });
  check(unknownLeaf?.currentPathLength == 0, 'leafId 不在树里 ⇒ 路径长 0（不抛）');
  final noLeaf = summarizeSessionTree({'tree': [node('a', null, [])]});
  check(noLeaf?.currentLeafId == '', 'leafId 缺省 ⇒ 空串');
  check(
      summarizeSessionTree({'leafId': 'a', 'tree': <Object>[]})?.entryCount == 0,
      '空树 ⇒ 0 条');

  print('== sessionTreeText ==');
  final t1 = sessionTreeText(s1!);
  check(t1.contains('在册条目：3 条'), '文案含条目数');
  check(t1.contains('当前分支（根→当前叶）：3 条'), '文案含当前分支长度');
  check(t1.contains('当前分支之外没有其它条目'), '无旁支文案');
  check(t1.contains('还没有分支'), '无分支文案');
  final t2 = sessionTreeText(s2!);
  check(t2.contains('分叉点：1 个'), '文案含分叉点');
  check(t2.contains('长按聊天里的用户消息'), '有分支 ⇒ 指向分叉入口');
  check(t2.contains('navigateTree'), '如实说明 TUI 就地切分支不可达');
  final t3 = sessionTreeText(s4!);
  check(t3.contains('根节点 2 个'), '多根时给出告警');

  print('');
  if (failures > 0) {
    print('session_files_test: $failures 项失败');
    exit(1);
  }
  print('session_files_test: 全部通过');
}
