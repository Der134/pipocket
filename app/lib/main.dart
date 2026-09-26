/// PiPocket 壳 v2：四档自适应（手机 / 手机横屏 / 平板竖屏 / 平板横屏四栏）
/// + 自绘 PiRail/PiBottomNav + IndexedStack 保留页状态 + edge-to-edge。
library;

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chat_page.dart';
import 'engine_service.dart';
import 'extension_ui_host.dart';
import 'settings_page.dart';
import 'shell_state.dart';
import 'theme.dart';
import 'ui/engine_page.dart';
import 'ui/nav.dart';
import 'ui/panes.dart';
import 'ui/sessions_page.dart';
import 'workspace_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  themeNotifier.value = await ThemeConfig.load();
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
    PlatformDispatcher.instance.onPlatformBrightnessChanged = () => setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: themeNotifier,
      builder: (context, cfg, _) {
        final tokens = cfg.tokens(PlatformDispatcher.instance.platformBrightness);
        return PaletteScope(
          palette: Palette(tokens),
          child: MaterialApp(
            title: tokens.isWarm ? 'PiPoC' : 'PiPoG',
            debugShowCheckedModeBanner: false,
            theme: buildThemeData(tokens),
            navigatorKey: rootNavigatorKey,
            builder: (context, child) => ExtensionUiHost(child: child!),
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
  int _index = 2;
  static const _native = MethodChannel('pipocket/native');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    EngineService.instance.autoResumeIfNeeded();
    shellRequest.addListener(_onShellRequest);
  }

  void _onShellRequest() {
    final r = shellRequest.value;
    if (r == null || !mounted) return;
    setState(() => _index = r.tab);
    // settingsGroup 由设置页自行消费后清空，这里不重置整个请求。
  }

  @override
  void dispose() {
    shellRequest.removeListener(_onShellRequest);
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
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final size = MediaQuery.sizeOf(context);
    final density = resolveDensity(size.width, size.height);

    // 页面常驻（IndexedStack）：切 Tab 不重建，聊天流/滚动位置保留。
    final pages = <Widget>[
      const EnginePage(),
      const SessionsPage(),
      density == PiDensity.wide ? const WideChatRow() : const ChatPage(),
      const SettingsPage(),
    ];

    final Widget body = switch (density) {
      PiDensity.phone => Column(children: [
          Expanded(child: IndexedStack(index: _index, children: pages)),
          PiBottomNav(index: _index, onSelect: (i) => setState(() => _index = i)),
        ]),
      PiDensity.phoneLandscape => Row(children: [
          PiRail(
            index: _index,
            iconOnly: true,
            onSelect: (i) => setState(() => _index = i),
          ),
          Expanded(child: IndexedStack(index: _index, children: pages)),
        ]),
      PiDensity.tablet => Row(children: [
          PiRail(
            index: _index,
            version: _version,
            onSelect: (i) => setState(() => _index = i),
          ),
          Expanded(child: IndexedStack(index: _index, children: pages)),
        ]),
      PiDensity.wide => Row(children: [
          PiRail(
            index: _index,
            version: _version,
            onSelect: (i) => setState(() => _index = i),
          ),
          Expanded(child: IndexedStack(index: _index, children: pages)),
        ]),
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: t.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _moveToBack();
        },
        child: Scaffold(
          backgroundColor: t.bg,
          // ColorOS 横屏不触发 Scaffold 的 IME 缩放（实测输入区被键盘盖住）：
          // 关闭全局缩放，由聊天页底部自己消费 viewInsets（见 chat_page）。
          resizeToAvoidBottomInset: false,
          body: SafeArea(top: true, bottom: false, child: body),
        ),
      ),
    );
  }

  static const _version = 'v1.1.0';
}
