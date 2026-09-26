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

void requestTab(int tab, {String? settingsGroup}) {
  shellRequest.value = ShellRequest(tab: tab, settingsGroup: settingsGroup);
}

const tabEngine = 0;
const tabSessions = 1;
const tabChat = 2;
const tabSettings = 3;
