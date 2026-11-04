/// 目录浏览器（ISSUE-029；上架合规版 2026-10-20）：在 App 专属目录里选工作区。
///
/// ## 为什么不再浏览 /sdcard
///
/// 工作区（cwd）必须是**真实文件系统路径**：引擎是 App 的子进程、做裸文件系统 I/O，
/// SAF 给的内容 URI 对 `open()`/`spawn` **不起作用**。而「所有文件访问」
/// （MANAGE_EXTERNAL_STORAGE）是 Play 的上架阻断项 ⇒ 工作区根固定在
/// App 专属外部目录（`/sdcard/Android/data/<pkg>/files`，无需权限）。
/// 系统里的其他目录走「导入系统目录」：SAF 选中 → 原生递归拷贝进来，一次性、不双向同步。
///
/// 返回选中的绝对路径；用户取消返回 null。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'session_manager.dart';
import 'widgets.dart';
import 'workspace_manager.dart';

/// 打开工作区目录浏览器（v2：整页形态，设计 D.6）。返回选中路径或 null。
Future<String?> pickDirectory(BuildContext context, {String? initial}) {
  return Navigator.of(context).push<String>(MaterialPageRoute<String>(
    fullscreenDialog: true,
    builder: (_) => _DirPickerPage(initial: initial),
  ));
}

class _DirPickerPage extends StatefulWidget {
  const _DirPickerPage({this.initial});
  final String? initial;
  @override
  State<_DirPickerPage> createState() => _DirPickerPageState();
}

class _DirPickerPageState extends State<_DirPickerPage> {
  final _ws = WorkspaceManager.instance;

  late String _path;
  /// 导航根：App 专属外部目录（`/sdcard/Android/data/<pkg>/files`）。
  /// `..` 到这里为止，不能越界（越界目录在没有「所有文件访问」时也读不到）。
  String _root = '';
  List<Directory> _dirs = const [];
  List<File> _files = const [];
  List<String> _recent = const [];
  bool _loading = true;
  String? _error;
  bool _recoveryBusy = false;

  /// 当前目录下的会话数（面包屑右侧 / 底部说明用）。
  int? _sessionCount;

  @override
  void initState() {
    super.initState();
    _path = widget.initial ?? '/';
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final root = await _ws.appExternalDir();
    final recent = (await _ws.recentPaths())
        .where((e) => e == root || e.startsWith('$root/'))
        .toList();
    final initial = widget.initial;
    if (!mounted) return;
    setState(() {
      _recent = recent;
      _root = root;
      _path = (initial != null &&
              (initial == root || initial.startsWith('$root/')))
          ? initial
          : root;
    });
    await _load(_path);
  }

  Future<void> _load(String path) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final out = <Directory>[];
    final files = <File>[];
    String? err;
    try {
      // 用异步列举 + 上限，避免大目录把 UI 卡住
      await for (final e in Directory(path).list(followLinks: false)) {
        final name = e.path.split('/').where((s) => s.isNotEmpty).lastOrNull;
        if (name == null || name.startsWith('.')) continue;
        if (e is Directory) {
          out.add(e);
        } else if (e is File) {
          files.add(e);
        }
        if (out.length + files.length >= 400) break;
      }
    } on FileSystemException catch (e) {
      err = '打不开这个目录：${e.osError?.message ?? e.message}';
    } catch (e) {
      err = '$e';
    }
    out.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    files.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _path = path;
      _dirs = out;
      _files = files;
      _error = err;
      _loading = false;
      _sessionCount = null;
    });
    // 会话数（当前目录）：列表异步补，失败静默。
    try {
      final all = await SessionManager.instance.listSessions();
      final c = all.where((s) => s['cwd'] == path).length;
      if (mounted && _path == path) setState(() => _sessionCount = c);
    } catch (_) {}
  }

  /// 上架合规（2026-10-20）：**SAF 选目录 → 原生递归拷贝进 App 专属工作区**。
  /// 为什么可行：引擎是子进程、要真实路径（内容 URI 对 open()/spawn 无效），
  /// 所以「SAF 单目录授权」的正确落地方式是**把内容拷成真实路径**，而不是把 URI 当工作区。
  /// 语义代价（已在入口处明示）：一次性拷贝、不与源目录同步；同名重复导入＝整目录替换。
  Future<void> _importViaSaf() async {
    final t = PiTokens.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入系统目录'),
        content: Text(
          '下一步会打开系统目录选择器。选中的目录会被**拷贝**到 App 专属工作区：\n'
          '· **一次性拷贝**，之后源目录的改动不会同步\n'
          '· 同名目录再次导入会**整目录替换**\n'
          '· 大目录可能耗时（上限 5000 个文件）',
          style: piText(t, size: 13, color: t.text2, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('取消', style: piText(t, size: 13, color: t.text2)),
          ),
          PiPrimaryButton(
            label: '开始导入',
            expand: false,
            height: 36,
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    // A8 残余（2026-10-10）：导入期间显示**进度**（原生每 25 个文件回推一次计数）。
    // 弹窗不可点掉：拷贝在原生后台线程进行，中途关掉不会取消，只会让人误以为已停止。
    var copied = 0;
    WorkspaceManager.onImportProgress = (n) => copied = n;
    Timer? ticker;
    final progress = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setInner) {
        // 300ms 轮询刷新文案（比每条进度都重建更稳）
        ticker ??= Timer.periodic(const Duration(milliseconds: 300), (_) {
          if (ctx.mounted) setInner(() {});
        });
        return AlertDialog(
          title: const Text('正在导入…'),
          content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: t.accent)),
                  const SizedBox(width: 10),
                  Text('已拷贝 $copied 个文件', style: piText(t, size: 13, color: t.text)),
                ]),
                const SizedBox(height: 8),
                Text('大目录可能需要一会儿（上限 5000 个文件）。',
                    style: piText(t, size: 11.5, color: t.text2, height: 1.5)),
              ]),
        );
      }),
    );
    String? path;
    String? failureMessage;
    try { path = await _ws.importDirectoryViaSaf(); }
    on PlatformException catch (e) { failureMessage = e.message ?? '导入失败，旧副本状态未确认（UNKNOWN）'; }
    catch (_) { failureMessage = '导入失败，旧副本状态未确认（UNKNOWN）'; }
    WorkspaceManager.onImportProgress = null;
    ticker?.cancel();
    if (mounted) Navigator.of(context, rootNavigator: true).pop(); // 关进度弹窗
    await progress;
    if (!mounted) return;
    if (failureMessage != null) {
      messenger.showSnackBar(SnackBar(content: Text(failureMessage)));
      return;
    }
    if (path == null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('已取消导入（或该 ROM 不支持系统目录选择器）')));
      return;
    }
    // 与「在浏览器里选中目录」同一个出口：调用方接手 enterWorkspace
    Navigator.pop(context, path);
  }

  /// 在当前目录新建文件夹（设计 D.6：工作区浏览器携带的轻量文件操作）。
  Future<void> _manageImportRecovery() async {
    if (_recoveryBusy) return;
    setState(() => _recoveryBusy = true);
    try {
      while (mounted) {
        final items = await _ws.listImportRecovery();
        if (!mounted) return;
        final choice = await showDialog<({Map<String, dynamic>? item, String action})>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('未完成导入'),
            content: SizedBox(width: 560, child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .55),
              child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (items.isEmpty) const Text('没有未完成导入。'),
                for (final item in items) ListTile(
                  title: Text('${item['name']}'),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item['kind'] == 'journal' ? '恢复记录：可重试；失败会保留现场（UNKNOWN）'
                        : item['kind'] == 'old' ? '旧备份：不会自动删除或猜测目标' : '暂存目录：需要确认后清理'),
                    Wrap(children: [
                      if (item['kind'] == 'old') TextButton(onPressed: () => Navigator.pop(ctx,
                        (item: item, action: 'restore')), child: const Text('恢复到指定目录')),
                      TextButton(onPressed: () => Navigator.pop(ctx, (item: item, action: 'delete')),
                        child: Text(item['kind'] == 'journal' ? '放弃此导入' : '删除')),
                    ]),
                  ]),
                ),
              ])),
            )),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, (item: null, action: 'retry')),
                child: const Text('重试自动恢复')),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
            ],
          ),
        );
        if (choice == null || !mounted) return;
        if (choice.action == 'retry') {
          final warnings = await _ws.retryImportRecovery();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:
            Text(warnings.isEmpty ? '恢复检查完成' : warnings.join('\n'), maxLines: 4, overflow: TextOverflow.ellipsis)));
          continue;
        }
        final item = choice.item!;
        final target = TextEditingController();
        final restoring = choice.action == 'restore';
        final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: Text(restoring ? '恢复旧备份' : '确认删除'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(restoring ? '请填写恢复目标名称；已有目录不会被覆盖。'
                : item['kind'] == 'journal' ? '将删除此恢复记录及关联的暂存目录、旧备份，不可撤销。'
                : item['kind'] == 'old' ? '将删除此旧备份，删除后不可恢复。'
                : '将删除此暂存目录。'),
            if (restoring) TextField(controller: target, autofocus: true,
              decoration: const InputDecoration(labelText: '目标目录名称')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(restoring ? '恢复' : '确认删除')),
          ],
        ));
        final name = target.text; target.dispose();
        if (confirmed != true || !mounted) continue;
        await _ws.resolveImportRecovery(item, choice.action, target: restoring ? name : null);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:
          Text(error.message ?? '恢复未完成，现场已保留（UNKNOWN）')));
      }
    } finally {
      if (mounted) setState(() => _recoveryBusy = false);
    }
  }

  /// 在当前目录新建文件夹（设计 D.6：工作区浏览器携带的轻量文件操作）。
  Future<void> _createFolder() async {
    final t = PiTokens.of(context);
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('新建文件夹'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: '文件夹名称（不能含 /）',
            hintStyle: piText(t, size: 13, color: t.text3),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('取消', style: piText(t, size: 13, color: t.text2)),
          ),
          PiPrimaryButton(
            label: '创建',
            expand: false,
            height: 36,
            onTap: () => Navigator.pop(ctx, ctrl.text.trim()),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;
    if (name.contains('/')) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('名称不能包含 /')));
      }
      return;
    }
    try {
      final dir = Directory('$_path/$name');
      if (dir.existsSync()) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('同名文件夹已存在')));
        }
        return;
      }
      dir.createSync(recursive: true);
      await _load(_path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('创建失败：$e')));
      }
    }
  }

  /// 是否还能往上走（到 App 工作区根为止）。
  bool get _canGoUp {
    final t = _path.replaceAll(RegExp(r'/+$'), '');
    return t != _root && t.startsWith('$_root/');
  }

  String get _parent {
    final t = _path.replaceAll(RegExp(r'/+$'), '');
    final i = t.lastIndexOf('/');
    if (i <= 0) return _root;
    final up = t.substring(0, i);
    // 不允许越过 App 工作区根
    if (!up.startsWith(_root)) return _root;
    return up;
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final t = PiTokens.of(context);
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        title: Text('选择工作区',
            style: piTitle(t,
                size: 17, weight: FontWeight.w700, color: t.text, applyScale: false)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: t.text2),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          PiIconButton(
            icon: Icons.drive_folder_upload_outlined,
            tooltip: '导入系统目录',
            onTap: _loading ? null : _importViaSaf,
          ),
          PiIconButton(
            icon: Icons.create_new_folder_outlined,
            tooltip: '新建文件夹',
            onTap: _loading ? null : _createFolder,
          ),
          PiIconButton(
            icon: Icons.refresh,
            tooltip: '刷新',
            onTap: _loading ? null : () => _load(_path),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_root.isNotEmpty) _importBanner(p),
              if (_recent.isNotEmpty) _recentRow(p),
              _breadcrumb(p),
              const SizedBox(height: 10),
              Expanded(child: _list(p)),
              const SizedBox(height: 6),
              Text(
                '引擎会把这个目录当「项目」：会话按目录分组保存，工具的相对路径也以它为准。'
                '${_sessionCount == null ? '' : '当前目录已有 $_sessionCount 个会话。'}',
                style: piText(t, size: 11.5, color: t.text3, height: 1.5),
              ),
            ]),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Row(children: [
            Expanded(
              child: PiGhostButton(
                label: '取消',
                height: 40,
                onTap: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: PiPrimaryButton(
                label: '在当前目录新开会话',
                height: 40,
                onTap: _loading ? null : () => Navigator.pop(context, _path),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _importBanner(Palette p) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(p.radius),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.folder_copy_outlined, size: 17, color: p.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text('工作区在 App 专属目录',
                  style: TextStyle(fontSize: 13, color: p.onSurface)),
            ),
            TextButton(
                onPressed: _importViaSaf, child: const Text('导入系统目录')),
          ]),
          Text('手机里其他目录需先**一次性拷贝**进来（Android/data/…/files/imported/），'
              '**不与源目录同步**；大目录可能耗时。',
              style: TextStyle(fontSize: 11, color: p.onSurfaceDim, height: 1.5)),
          TextButton(onPressed: _recoveryBusy ? null : _manageImportRecovery,
            child: const Text('查看/清理未完成导入')),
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

    final items = <Widget>[crumb(underRoot ? 'App 工作区' : '/', underRoot ? _root : '/')];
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
      for (final f in _files)
        ListTile(
          dense: true,
          leading: Icon(Icons.description_outlined, size: 18, color: p.onSurfaceDim),
          title: Text(
            f.path.split('/').where((s) => s.isNotEmpty).lastOrNull ?? f.path,
            style: TextStyle(fontSize: 13, color: p.onSurfaceDim),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(_sizeLabel(f),
              style: TextStyle(fontSize: 10.5, color: p.onSurfaceDim)),
        ),
      if (_dirs.isEmpty && _files.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('这个目录下没有内容。可以直接点「在当前目录新开会话」。',
              style: TextStyle(fontSize: 12.5, color: p.onSurfaceDim)),
        ),
    ]);
  }
}

extension _LastOrNull<T> on Iterable<T> {
  T? get lastOrNull => isEmpty ? null : last;
}

String _sizeLabel(File f) {
  try {
    final n = f.lengthSync();
    if (n < 1024) return '$n B';
    if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
    return '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
  } catch (_) {
    return '—';
  }
}
