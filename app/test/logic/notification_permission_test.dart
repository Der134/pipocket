// Play FGS 合规（v1.4.3）：通知权限请求判定。
//
// 判据：Android 13+（API 33）且尚未授权时才请求 POST_NOTIFICATIONS；
// 低于 33 的系统没有该运行时权限，已授权则不再打扰。
//
// 运行：dart run app/test/logic/notification_permission_test.dart

import '../../lib/notification_permission_policy.dart';

int failures = 0;
void check(bool ok, String label) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label');
  }
}

void main() {
  check(!shouldRequestNotificationPermission(sdkInt: 24, granted: false),
      'API 24 不需要请求（无该权限）');
  check(!shouldRequestNotificationPermission(sdkInt: 32, granted: false),
      'API 32 不需要请求（Android 12）');
  check(shouldRequestNotificationPermission(sdkInt: 33, granted: false),
      'API 33 + 未授权 ⇒ 请求');
  check(shouldRequestNotificationPermission(sdkInt: 36, granted: false),
      'API 36 + 未授权 ⇒ 请求');
  check(!shouldRequestNotificationPermission(sdkInt: 33, granted: true),
      'API 33 + 已授权 ⇒ 不再请求');
  check(!shouldRequestNotificationPermission(sdkInt: 36, granted: true),
      'API 36 + 已授权 ⇒ 不再请求');

  if (failures > 0) {
    print('逻辑测试失败：$failures 项');
    throw StateError('notification_permission_test failed');
  }
  print('逻辑测试：全部通过');
}
