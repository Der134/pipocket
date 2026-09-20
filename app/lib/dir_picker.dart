/// 目录浏览器（ISSUE-029）：选一个目录作为工作区。
///
/// ## 为什么不用 SAF（`ACTION_OPEN_DOCUMENT_TREE`）
///
/// 工作区（cwd）必须是**真实文件系统路径**：引擎是 App 的子进程、做裸文件系统 I/O，
/// 而 SAF 给的是内容 URI + 一次性授权，那个授权对 `open()` **不起作用**。
/// 所以无论如何都要开「所有文件访问」权限；开了之后 App 自己就能列目录 ——
/// 自建浏览器比 SAF 少一层 URI→路径 转换（那一步在非 primary volume 上不可靠），
/// 还能只列出**真的读得到**的目录，避免用户选了个打不开的。
///
/// 返回选中的绝对路径；用户取消返回 null。
library;

import 'dart:io';

import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';
import 'workspace_manager.dart';

Future<String?> pickDirectory(BuildContext context, {String? initial}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _DirPickerDialog(initial: initial),
  );
}

class _DirPickerDialog extends StatefulWidget {
  const _DirPickerDialog({this.initial});
  final String? initial;
  @override
  State<_DirPickerDialog> createState() => _DirPickerDialogState();
}

class _DirPickerDialogState extends State<_DirPickerDialog> {
  final _ws = WorkspaceManager.instance;

  late String _path;
  /// 导航根：共享存储根（通常是 `/storage/emulated/0`）。
  ///
  /// 为什么不从 `/` 开始：真机测试发现 App 的 uid **列不了 `/`**
  /// （SELinux 拦掉，`list()` 返回空且不报错），面包屑上给一个 `/` 是死路；
  /// 更糟的是在 `/` 上点「使用此目录」会选到一个只读根目录。
  /// 所以导航被限制在共享存储根之内，「.. 」到这里为止。
  String _root = '/storage/emulated/0';
  List<Directory> _dirs = const [];
  List<String> _recent = const [];
  bool _loading = true;
  String? _error;
  bool? _hasAccess;

  @override
  void initState() {
    super.initState();
    _path = widget.initial ?? '/';
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final access = await _ws.hasAllFilesAccess();
    final root = await _ws.sharedRoot();
    final recent = await _ws.recentPaths();
    if (!mounted) return;
    setState(() {
      _hasAccess = access;
      _recent = recent;
      _root = root;
      _path = widget.initial ?? root;
    });
    await _load(_path);
  }

  Future<void> _load(String path) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final out = <Directory>[];
    String? err;
    try {
      // 用异步列举 + 上限，避免大目录把 UI 卡住
      await for (final e in Directory(path).list(followLinks: false)) {
        if (e is Directory) {
          final name = e.path.split('/').where((s) => s.isNotEmpty).lastOrNull;
          if (name != null && !name.startsWith('.')) out.add(e);
        }
        if (out.length >= 400) break;
      }
    } on FileSystemException catch (e) {
      err = '打不开这个目录：${e.osError?.message ?? e.message}';
    } catch (e) {
      err = '$e';
    }
    out.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _path = path;
      _dirs = out;
      _error = err;
      _loading = false;
    });
  }

  Future<void> _requestAccess() async {
    final ok = await _ws.openAllFilesAccessSettings();
    if (!mounted) return;
    // 系统授权页回来后不会回调，这里给一个「我已授权，重新检测」入口，
    // 而不是假装知道了结果 —— 猜错比问一下更烦人。
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? '请在系统页面里勾选「允许管理所有文件」，回来后点「重新检测」'
          : '打不开系统授权页，请到「设置 → 应用 → pipocket → 权限」手动开启'),
      duration: const Duration(seconds: 6),
    ));
  }

  Future<void> _recheck() async {
    final access = await _ws.hasAllFilesAccess();
    if (!mounted) return;
    setState(() => _hasAccess = access);
    await _load(_path);
  }

  /// 是否还能往上走（到共享存储根为止）。
  bool get _canGoUp {
    final t = _path.replaceAll(RegExp(r'/+$'), '');
    if (t.isEmpty || t == '/') return false;
    if (t == _root) return false;
    // 只在共享存储根之内限制；用户在根之外（如 App 私有目录）时允许继续向上
    if (t.startsWith('$_root/')) return true;
    return !t.startsWith(_root) && t != _root;
  }

  String get _parent {
    final t = _path.replaceAll(RegExp(r'/+$'), '');
    final i = t.lastIndexOf('/');
    if (i <= 0) return '/';
    final up = t.substring(0, i);
    // 不允许越过共享存储根：`/storage/emulated/0/x` 的上一层最多到根
    if (_path.startsWith('$_root/') && !up.startsWith(_root)) return _root;
    return up;
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return AlertDialog(
      title: const Text('选择工作区目录', style: TextStyle(fontSize: 16)),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      content: SizedBox(
        width: 560,
        height: 460,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 权限闸口：没有「所有文件访问」时 /sdcard 下多数目录读不到
          if (_hasAccess == false) _accessBanner(p),
          if (_recent.isNotEmpty) _recentRow(p),
          _breadcrumb(p),
          const Divider(height: 14),
          Expanded(child: _list(p)),
          Text(
            _hasAccess == false
                ? '未授权时只能选 App 专属目录（Android/data/…），/sdcard 下其他目录读不到。'
                : '引擎会把这个目录当「项目」：会话按目录分组保存，工具的相对路径也以它为准。',
            style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim, height: 1.5),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: _loading ? null : () => Navigator.pop(context, _path),
          child: const Text('使用此目录'),
        ),
      ],
    );
  }

  Widget _accessBanner(Palette p) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.warn.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(p.radius),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.folder_off_outlined, size: 17, color: p.warn),
            const SizedBox(width: 8),
            Expanded(
              child: Text('尚未开启「所有文件访问」',
                  style: TextStyle(fontSize: 13, color: p.onSurface)),
            ),
          ]),
          const SizedBox(height: 4),
          Text('要让引擎在 /sdcard 下任意目录工作，必须先授权（侧载应用无上架限制）。',
              style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim, height: 1.5)),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.tonal(
                onPressed: _requestAccess, child: const Text('去授权')),
            const SizedBox(width: 8),
            TextButton(onPressed: _recheck, child: const Text('已授权，重新检测')),
          ]),
        ]),
      );

  Widget _recentRow(Palette p) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            Text('最近：', style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
            for (final r in _recent.take(4))
              ActionChip(
                label: Text(r.split('/').where((s) => s.isNotEmpty).lastOrNull ?? r,
                    style: const TextStyle(fontSize: 11.5)),
                onPressed: () => _load(r),
              ),
          ],
        ),
      );

  /// 面包屑：点任意一段直接跳过去（比一层层点「.. 」快得多）。
  Widget _breadcrumb(Palette p) {
    final underRoot = _path == _root || _path.startsWith('$_root/');
    final rel = underRoot
        ? (_path == _root ? '' : _path.substring(_root.length + 1))
        : _path.replaceFirst(RegExp(r'^/'), '');
    var acc = underRoot ? _root : '';

    Widget crumb(String label, String target, {bool bold = false}) => InkWell(
          onTap: () => _load(target),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    color: p.accent,
                    fontWeight: bold ? FontWeight.w600 : FontWeight.normal)),
          ),
        );

    final items = <Widget>[crumb(underRoot ? '共享存储' : '/', underRoot ? _root : '/')];
    for (final s in rel.split('/').where((e) => e.isNotEmpty)) {
      acc = '$acc/$s';
      final target = acc;
      items.add(Text('/', style: TextStyle(fontSize: 12.5, color: p.onSurfaceDim)));
      items.add(crumb(s, target));
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
          color: p.scaffold, borderRadius: BorderRadius.circular(6)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true, // 始终看到路径尾部
        child: Row(children: items),
      ),
    );
  }

  Widget _list(Palette p) {
    if (_loading) {
      return const Center(child: SizedBox(
          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(_error!, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: p.danger, height: 1.6)),
        ),
      );
    }
    return ListView(children: [
      if (_canGoUp)
        ListTile(
          dense: true,
          leading: Icon(Icons.drive_file_move_outline, size: 18, color: p.onSurfaceDim),
          title: Text('.. 上一层', style: TextStyle(fontSize: 13, color: p.onSurfaceDim)),
          onTap: () => _load(_parent),
        ),
      for (final d in _dirs)
        ListTile(
          dense: true,
          leading: Icon(Icons.folder_outlined, size: 18, color: p.accent),
          title: Text(
            d.path.split('/').where((s) => s.isNotEmpty).lastOrNull ?? d.path,
            style: TextStyle(fontSize: 13.5, color: p.onSurface),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => _load(d.path),
        ),
      if (_dirs.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('这个目录下没有子目录。可以直接点「使用此目录」。',
              style: TextStyle(fontSize: 12.5, color: p.onSurfaceDim)),
        ),
    ]);
  }
}

extension _LastOrNull<T> on Iterable<T> {
  T? get lastOrNull => isEmpty ? null : last;
}
