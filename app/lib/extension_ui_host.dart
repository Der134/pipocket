/// ISSUE-056：扩展 UI 全局宿主，挂在 MaterialApp.builder 上。
/// 为什么不能挂在页面级订阅：对话框是引擎侧阻塞等待应答的，用户此刻可能停在
/// 会话页/设置页/引擎页 —— 页面没建 → 没人回 → agent 原地挂死。
/// 应答统一走 EngineService.replyExtensionUi（独立 stdin 帧，不套 rpc()）。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'engine_service.dart';
import 'extension_ui.dart';
import 'widgets.dart';

/// 根 Navigator 的 key：宿主与引擎侧事件共用，全 Tab 可达。
final rootNavigatorKey = GlobalKey<NavigatorState>();

class ExtensionUiHost extends StatefulWidget {
  const ExtensionUiHost({super.key, required this.child});
  final Widget child;

  @override
  State<ExtensionUiHost> createState() => _ExtensionUiHostState();
}

class _ExtensionUiHostState extends State<ExtensionUiHost> {
  late final StreamSubscription<ExtUiRequest> _sub;

  @override
  void initState() {
    super.initState();
    _sub = EngineService.instance.extensionUi.listen(_onRequest);
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;

  void _onRequest(ExtUiRequest r) {
    if (!mounted) return;
    switch (r) {
      case SelectRequest s:
        _select(s);
      case ConfirmRequest c:
        _confirm(c);
      case InputRequest i:
        _input(i, multiline: false);
      case EditorRequest e:
        _editor(e);
      case NotifyRequest n:
        _notify(n);
      // setStatus/setWidget/setTitle/set_editor_text：状态已落 bridge，
      // 上屏呈现按 issue 分期留待下一轮（引擎页「扩展状态」卡）。
      default:
        break;
    }
  }

  NavigatorState? get _nav => rootNavigatorKey.currentState;

  Future<void> _select(SelectRequest r) async {
    final nav = _nav;
    if (nav == null) return;
    final ctx = nav.context;
    final value = await showModalBottomSheet<String>(
      context: ctx,
      builder: (bc) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (r.title != null)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(r.title!, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            for (final opt in r.options)
              ListTile(
                title: Text(opt, style: const TextStyle(fontSize: 14)),
                onTap: () => Navigator.pop(bc, opt),
              ),
            ListTile(
              title: Text('取消', style: TextStyle(fontSize: 14, color: PaletteScope.of(ctx).onSurfaceDim)),
              onTap: () => Navigator.pop(bc),
            ),
          ],
        ),
      ),
    );
    await EngineService.instance
        .replyExtensionUi(r.id, value == null ? r.cancelPayload : {'value': value});
  }

  Future<void> _confirm(ConfirmRequest r) async {
    final nav = _nav;
    if (nav == null) return;
    final ok = await showDialog<bool>(
      context: nav.context,
      builder: (bc) => AlertDialog(
        title: r.title == null ? null : Text(r.title!, style: const TextStyle(fontSize: 15.5)),
        content: r.message == null ? null : Text(r.message!, style: const TextStyle(fontSize: 14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(bc, false), child: const Text('否')),
          FilledButton(onPressed: () => Navigator.pop(bc, true), child: const Text('是')),
        ],
      ),
    );
    await EngineService.instance
        .replyExtensionUi(r.id, {'confirmed': ok == true});
  }

  Future<void> _input(InputRequest r, {bool multiline = false, String? prefill}) async {
    final nav = _nav;
    if (nav == null) return;
    final value = await showDialog<String>(
      context: nav.context,
      builder: (bc) => _InputDialog(
        title: r.title,
        placeholder: r.placeholder,
        multiline: multiline,
        initialText: prefill ?? '',
        onCancel: () => Navigator.pop(bc),
        onSend: (text) => Navigator.pop(bc, text),
      ),
    );
    await EngineService.instance.replyExtensionUi(
        r.id, value == null ? r.cancelPayload : {'value': value});
  }

  Future<void> _editor(EditorRequest r) =>
      _input(InputRequest(r.id, r.frame, r.title, null), multiline: true, prefill: r.prefill);

  void _notify(NotifyRequest r) {
    final nav = _nav;
    if (nav == null) return;
    final p = PaletteScope.of(nav.context);
    final color = switch (r.notifyType) {
      'error' => p.danger,
      'warning' => p.warn,
      _ => null,
    };
    ScaffoldMessenger.of(nav.context).showSnackBar(SnackBar(
      content: Text(r.message, style: TextStyle(fontSize: 13.5, color: color)),
      duration: const Duration(seconds: 3),
    ));
  }
}

/// controller 与弹窗路由同寿命，避免退场动画期间访问已释放的 controller。
class _InputDialog extends StatefulWidget {
  const _InputDialog({
    required this.title,
    required this.placeholder,
    required this.multiline,
    required this.initialText,
    required this.onCancel,
    required this.onSend,
  });

  final String? title;
  final String? placeholder;
  final bool multiline;
  final String initialText;
  final VoidCallback onCancel;
  final ValueChanged<String> onSend;

  @override
  State<_InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<_InputDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: widget.title == null ? null : Text(widget.title!, style: const TextStyle(fontSize: 15.5)),
        content: TextField(
          controller: _ctrl,
          autofocus: true,
          maxLines: widget.multiline ? 8 : 1,
          minLines: widget.multiline ? 4 : 1,
          decoration: InputDecoration(hintText: widget.placeholder),
        ),
        actions: [
          TextButton(onPressed: widget.onCancel, child: const Text('取消')),
          FilledButton(onPressed: () => widget.onSend(_ctrl.text), child: const Text('发送')),
        ],
      );
}
