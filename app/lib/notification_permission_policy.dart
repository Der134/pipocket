// Play FGS 合规（v1.4.3）：通知权限请求的纯判定（无 Flutter 依赖，可纯 dart 测试）。
//
// Android 13（API 33）起才有 POST_NOTIFICATIONS 运行时权限。
// 低版本无需请求；已授权则不再打扰用户。
bool shouldRequestNotificationPermission({
  required int sdkInt,
  required bool granted,
}) =>
    sdkInt >= 33 && !granted;
