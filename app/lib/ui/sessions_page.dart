/// 会话页 / 会话列（v2）：搜索（250ms 防抖）+ cwd 分组 + 长按菜单 + 删除确认。
library;

import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine_service.dart';
import '../session_files.dart';
import '../session_manager.dart';
import '../session_selection.dart';
import '../session_stats.dart';
import '../session_stats_service.dart';
import '../theme.dart';
import '../workspace_manager.dart';
import 'primitives.dart';
import 'run_recovery.dart';

/// 整页会话（手机上为 Tab 页；平板竖屏为整页）。
class SessionsPage extends StatelessWidget {
  const SessionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SessionBrowser(pane: false);
  }
}

/// 四栏模式下的会话列（272dp，由 WideChatRow 提供背景与描边）。
class SessionsPane extends StatelessWidget {
  const SessionsPane({super.key});

  @override
  Widget build(BuildContext context) {
    return const SessionBrowser(pane: true);
  }
}

class SessionBrowser extends StatefulWidget {
  const SessionBrowser({super.key, required this.pane});
  final bool pane;

  @override
  State<SessionBrowser> createState() => _SessionBrowserState();
}

class _SessionBrowserState extends State<SessionBrowser> {
  final _sess = SessionManager.instance;
  final _svc = EngineService.instance;
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  Timer? _reloadTimer;
  StreamSubscription<Map<String, dynamic>>? _events;

  List<Map<String, dynamic>> _sessions = const [];
  bool _loading = true;
  String _query = '';
  /// A9：只看当前工作区（持久化；**默认关**，关时完全等同旧行为）
  bool _onlyCurrentWs = false;
  int _totalBeforeFilter = 0;
  static const _prefKey = 'sessionsOnlyCurrentWorkspace';
  final Map<String, Future<SessionStats>> _statsFutures = {};

  /// v1.4.4：会话批量多选（长按进入，操作条见 [_batchBar]）。
  final _sel = SessionSelection();

  /// 批量操作进行中的提示（非空时禁用卡片与操作条）。
  String? _busyLabel;

  @override
  void initState() {
    super.initState();
    _sess.sessionChanged.addListener(_reload);
    _svc.status.addListener(_reload);
    _svc.runBarrierVersion.addListener(_onRunBarrierChanged);
    SharedPreferences.getInstance().then((sp) {
      final on = sp.getBool(_prefKey) ?? false;
      if (mounted && on != _onlyCurrentWs) {
        setState(() => _onlyCurrentWs = on);
        _reload();
      }
    });
    // 首轮对话结束后会种下会话文件：agent_settled 后轻量刷新列表。
    _events = _svc.events.listen((e) {
      if (e['type'] == 'agent_settled') {
        _reloadTimer?.cancel();
        _reloadTimer = Timer(const Duration(milliseconds: 400), _reload);
      }
    });
    _reload();
  }

  @override
  void dispose() {
    _sess.sessionChanged.removeListener(_reload);
    _svc.status.removeListener(_reload);
    _svc.runBarrierVersion.removeListener(_onRunBarrierChanged);
    _events?.cancel();
    _debounce?.cancel();
    _reloadTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onRunBarrierChanged() { if (mounted) setState(() {}); }

  int _reloadSerial = 0;
  Future<void> _reload() async {
    if (!mounted) return;
    final serial = ++_reloadSerial;
    final token = _svc.sessionToken;
    setState(() => _loading = true);
    try {
      final list = _query.isEmpty
          ? await _sess.listSessions()
          : await _sess.searchSessions(_query);
      // A9（2026-10-10）：可选「只看当前工作区」过滤。开关默认关 ⇒ 行为与既有版本一致。
      String? ws;
      if (_onlyCurrentWs) {
        try {
          ws = _svc.isRunning ? _sess.effectiveWorkspace :
              await WorkspaceManager.instance.currentPath();
        } catch (_) {}
      }
      final shown = orderSessionsByWorkspace(
          filterSessionsByWorkspace(list, ws, _onlyCurrentWs));
      if (!mounted || serial != _reloadSerial || token != _svc.sessionToken) return;
      if (_sel.active) {
        _sel.prune(shown.map((s) => s['file'] as String? ?? ''));
      }
      if (!mounted) return;
      setState(() {
        _sessions = shown;
        _totalBeforeFilter = list.length;
        _loading = false;
      });
    } catch (_) {
      if (mounted && serial == _reloadSerial) setState(() => _loading = false);
    }
  }

  /// 空表文案（A9）：区分「本来就没有」「搜索无命中」「被工作区过滤掉」三种，别让人以为会话丢了。
  String _emptyText() {
    if (_query.isNotEmpty && _onlyCurrentWs) {
      return '当前工作区下没有匹配「$_query」的会话。';
    }
    if (_query.isNotEmpty) return '没有匹配「$_query」的会话。';
    if (_onlyCurrentWs) return '当前工作区还没有会话。\n切到别的工作区，或关掉「只看当前工作区」。';
    return '暂无会话。\n在聊天页发送第一条消息，或点「新建会话」。';
  }

  /// A9 开关（持久化；默认关）。
  Future<void> _setOnlyCurrentWs(bool on) async {
    setState(() => _onlyCurrentWs = on);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_prefKey, on);
    } catch (_) {}
    await _reload();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _query = q.trim();
      _reload();
    });
  }

  Future<SessionStats> _statsFor(String file) =>
      _statsFutures.putIfAbsent(file, () => SessionStatsService.instance.statsFor(file));

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final pane = widget.pane;
    final wide = MediaQuery.sizeOf(context).width >= 400;
    final padding = pane ? 12.0 : (wide ? 22.0 : 14.0);
    final current = _sess.currentSessionFile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(t, padding),
        if (_svc.hasRunBarrier)
          Padding(padding: EdgeInsets.fromLTRB(padding, 8, padding, 0),
            child: Text('选择会话可停止引擎并切换', style: piText(t, size: 11, color: t.text3))),
        RunRecoveryBanner(service: _svc),
        Padding(
          padding: EdgeInsets.fromLTRB(padding, 12, padding, 0),
          child: Container(
            height: 34,
            decoration: BoxDecoration(
              color: t.fieldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.border, width: t.cardBorderWidth),
              boxShadow: t.fieldShadow.isEmpty ? null : t.fieldShadow,
            ),
            child: Row(children: [
              const SizedBox(width: 10),
              Icon(Icons.search, size: 15, color: t.text3),
              const SizedBox(width: 7),
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  style: piText(t, size: 12.5, color: t.text),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 9),
                    hintText: '搜索会话（标题 / 目录）',
                    hintStyle: piText(t, size: 12.5, color: t.text3),
                  ),
                ),
              ),
              if (_query.isNotEmpty) ...[
                Text('${_sessions.length} 条命中',
                    style: piText(t, size: 10.5, mono: true, color: t.warn)),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PiTextAction(
                    label: '清空',
                    fontSize: 11,
                    color: t.text3,
                    onTap: () {
                      _searchCtrl.clear();
                      _query = '';
                      _reload();
                    },
                  ),
                ),
              ],
              // A9（2026-10-10）：只看当前工作区。默认关 ⇒ 不改变既有列表行为。
              const SizedBox(width: 2),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [                  Text(
                    _onlyCurrentWs
                        ? '当前工作区 ${_sessions.length}/$_totalBeforeFilter'
                        : '全部工作区',
                    style: piText(t, size: 10.5, color: _onlyCurrentWs ? t.accent : t.text3),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    height: 22,
                    // A7 全补（2026-10-10）：Switch 自身无文本，语义树里是孤立可点节点 ⇒ 补标签，
                    // 让 TalkBack 读成「只看当前工作区，开关，已关闭」。
                    child: Semantics(
                      label: '只看当前工作区',
                      container: true,
                      child: Switch(
                      value: _onlyCurrentWs,
                      onChanged: _svc.isRunning ? (v) => _setOnlyCurrentWs(v) : null,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _loading
              ? Center(child: SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: t.accent)))
              : _sessions.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _emptyText(),
                              textAlign: TextAlign.center,
                              style: piText(t, size: 12.5, height: 1.7, color: t.text3),
                            ),
                            // A9：空表若来自「只看当前工作区」，给一键关掉过滤的出口（不然像是"会话没了"）
                            if (_onlyCurrentWs) ...[
                              const SizedBox(height: 10),
                              PiTextAction(
                                label: '显示全部工作区',
                                fontSize: 12,
                                color: t.accent,
                                onTap: () => _setOnlyCurrentWs(false),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.fromLTRB(padding, 4, padding, 18),
                      children: _buildGroups(t, current),
                    ),
        ),
        if (_sel.active) _batchBar(t, padding),
      ],
    );
  }

  Widget _header(PiTokens t, double padding) {
    final pane = widget.pane;
    final headingStyle = pane
        ? piText(t, size: 13, weight: FontWeight.w600, color: t.text)
        : piTitle(t, size: 17, weight: FontWeight.w700, color: t.text, applyScale: false);
    if (_sel.active) {
      final visible = _sessions.map((s) => s['file'] as String? ?? '').toSet();
      final all = visible.isNotEmpty &&
          _sel.count == visible.length &&
          visible.every(_sel.isSelected);
      return Padding(
        padding: EdgeInsets.fromLTRB(padding, pane ? 14 : 18, padding, 0),
        child: Row(children: [
          Text('已选 ${_sel.count}', style: headingStyle),
          const Spacer(),
          PiTextAction(
            label: all ? '取消全选' : '全选',
            fontSize: 11.5,
            color: t.accent,
            onTap: _busyLabel == null ? _toggleAll : null,
          ),
          const SizedBox(width: 10),
          PiTextAction(
            label: '取消',
            fontSize: 11.5,
            color: t.text3,
            onTap: _busyLabel == null ? _exitSelection : null,
          ),
        ]),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(padding, pane ? 14 : 18, padding, 0),
      child: pane
          ? Row(children: [
              Text('会话', style: headingStyle),
              const Spacer(),
              // 设计稿（`*_tablet_wide_4pane.png`）：会话栏右上角是「＋ 新建」文字按钮。
              PiPrimaryButton(
                label: '新建',
                icon: Icons.add,
                expand: false,
                height: 28,
                onTap: _svc.isRunning && !_svc.hasRunBarrier ? _newSession : null,
              ),
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('会话', style: headingStyle),
                  const SizedBox(height: 3),
                  Text('长按会话可多选 · 按工作区（cwd）分组 · 与「在该目录新开 pi」等价 · 列表与聊天页统计同源',
                      style: piText(t, size: 11.5, color: t.text3)),
                ]),
              ),
              const SizedBox(width: 12),
              PiPrimaryButton(
                label: '新建会话',
                icon: Icons.add,
                expand: false,
                height: 34,
                onTap: _svc.isRunning && !_svc.hasRunBarrier ? _newSession : null,
              ),
            ]),
    );
  }

  /// v1.4.4：多选操作条。删除不依赖引擎；导出/克隆/重命名要切会话，引擎未运行则禁用。
  Widget _batchBar(PiTokens t, double padding) {
    final idle = _busyLabel == null && _sel.count > 0 && !_svc.hasRunBarrier;
    return Container(
      decoration: BoxDecoration(
        color: t.bgRaised,
        border: Border(top: BorderSide(color: t.border, width: t.cardBorderWidth)),
      ),
      padding: EdgeInsets.fromLTRB(widget.pane ? 6 : padding, 6, widget.pane ? 6 : padding, 6),
      child: _busyLabel != null
          ? SizedBox(
              height: 46,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: t.accent),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(_busyLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: piText(t, size: 11.5, color: t.text2)),
                ),
              ]),
            )
          : Row(children: [
              _batchAction(t, Icons.delete_outline, '删除', t.errText,
                  idle ? _batchDelete : null),
              _batchAction(t, Icons.download_outlined, '导出', t.text2,
                  idle && _svc.isRunning ? _batchExport : null),
              _batchAction(t, Icons.copy_all_outlined, '克隆', t.text2,
                  idle && _svc.isRunning ? _batchClone : null),
              _batchAction(t, Icons.edit_outlined, '重命名', t.text2,
                  idle && _svc.isRunning ? _batchRename : null),
              if (_sel.count == 1)
                _batchAction(t, Icons.more_horiz, '更多', t.text2,
                    _busyLabel == null && !_svc.hasRunBarrier ? _moreSelected : null),
            ]),
    );
  }

  Widget _batchAction(
      PiTokens t, IconData icon, String label, Color color, VoidCallback? onTap) {
    final c = onTap == null ? t.text3.withValues(alpha: .4) : color;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 46,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 17, color: c),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piText(t, size: 10.5, color: c)),
          ]),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _selectedSessions {
    final files = _sel.files;
    return _sessions.where((s) => files.contains(s['file'] as String? ?? '')).toList();
  }

  void _beginSelection(Map<String, dynamic> s) {
    final file = s['file'] as String? ?? '';
    if (file.isEmpty) return;
    setState(() => _sel.begin(file));
  }

  void _toggleSelect(Map<String, dynamic> s) {
    final file = s['file'] as String? ?? '';
    if (file.isEmpty) return;
    setState(() => _sel.toggle(file));
  }

  void _toggleAll() => setState(() {
        _sel.selectAll(_sessions.map((s) => s['file'] as String? ?? ''));
      });

  void _exitSelection() => setState(_sel.clear);

  /// 单个已选会话的完整菜单入口（保住分叉/继续等单会话动作）。
  Future<void> _moreSelected() async {
    final targets = _selectedSessions;
    if (targets.length != 1) return;
    final did = await _showMenu(targets.first);
    if (!mounted || !did) return;
    _sel.clear();
    await _reload();
  }

  Future<void> _batchDelete() async {
    final targets = _selectedSessions;
    if (targets.isEmpty) return;
    final names =
        targets.take(3).map((s) => '· ${s['title'] ?? '（无标题）'}').join('\n');
    final more = targets.length > 3 ? '\n… 还有 ${targets.length - 3} 个' : '';
    final currentSelected =
        targets.any((s) => s['file'] == _sess.currentSessionFile);
    final ok = await piConfirm(
      context,
      title: '删除选中的 ${targets.length} 个会话？',
      body: '$names$more\n\n'
          '${currentSelected ? '其中包含当前会话，删除后会新建一个空会话。\n' : ''}'
          '操作不可撤销，会话内消息与分支信息一并清除。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busyLabel = '正在删除…');
    var failed = 0;
    for (final s in targets) {
      try {
        await _sess.deleteSession(s['file'] as String);
        _statsFutures.remove(s['file']);
      } catch (_) {
        failed++;
      }
    }
    // 当前会话被删掉时，引擎里还挂着已删除的文件 ⇒ 新建空会话重新锚定。
    if (currentSelected && _svc.isRunning) {
      try {
        await _sess.newSession();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _busyLabel = null);
    _sel.clear();
    await _reload();
    _toast(failed == 0
        ? '已删除 ${targets.length} 个会话'
        : '已删除 ${targets.length - failed} 个，失败 $failed 个');
  }

  /// 批量导出：逐个切过去导出 HTML，打成一个 ZIP 走系统「另存为」。
  /// 为什么不逐个另存：系统 SAF 一次只能保存一个文件，批量会连开 N 个选择器。
  Future<void> _batchExport() async {
    if (!_svc.isRunning) return;
    final targets = _selectedSessions;
    if (targets.isEmpty) return;
    final original = _sess.currentSessionFile;
    final paths = <String>[];
    var failed = 0;
    for (var i = 0; i < targets.length; i++) {
      if (!mounted) return;
      setState(() => _busyLabel = '正在导出 ${i + 1}/${targets.length}…');
      final s = targets[i];
      try {
        final id = (s['id'] as String? ?? '').trim();
        if (id.isEmpty) {
          failed++;
          continue;
        }
        if (s['file'] != _sess.currentSessionFile) {
          await _sess.switchSession(s['file'] as String);
        }
        paths.add(await _sess.exportHtml(id));
      } catch (_) {
        failed++;
      }
    }
    await _restoreCurrent(original);
    String? zipPath;
    if (paths.isNotEmpty) {
      try {
        final archive = Archive();
        for (final p in paths) {
          final f = File(p);
          if (f.existsSync()) {
            archive.addFile(ArchiveFile.bytes(p.split('/').last, f.readAsBytesSync()));
          }
        }
        zipPath = '${File(paths.first).parent.path}/pipocket-exports-'
            '${DateTime.now().millisecondsSinceEpoch}.zip';
        File(zipPath).writeAsBytesSync(ZipEncoder().encodeBytes(archive));
      } catch (_) {
        zipPath = null;
      }
    }
    if (!mounted) return;
    setState(() => _busyLabel = null);
    if (zipPath == null) {
      _toast('导出失败 $failed 个，没有可保存的文件');
      await _reload();
      return;
    }
    final saved = await WorkspaceManager.instance.saveFileViaSaf(
      sourcePath: zipPath,
      suggestedName: zipPath.split('/').last,
      mime: 'application/zip',
    );
    if (!mounted) return;
    final tail = failed > 0 ? '（失败 $failed 个）' : '';
    _toast(saved ? '已导出 ${paths.length} 个会话为 ZIP$tail' : '已导出到 $zipPath$tail');
    await _reload();
  }

  Future<void> _batchClone() async {
    if (!_svc.isRunning) return;
    final targets = _selectedSessions;
    if (targets.isEmpty) return;
    final original = _sess.currentSessionFile;
    var ok = 0, failed = 0;
    for (var i = 0; i < targets.length; i++) {
      if (!mounted) return;
      setState(() => _busyLabel = '正在克隆 ${i + 1}/${targets.length}…');
      try {
        await _sess.switchSession(targets[i]['file'] as String);
        await _sess.cloneSession();
        ok++;
      } catch (_) {
        failed++;
      }
    }
    await _restoreCurrent(original);
    if (!mounted) return;
    setState(() => _busyLabel = null);
    _toast(failed == 0 ? '已克隆 $ok 个会话' : '已克隆 $ok 个，失败 $failed 个');
    await _reload();
  }

  Future<void> _batchRename() async {
    if (!_svc.isRunning) return;
    final targets = _selectedSessions;
    if (targets.isEmpty) return;
    final prefix = await _askPrefix(targets.length);
    if (prefix == null || !mounted) return;
    final original = _sess.currentSessionFile;
    var ok = 0, failed = 0;
    for (var i = 0; i < targets.length; i++) {
      if (!mounted) return;
      setState(() => _busyLabel = '正在重命名 ${i + 1}/${targets.length}…');
      try {
        final title = (targets[i]['title'] as String? ?? '').trim();
        await _sess.renameSession(targets[i]['file'] as String, '$prefix$title',
            backTo: null);
        ok++;
      } catch (_) {
        failed++;
      }
    }
    await _restoreCurrent(original);
    if (!mounted) return;
    setState(() => _busyLabel = null);
    _toast(failed == 0 ? '已重命名 $ok 个会话' : '已重命名 $ok 个，失败 $failed 个');
    await _reload();
  }

  Future<String?> _askPrefix(int count) async {
    final t = PiTokens.of(context);
    final ctrl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final raw = ctrl.text;
          return AlertDialog(
            title: Text('给 $count 个会话加前缀'),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              style: piText(t, size: 13.5, color: t.text),
              decoration: const InputDecoration(hintText: '例如：归档 · '),
              onChanged: (_) => setDialogState(() {}),
              onSubmitted: (x) {
                if (x.trim().isNotEmpty) Navigator.of(ctx).pop(x);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('取消', style: piText(t, size: 13, color: t.text2)),
              ),
              PiPrimaryButton(
                label: '确定',
                expand: false,
                height: 36,
                onTap: raw.trim().isEmpty ? null : () => Navigator.of(ctx).pop(raw),
              ),
            ],
          );
        },
      ),
    );
    ctrl.dispose();
    // 只拒绝空白前缀；保留用户输入的首尾空格（「归档 · 」这种前缀需要尾空格）。
    if (v == null || v.trim().isEmpty) return null;
    return v;
  }

  /// 批量操作后切回原会话（逐个切换的副作用不能留在用户身上）。
  Future<void> _restoreCurrent(String? file) async {
    if (file == null || file.isEmpty || _sess.currentSessionFile == file) return;
    try {
      await _sess.switchSession(file);
    } catch (_) {}
  }

  List<Widget> _buildGroups(PiTokens t, String? current) {
    final out = <Widget>[];
    String? lastCwd;
    for (final s in _sessions) {
      final cwd = (s['cwd'] as String? ?? '').trim();
      if (cwd != lastCwd) {
        lastCwd = cwd;
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
          child: Text.rich(
            _highlight(
              t,
              '工作区 · ${cwd.isEmpty ? '（未知工作区）' : cwd}',
              piText(t, size: 9.5, mono: true, color: t.text3),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ));
      }
      out.add(_item(t, s, current));
    }
    return out;
  }

  Widget _item(PiTokens t, Map<String, dynamic> s, String? current) {
    final file = s['file'] as String? ?? '';
    final active = current != null && file == current;
    final selecting = _sel.active;
    final selected = selecting && _sel.isSelected(file);
    final mtime = s['mtime'] as DateTime?;
    final cwd = (s['cwd'] as String? ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        // 设计稿（`*_tablet_wide_4pane.png` 会话栏）：每个会话是一张**卡片**，
        // 当前会话额外带**左侧强调条** + 主题高亮底，并把「工作区 · <cwd>」行放进卡片内。
        decoration: BoxDecoration(
          // `listActiveBg` 在浅色主题里等于普通卡底色（看不出选中）——按设计稿改用**主题软强调底**，
          // 与左侧 5px 强调条、强调描边一起构成「当前会话」的突出显示。
          color: selected ? t.accentSoft : (active ? (t.dark ? t.bgBubble : t.accentSoft) : t.bgRaised),
          borderRadius: BorderRadius.circular(t.cardRadius),
          border: Border.all(color: selected || active ? t.accent : t.border, width: selected || active ? 1.4 : 1),
          // A13 按稿补绘（18 极光）：稿里**带强调条的选中卡同样有青晕** ⇒ aurora 下不再因 active 置空；
          // 其余 21 套保持原行为（选中卡不投影）。多选勾选卡与 active 同口径。
          boxShadow: t.shadow.isEmpty || ((active || selected) && !t.glowCards) ? null : t.shadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _busyLabel != null || _sess.isBusy
                ? null
                : (selecting ? () => _toggleSelect(s) : () => _continue(s)),
            // v1.4.4：长按进入多选并选中该项（原单会话菜单移到操作条的「更多」）。
            onLongPress: _busyLabel != null
                ? null
                : (selecting ? () => _toggleSelect(s) : () => _beginSelection(s)),
            child: Stack(children: [
              if (active)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 5, color: t.accent),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(active ? 13 : 10, 8, 10, 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (selecting) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        selected ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 18,
                        color: selected ? t.accent : t.text3,
                        semanticLabel: selected ? '已选中' : '未选中',
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text.rich(
                        _highlight(
                          t,
                          s['title'] as String? ?? '（无标题）',
                          piText(t,
                              size: 13,
                              weight: active ? FontWeight.w700 : FontWeight.w500,
                              color: t.text),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      FutureBuilder<SessionStats>(
                        future: _statsFor(file),
                        builder: (context, snap) {
                          final stats = snap.data;
                          final meta = [
                            if (mtime != null) _timeLabel(mtime),
                            if (stats != null) '${stats.totalMessages} 条',
                            if (stats != null) formatCost(stats),
                          ].join(' · ');
                          return Text(
                            meta.isEmpty ? '…' : meta,
                            style: piText(t, size: 11, color: t.text2),
                          );
                        },
                      ),
                      if (active && cwd.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text('工作区 · $cwd',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: piText(t, size: 10.5, mono: true, color: t.text3)),
                      ],
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// 搜索命中高亮（设计 D.5）：accentSoft 底 + accentStrong 字。
  TextSpan _highlight(PiTokens t, String text, TextStyle style) {
    final q = _query.toLowerCase();
    if (q.isEmpty) return TextSpan(text: text, style: style);
    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    var i = 0;
    while (i < text.length) {
      final idx = lower.indexOf(q, i);
      if (idx < 0) {
        spans.add(TextSpan(text: text.substring(i), style: style));
        break;
      }
      if (idx > i) {
        spans.add(TextSpan(text: text.substring(i, idx), style: style));
      }
      spans.add(TextSpan(
        text: text.substring(idx, idx + q.length),
        style: style.copyWith(
          color: t.accentStrong,
          backgroundColor: t.accentSoft,
          fontWeight: FontWeight.w600,
        ),
      ));
      i = idx + q.length;
    }
    return TextSpan(children: spans, style: style);
  }

  static String _timeLabel(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (day == today) return '今天 $hm';
    if (today.difference(day).inDays == 1) return '昨天 $hm';
    return '${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  }

  Future<void> _newSession() async {
    try {
      await _sess.newSession();
      _reload();
    } catch (e) {
      _toast('新建失败：$e');
    }
  }

  Future<void> _continue(Map<String, dynamic> s) async {
    final file = s['file'] as String? ?? '';
    // ISSUE-075：同会话点击是合法 no-op，但**不能静默返回**——否则用户无法区分
    // 「点的是当前会话」与「点了别的会话却没反应」（真机复现的体感就是后者）。
    if (file == _sess.currentSessionFile) {
      _toast('已是当前会话');
      return;
    }
    final title = s['title'] as String? ?? '（无标题）';
    try {
      if (_svc.hasRunBarrier) {
        if (!await confirmStopAndSwitch(context) || !mounted) return;
        await _sess.stopAndSwitchSession(file);
      } else {
        await _sess.switchSession(file);
      }
      _reload();
      // ISSUE-075 真机补充（v1.1.9）：**成功**路径下列表只有「当前行高亮」这一处颜色变化，
      // uiautomator 的 dump 都看不出来 ⇒ 用户体感仍是「点了没反应」。补一条文字反馈；
      // 刻意不跳页，避免改变既有导航语义（是否跳页属产品决策，见 ISSUE-075）。
      if (mounted) _toast('已切换到：$title');
    } catch (e) {
      _toast('切换失败：$e');
    }
  }

  Future<bool> _showMenu(Map<String, dynamic> s) async {
    final t = PiTokens.of(context);
    final action = await piSheet<String>(
      context,
      Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in const [
            ('continue', '继续此会话', Icons.arrow_forward),
            ('rename', '重命名', Icons.edit_outlined),
            ('clone', '克隆', Icons.copy_all_outlined),
            ('fork', '分叉', Icons.call_split),
            ('export', '导出 HTML', Icons.download_outlined),
            ('delete', '删除会话', Icons.delete_outline),
          ])
            ListTile(
              dense: true,
              leading: Icon(e.$3,
                  size: 18, color: e.$1 == 'delete' ? t.errText : t.text2),
              title: Text(e.$2,
                  style: piText(t,
                      size: 13, color: e.$1 == 'delete' ? t.errText : t.text)),
              onTap: () => Navigator.of(context).pop(e.$1),
            ),
        ]),
      ),
    );
    if (action == null || !mounted) return false;
    switch (action) {
      case 'continue':
        await _continue(s);
      case 'rename':
        await _rename(s);
      case 'clone':
        await _clone(s);
      case 'fork':
        await _fork(s);
      case 'export':
        await _export(s);
      case 'delete':
        await _delete(s);
    }
    return true;
  }

  Future<void> _rename(Map<String, dynamic> s) async {
    final t = PiTokens.of(context);
    final ctrl = TextEditingController(text: s['title'] as String? ?? '');
    final name = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名会话'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: piText(t, size: 13.5, color: t.text),
          decoration: const InputDecoration(hintText: '会话名称'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: piText(t, size: 13, color: t.text2)),
          ),
          PiPrimaryButton(
            label: '保存',
            expand: false,
            height: 36,
            onTap: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await _sess.renameSession(s['file'] as String, name,
          backTo: _sess.currentSessionFile);
      _reload();
    } catch (e) {
      _toast('重命名失败：$e');
    }
  }

  Future<void> _clone(Map<String, dynamic> s) async {
    try {
      final wasCurrent = s['file'] == _sess.currentSessionFile;
      if (!wasCurrent) await _sess.switchSession(s['file'] as String);
      await _sess.cloneSession();
      _reload();
    } catch (e) {
      _toast('克隆失败：$e');
    }
  }

  Future<void> _fork(Map<String, dynamic> s) async {
    try {
      final wasCurrent = s['file'] == _sess.currentSessionFile;
      if (!wasCurrent) await _sess.switchSession(s['file'] as String);
      final points = await _sess.forkPoints();
      if (!mounted) return;
      if (points.isEmpty) {
        _toast('没有可分叉的用户消息');
        return;
      }
      final entryId = await piSheet<String>(
        context,
        ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('选择分叉起点')),
          for (final p in points)
            ListTile(
              dense: true,
              title: Text(
                ((p['text'] as String?) ?? '').replaceAll(RegExp(r'\s+'), ' '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
              onTap: () => Navigator.of(context).pop(p['entryId'] as String?),
            ),
        ]),
      );
      if (entryId == null) return;
      await _sess.forkFrom(entryId);
      _reload();
    } catch (e) {
      _toast('分叉失败：$e');
    }
  }

  Future<void> _export(Map<String, dynamic> s) async {
    try {
      final path = await _sess.exportHtml(s['id'] as String? ?? '');
      final saved = await WorkspaceManager.instance.saveFileViaSaf(
        sourcePath: path,
        suggestedName: path.split('/').last,
        mime: 'text/html',
      );
      _toast(saved ? '已保存到你选择的位置' : '已取消保存；文件仍在：$path');
    } catch (e) {
      _toast('导出失败：$e');
    }
  }

  Future<void> _delete(Map<String, dynamic> s) async {
    final ok = await piConfirm(
      context,
      title: '删除这个会话？',
      body: '将删除 ${s['file']} 及其索引记录。操作不可撤销，会话内消息与分支信息一并清除。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    try {
      await _sess.deleteSession(s['file'] as String);
      _statsFutures.remove(s['file']);
      _reload();
    } catch (e) {
      _toast('删除失败：$e');
    }
  }

  void _toast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }
}
