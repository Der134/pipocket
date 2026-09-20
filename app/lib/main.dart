/// PiPocket 壳：NavigationRail 平板布局 + 四页切换 + 主题状态（亮度×种子色）。
/// 聊天页已真实接线（ISSUE-019），其余页按依赖逐页接入引擎。
library;

import 'dart:ui';

import 'package:flutter/material.dart';

import 'chat_page.dart';
import 'pages.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  themeNotifier.value = await ThemeConfig.load();
  runApp(const PiPocketApp());
}

class PiPocketApp extends StatefulWidget {
  const PiPocketApp({super.key});

  @override
  State<PiPocketApp> createState() => _PiPocketAppState();
}

class _PiPocketAppState extends State<PiPocketApp> {
  @override
  void initState() {
    super.initState();
    // 跟随系统模式需要响应系统亮度切换
    PlatformDispatcher.instance.onPlatformBrightnessChanged = () => setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: themeNotifier,
      builder: (context, cfg, _) {
        final palette = buildPalette(cfg.mode, cfg.seed, PlatformDispatcher.instance.platformBrightness);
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
          const SizedBox(width: 10),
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
}
