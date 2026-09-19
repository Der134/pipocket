/// PiPocket 静态壳：NavigationRail 平板布局 + 四页切换。
/// 全部为假数据静态页（批次2），批次3 按依赖逐页接入桥接。
library;

import 'package:flutter/material.dart';
import 'data.dart';
import 'pages.dart';
import 'theme.dart';
import 'widgets.dart';

void main() => runApp(const PiPocketApp());

class PiPocketApp extends StatefulWidget {
  const PiPocketApp({super.key});
  static final ValueNotifier<AppStyle> style = ValueNotifier(AppStyle.terminal); // 临时默认 B，待用户选定
  @override
  State<PiPocketApp> createState() => _PiPocketAppState();
}

class _PiPocketAppState extends State<PiPocketApp> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: PiPocketApp.style,
      builder: (context, style, _) {
        final palette = paletteOf(style);
        return PaletteScope(
          palette: palette,
          child: MaterialApp(
            title: 'PiPocket',
            debugShowCheckedModeBanner: false,
            theme: palette.theme(),
            home: const Shell(),
          ),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  static const _titles = ['引擎', '会话', '聊天', '设置'];

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final pages = [const ConnectPage(), const SessionsPage(), const ChatPage(), const SettingsPage()];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(_titles[_index], style: TextStyle(color: p.onSurface, fontSize: 18)),
        actions: [
          const Padding(padding: EdgeInsets.only(right: 10), child: Center(child: StatusDot(color: Color(0xFF3FB950)))),
          IconButton(
            tooltip: '切换预览风格（批次2 选定后移除）',
            icon: Icon(Icons.style_outlined, color: p.onSurfaceDim),
            onPressed: () => _pickStyle(context),
          ),
        ],
      ),
      body: Row(children: [
        NavigationRail(
          backgroundColor: p.surfaceAlt,
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          labelType: NavigationRailLabelType.all,
          destinations: const [
            NavigationRailDestination(icon: Icon(Icons.bolt_outlined), selectedIcon: Icon(Icons.bolt), label: Text('引擎')),
            NavigationRailDestination(icon: Icon(Icons.history), selectedIcon: Icon(Icons.history_edu), label: Text('会话')),
            NavigationRailDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: Text('聊天')),
            NavigationRailDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: Text('设置')),
          ],
        ),
        Expanded(child: pages[_index]),
      ]),
    );
  }

  void _pickStyle(BuildContext context) {
    final current = PiPocketApp.style.value;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('预览风格（A2 未锁定，选定后生效）')),
          for (final s in AppStyle.values)
            ListTile(
              title: Text(switch (s) {
                AppStyle.terminal => 'B 终端 Terminal（当前默认）',
                AppStyle.paper => 'A 暖纸 Paper',
                AppStyle.materialYou => 'C Material You',
              }),
              trailing: s == current ? const Icon(Icons.check) : null,
              onTap: () {
                PiPocketApp.style.value = s;
                Navigator.pop(ctx);
              },
            ),
        ]),
      ),
    );
  }
}

/// 聊天页（静态）：消息流由块组装 —— 用户气泡 / 思考卡 / 工具卡 / 正文。
class ChatPage extends StatelessWidget {
  const ChatPage({super.key});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        child: Row(children: [
          const ModelChip(label: 'deepseek-v4-pro · high ▾', selected: true),
          const SizedBox(width: 8),
          const ModelChip(label: 'steer ▾'),
          const Spacer(),
          Text('压缩 · 导出', style: TextStyle(fontSize: 12, color: p.onSurfaceDim)),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          children: [
            for (final m in fakeMessages) ...[
              if (m.role == 'user')
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 520),
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(p.radius),
                            topRight: Radius.circular(p.radius),
                            bottomLeft: Radius.circular(p.radius),
                            bottomRight: const Radius.circular(4))),
                    child: Text(m.blocks.first.text!, style: TextStyle(fontSize: 14.5, color: p.onSurface, height: 1.6)),
                  ),
                )
              else
                for (final b in m.blocks)
                  switch (b.kind) {
                    BlockKind.thinking => ThinkingCard(text: b.text!, seconds: b.seconds),
                    BlockKind.tool => ToolCallCard(toolName: b.toolName!, args: b.args!, output: b.output!, seconds: b.seconds),
                    BlockKind.text => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(b.text!, style: TextStyle(fontSize: 15, height: 1.75, color: p.onSurface)),
                      ),
                  },
              const SizedBox(height: 10),
            ],
            const ContextBar(),
          ],
        ),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: Row(children: [
            Expanded(
              child: TextField(
                style: TextStyle(color: p.onSurface, fontSize: 14),
                decoration: InputDecoration(
                  hintText: '发送消息…（流式中：接管 / 追加）',
                  hintStyle: TextStyle(color: p.onSurfaceDim, fontSize: 13),
                  filled: true,
                  fillColor: p.surfaceAlt,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(p.radius + 4), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.filled(icon: const Icon(Icons.send), color: p.scaffold, onPressed: () {}),
          ]),
        ),
      ),
    ]);
  }
}
