// Play FGS 合规（v1.4.3）：Android 13+ 必须请求 POST_NOTIFICATIONS，
// 否则前台 Service 的常驻通知不可见，违反「前台服务须有可见通知」的政策预期。
//
// 判定逻辑在 notification_permission_policy.dart（纯 dart，可测）；
// 本文件只做平台侧的「读状态 / 发起请求」两件薄事。
import 'package:flutter/services.dart';

import 'notification_permission_policy.dart';

const MethodChannel _fgChannel = MethodChannel('pipocket/engine_fg');

/// 引擎启动后调用：未授权时弹一次系统权限框。
/// 失败只影响通知可见性，不得影响引擎运行（因此吞掉平台异常）。
Future<void> ensureNotificationPermission() async {
  try {
    final state = await _fgChannel
        .invokeMethod<Map<dynamic, dynamic>>('notificationState');
    final sdk = (state?['sdkInt'] as num?)?.toInt() ?? 0;
    final granted = state?['granted'] as bool? ?? true;
    if (!shouldRequestNotificationPermission(sdkInt: sdk, granted: granted)) {
      return;
    }
    await _fgChannel.invokeMethod<bool>('requestNotificationPermission');
  } on PlatformException {
    // 用户拒绝/系统异常：引擎照常运行，引擎页仍显示真实状态。
  } on MissingPluginException {
    // 非 Android 或测试环境：无此通道。
  }
}
