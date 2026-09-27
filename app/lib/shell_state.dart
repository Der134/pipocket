/// Shell 级导航请求（跨 Tab 跳转：错误卡动作路由 → 供应商/网络设置等）。
library;

import 'package:flutter/foundation.dart';

class ShellRequest {
  const ShellRequest({required this.tab, this.settingsGroup});
  final int tab;

  /// 设置页二级分组（模型/网络/供应商凭证…），设置页消费后清空。
  final String? settingsGroup;
}

final shellRequest = ValueNotifier<ShellRequest?>(null);

/// 当前激活 Tab（Shell 切换时更新）。常驻页面（IndexedStack）可监听它，
/// 在被切回时重载跨页共享的偏好（如「流式中发送（记忆）」）。
final activeTab = ValueNotifier<int>(tabChat);

void requestTab(int tab, {String? settingsGroup}) {
  shellRequest.value = ShellRequest(tab: tab, settingsGroup: settingsGroup);
}

const tabEngine = 0;
const tabSessions = 1;
const tabChat = 2;
const tabSettings = 3;
