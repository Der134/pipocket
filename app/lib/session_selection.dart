/// 会话批量多选状态（纯逻辑，无 Flutter 依赖，便于离线测试）。
///
/// 为什么独立成文件：选中集合的「进入/切换/全选/裁掉不可见项」是会话页唯一
/// 需要断言的状态机，按项目既有做法抽成纯 dart，由
/// `test/logic/session_selection_test.dart` 直接验证。
library;

class SessionSelection {
  /// 是否处于多选模式（长按进入，点「取消」退出）。
  bool active = false;

  /// 选中项 = 会话文件绝对路径（与列表 `file` 字段同口径）。
  final Set<String> files = <String>{};

  int get count => files.length;
  bool isSelected(String file) => files.contains(file);

  /// 长按某会话：进入多选并选中它。
  void begin(String file) {
    active = true;
    files
      ..clear()
      ..add(file);
  }

  void toggle(String file) {
    if (!files.remove(file)) files.add(file);
  }

  /// 全选当前可见集合；若已全选则取消全选（同一入口切换）。
  void selectAll(Iterable<String> visible) {
    final all = visible.toSet();
    if (all.isNotEmpty && files.length == all.length && files.containsAll(all)) {
      files.clear();
      return;
    }
    files
      ..clear()
      ..addAll(all);
  }

  /// 刷新列表后裁掉已不可见的选中项（搜索/工作区过滤/文件已删除）。
  void prune(Iterable<String> visible) {
    files.retainAll(visible.toSet());
  }

  void clear() {
    active = false;
    files.clear();
  }
}
