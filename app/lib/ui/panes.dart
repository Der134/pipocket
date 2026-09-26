/// 平板横屏四栏（≥1101dp）：会话列 + 聊天 + 引擎面板。
library;

import 'package:flutter/material.dart';

import '../chat_page.dart';
import '../theme.dart';
import 'engine_page.dart';
import 'sessions_page.dart';

class WideChatRow extends StatelessWidget {
  const WideChatRow({super.key});

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Row(children: [
      Container(
        width: 272,
        decoration: BoxDecoration(
          color: t.bgSide,
          border: Border(right: BorderSide(color: t.border)),
        ),
        child: const SessionsPane(),
      ),
      const Expanded(child: ChatPage()),
      Container(
        width: 296,
        decoration: BoxDecoration(
          color: t.bgPanel,
          border: Border(left: BorderSide(color: t.border)),
        ),
        child: const EnginePane(),
      ),
    ]);
  }
}
