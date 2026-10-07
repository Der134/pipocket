/// 平板横屏四栏（≥1101dp）：会话列 + 聊天 + 引擎面板。
library;

import 'package:flutter/material.dart';

import '../chat_page.dart';
import '../theme.dart';
import 'engine_page.dart';
import 'sessions_page.dart';
import 'theme_effects.dart';

class WideChatRow extends StatelessWidget {
  const WideChatRow({super.key, required this.chatKey});

  /// 由 Shell 传入的 ChatPage 全局 key（ISSUE-064）：平板旋转切密度时
  /// 让 ChatPage 的 State 被搬移而不是重建，附件/流式状态不丢。
  final Key chatKey;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Row(children: [
      PiPaneSurface(
        color: t.bgSide,
        border: Border(right: BorderSide(color: t.border)),
        child: const SizedBox(width: 272, child: SessionsPane()),
      ),
      Expanded(child: ChatPage(key: chatKey)),
      PiPaneSurface(
        color: t.bgPanel,
        border: Border(left: BorderSide(color: t.border)),
        child: const SizedBox(width: 296, child: EnginePane()),
      ),
    ]);
  }
}
