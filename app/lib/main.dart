/// PiPocket 壳：NavigationRail 平板布局 + 四页切换 + 主题状态（亮度×种子色）。
/// 聊天页已真实接线（ISSUE-019），其余页按依赖逐页接入引擎。
library;

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chat_page.dart';
import 'engine_service.dart';
import 'pages.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'widgets.dart';
import 'workspace_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  themeNotifier.value = await ThemeConfig.load();
  // ISSUE-029：启动时把用户选的工作区灌给引擎，否则会退回 App 私有目录。
  // 失败不阻塞启动（比如 shared_preferences 出问题）——用默认目录仍可用。
  try {
    final saved = await WorkspaceManager.instance.currentPath();
    if (saved != null && saved.isNotEmpty) {
      EngineService.instance.cwdOverride = saved;
    }
  } catch (_) {}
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

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _index = 0;
  static const _titles = ['引擎', '会话', '聊天', '设置'];

  // ISSUE-030：返回键退后台，不退出 Activity。
  // 为什么必须拦在根页面：Activity 一旦销毁，Flutter engine 跟着销毁，
  // Dart 会清理自己派生的 pi 子进程 → 引擎死、通知还挂着（ISSUE-027 幻觉状态）。
  // canPop:false 只拦"根页面无路可退"的情况；对话框/二级页在栈顶，先消费返回，不受影响。
  static const _native = MethodChannel('pipocket/native');

  @override
  void initState() {
    super.initState();
    // ISSUE-031：回前台对账——后台放久了回来，UI 不能还是离开时的快照
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      EngineService.instance.reconcile();
    }
  }

  Future<void> _moveToBack() async {
    try {
      await _native.invokeMethod('moveTaskToBack');
    } catch (_) {
      // 原生通道偶发不可用时不吞交互：退而求其次让系统走默认行为。
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final pages = [const ConnectPage(), const SessionsPage(), const ChatPage(), const SettingsPage()];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _moveToBack();
      },
      child: Scaffold(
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
      ),
    );
  }
}
