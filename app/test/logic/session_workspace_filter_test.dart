// A9 逻辑测试：会话列表按工作区过滤（默认关 = 完全不变）。
//
// 运行：dart run app/test/logic/session_workspace_filter_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show Directory, File, exit;

import '../../lib/session_files.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

Map<String, dynamic> s(String cwd, String title) => {'cwd': cwd, 'title': title};

void main() {
  final list = [
    s('/storage/emulated/0/pi agent/default', 'A'),
    s('/storage/emulated/0/Download', 'B'),
    s('/storage/emulated/0/pi agent/default', 'C'),
    s('', 'D'),
  ];

  print('== 关闭时原样返回（默认行为不变）==');
  check(identical(filterSessionsByWorkspace(list, '/storage/emulated/0/Download', false), list),
      'onlyCurrent=false ⇒ 同一个 List 实例（零拷贝、零改动）');
  check(filterSessionsByWorkspace(const [], null, false).isEmpty, '空列表 && 关 ⇒ 空');

  print('== 打开时只留同工作区 ==');
  final onlyDefault = filterSessionsByWorkspace(list, '/storage/emulated/0/pi agent/default', true);
  check(onlyDefault.length == 2 && onlyDefault.every((e) => e['title'] == 'A' || e['title'] == 'C'),
      '当前 = pi agent/default ⇒ 命中 A/C 两条', '${onlyDefault.length}');
  final onlyDl = filterSessionsByWorkspace(list, '/storage/emulated/0/Download', true);
  check(onlyDl.length == 1 && onlyDl.first['title'] == 'B', '当前 = Download ⇒ 只剩 B');
  check(filterSessionsByWorkspace(list, '/nope', true).isEmpty, '无同工作区会话 ⇒ 空（页面会显示空态）');

  print('== 边界：当前工作区未知 ⇒ 不过滤（保守）==');
  check(filterSessionsByWorkspace(list, null, true).length == list.length, 'currentCwd=null ⇒ 不过滤');
  check(filterSessionsByWorkspace(list, '   ', true).length == list.length, '空白 currentCwd ⇒ 不过滤');
  check(filterSessionsByWorkspace(list, ' /storage/emulated/0/Download ', true).length == 1,
      'currentCwd 两侧空白被 trim 后仍匹配');
  final noCwd = filterSessionsByWorkspace([s('', 'x')], '/a', true);
  check(noCwd.isEmpty, '会话 cwd 为空 ⇒ 打开时被过滤掉（不混入未知工作区）');

  print('== orderSessionsByWorkspace（组头连续化）==');
  {
    Map<String, dynamic> e(String cwd, String title, int min) =>
        {'cwd': cwd, 'title': title, 'mtime': DateTime(2026, 10, 10, 12, min)};
    final messy = [
      e('/a', 'a1', 50), // 最新
      e('/b', 'b1', 40),
      e('/a', 'a2', 30),
      e('/c', 'c1', 20),
      e('/b', 'b2', 10),
    ];
    final ord = orderSessionsByWorkspace(messy);
    check(ord.map((x) => x['title']).join(',') == 'a1,a2,b1,b2,c1',
        '同工作区聚簇；簇顺序按簇内最新、簇内保持 mtime 降序', ord.map((x) => x['title']).join(','));
    check(ord.length == messy.length, '不丢条目');
    final cwds = ord.map((x) => x['cwd']).toList();
    check(cwds.join(',') == '/a,/a,/b,/b,/c', '组头只需 3 段且连续（不再 A/B/A）', cwds.join(','));
    check(identical(orderSessionsByWorkspace([e('/a', 'x', 1)]), orderSessionsByWorkspace([e('/a', 'x', 1)])) == false,
        '（单条）返回值可用（不崩）');
    check(orderSessionsByWorkspace(const []).isEmpty, '空输入 ⇒ 空');
    // 空 cwd 也是一簇
    final withEmpty = [e('', 'n1', 5), e('/a', 'a9', 4), e('', 'n2', 3)];
    check(orderSessionsByWorkspace(withEmpty).map((x) => x['title']).join(',') == 'n1,n2,a9',
        '空 cwd 视为同一簇');
  }

  print('== 接线契约（页面真的用了它，且默认关）==');
  {
    const libPath = 'lib/ui/sessions_page.dart';
    final starts = <String>[Directory.current.path, 'app', 'pipocket/app'];
    String src = '';
    for (final s0 in starts) {
      for (final cand in <String>['$s0/$libPath', '$s0/app/$libPath', '$s0/pipocket/app/$libPath']) {
        final f = File(cand);
        if (f.existsSync()) {
          src = f.readAsStringSync();
          break;
        }
      }
      if (src.isNotEmpty) break;
    }
    if (src.isEmpty) {
      failures++;
      print('  FAIL  找不到 $libPath');
    } else {
      check(src.contains('orderSessionsByWorkspace('), '列表构建处调用组头连续化');
      check(src.contains('_emptyText()') && src.contains('显示全部工作区'),
          '空态区分三种原因且过滤态给一键关闭出口');
      check(src.contains('filterSessionsByWorkspace(list, ws, _onlyCurrentWs)') ||
            src.contains('filterSessionsByWorkspace(list, ws, _onlyCurrentWs))'),
          '列表构建处调用过滤纯函数（关时零改动）');
      check(src.contains("bool _onlyCurrentWs = false"), '字段默认 false ⇒ 行为与旧版一致');
      check(src.contains("const _prefKey = 'sessionsOnlyCurrentWorkspace'"), '持久化 key 固定');
      check(src.contains('Switch(') && src.contains('_setOnlyCurrentWs'), '有开关与切换处理');
      check(src.contains('WorkspaceManager.instance.currentPath()'), '当前工作区取自 WorkspaceManager（与 §5.1 单一链路同源）');
    }
  }

  if (failures > 0) {
    print('\nsession_workspace_filter_test: $failures 项失败');
    exit(1);
  }
  print('\nsession_workspace_filter_test: 全部通过');
}
