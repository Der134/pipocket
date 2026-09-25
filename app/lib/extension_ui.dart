/// ISSUE-056：RPC `extension_ui_request` 子协议的纯逻辑桥。
/// 协议依据 0.87.1 包内 docs/rpc-extension-ui.md：
/// 对话框类（select/confirm/input/editor）发帧后引擎侧阻塞等回执；
/// fire-and-forget 类（notify/setStatus/setWidget/setTitle/set_editor_text）不回。
/// 本文件不 import Flutter，可脱离 App 单测（test/logic/extension_ui_test.dart）。
library;

import 'dart:async';

sealed class ExtUiRequest {
  const ExtUiRequest(this.id, this.frame);
  final String id;

  /// 原始帧，供 EngineLog 落盘排查（ISSUE-034 约定）。
  final Map<String, dynamic> frame;

  String get method;
  bool get needsReply;

  /// 回执 payload 三选一构造：value / confirmed / cancelled。
  Map<String, dynamic> get cancelPayload => {'cancelled': true};
}

class SelectRequest extends ExtUiRequest {
  SelectRequest(super.id, super.frame, this.title, this.options);
  final String? title;
  final List<String> options;
  @override
  String get method => 'select';
  @override
  bool get needsReply => true;
}

class ConfirmRequest extends ExtUiRequest {
  ConfirmRequest(super.id, super.frame, this.title, this.message);
  final String? title;
  final String? message;
  @override
  String get method => 'confirm';
  @override
  bool get needsReply => true;
}

class InputRequest extends ExtUiRequest {
  InputRequest(super.id, super.frame, this.title, this.placeholder);
  final String? title;
  final String? placeholder;
  @override
  String get method => 'input';
  @override
  bool get needsReply => true;
}

class EditorRequest extends ExtUiRequest {
  EditorRequest(super.id, super.frame, this.title, this.prefill);
  final String? title;
  final String? prefill;
  @override
  String get method => 'editor';
  @override
  bool get needsReply => true;
}

class NotifyRequest extends ExtUiRequest {
  NotifyRequest(super.id, super.frame, this.message, this.notifyType);
  final String message;

  /// info | warning | error，缺省 info。
  final String notifyType;
  @override
  String get method => 'notify';
  @override
  bool get needsReply => false;
}

class SetStatusRequest extends ExtUiRequest {
  SetStatusRequest(super.id, super.frame, this.statusKey, this.statusText);
  final String statusKey;

  /// null = 清除该键（协议：字段缺省即清除）。
  final String? statusText;
  @override
  String get method => 'setStatus';
  @override
  bool get needsReply => false;
}

class SetWidgetRequest extends ExtUiRequest {
  SetWidgetRequest(super.id, super.frame, this.widgetLines, this.widgetPlacement);
  final List<String>? widgetLines;

  /// aboveEditor | belowEditor（协议默认 aboveEditor）。
  final String widgetPlacement;
  @override
  String get method => 'setWidget';
  @override
  bool get needsReply => false;
}

class SetTitleRequest extends ExtUiRequest {
  SetTitleRequest(super.id, super.frame, this.title);
  final String? title;
  @override
  String get method => 'setTitle';
  @override
  bool get needsReply => false;
}

class SetEditorTextRequest extends ExtUiRequest {
  SetEditorTextRequest(super.id, super.frame, this.text);
  final String text;
  @override
  String get method => 'set_editor_text';
  @override
  bool get needsReply => false;
}

class ExtensionUiBridge {
  final _ctrl = StreamController<ExtUiRequest>.broadcast();
  Stream<ExtUiRequest> get stream => _ctrl.stream;

  /// 等回执的对话框请求，键 = 引擎侧 UUID。
  final Map<String, ExtUiRequest> pending = {};

  /// fire-and-forget 的落点状态，供引擎页/聊天页稍后呈现。
  final Map<String, String> statusText = {};
  final Map<String, List<String>> widgets = {};
  String? lastTitle;
  String? editorText;

  /// 解析并登记一帧。非本协议帧返回 null（调用方继续走 events 广播）。
  /// 未知 method 返回 unknown 也吞掉不崩 —— 升级后 pi 加新 method 不能把 App 拖死。
  ExtUiRequest? handle(Map<String, dynamic> obj) {
    if (obj['type'] != 'extension_ui_request') return null;
    final r = parse(obj);
    if (r == null) return null;
    if (r.needsReply) {
      pending[r.id] = r;
    } else {
      _apply(r);
    }
    _ctrl.add(r);
    return r;
  }

  static ExtUiRequest? parse(Map<String, dynamic> obj) {
    final id = obj['id'];
    if (id is! String || id.isEmpty) return null;
    switch (obj['method']) {
      case 'select':
        return SelectRequest(id, obj, obj['title'] as String?,
            (obj['options'] as List?)?.map((e) => e.toString()).toList() ?? const []);
      case 'confirm':
        return ConfirmRequest(id, obj, obj['title'] as String?, obj['message'] as String?);
      case 'input':
        return InputRequest(id, obj, obj['title'] as String?, obj['placeholder'] as String?);
      case 'editor':
        return EditorRequest(id, obj, obj['title'] as String?, obj['prefill'] as String?);
      case 'notify':
        return NotifyRequest(id, obj, obj['message'] as String? ?? '',
            obj['notifyType'] as String? ?? 'info');
      case 'setStatus':
        return SetStatusRequest(id, obj, obj['statusKey'] as String? ?? 'default',
            obj['statusText'] as String?);
      case 'setWidget':
        return SetWidgetRequest(
            id,
            obj,
            (obj['widgetLines'] as List?)?.map((e) => e.toString()).toList(),
            obj['widgetPlacement'] as String? ?? 'aboveEditor');
      case 'setTitle':
        return SetTitleRequest(id, obj, obj['title'] as String?);
      case 'set_editor_text':
        return SetEditorTextRequest(id, obj, obj['text'] as String? ?? '');
      default:
        return null; // 未知 method：容错吞掉（见文件头注释）
    }
  }

  void _apply(ExtUiRequest r) {
    switch (r) {
      case SetStatusRequest k:
        if (k.statusText == null) {
          statusText.remove(k.statusKey);
        } else {
          statusText[k.statusKey] = k.statusText!;
        }
      case SetWidgetRequest w:
        if (w.widgetLines == null) {
          widgets.remove(w.widgetPlacement);
        } else {
          widgets[w.widgetPlacement] = w.widgetLines!;
        }
      case SetTitleRequest t:
        lastTitle = t.title;
      case SetEditorTextRequest e:
        editorText = e.text;
      default:
        break; // notify 无状态，流上呈现即可
    }
  }

  /// 组一帧 `extension_ui_response`；请求不存在（已答/已取消）返回 null。
  Map<String, dynamic>? reply(String id, Map<String, dynamic> payload) {
    if (pending.remove(id) == null) return null;
    return {'type': 'extension_ui_response', 'id': id, ...payload};
  }

  Map<String, dynamic>? cancel(String id) =>
      reply(id, {'cancelled': true});

  /// 引擎停止/崩溃自愈前调用：所有未答对话框统一回 cancelled，
  /// 否则扩展侧的 await 永远挂着（协议文档明示 input/editor 无超时会永久等）。
  /// ISSUE-059 #4：同时清掉落点状态 —— 新引擎还没跑，卡片不能还显示上一轮
  /// 扩展的 setStatus/setWidget/setTitle 回显（会让人以为新引擎里又跑了一次）。
  List<Map<String, dynamic>> cancelAll() {
    final out = pending.values.map((r) => {'type': 'extension_ui_response', 'id': r.id, 'cancelled': true}).toList();
    pending.clear();
    statusText.clear();
    widgets.clear();
    lastTitle = null;
    editorText = null;
    return out;
  }

  void dispose() => _ctrl.close();
}
