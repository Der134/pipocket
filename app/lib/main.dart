/// PiPocket 壳 v2：四档自适应（手机 / 手机横屏 / 平板竖屏 / 平板横屏四栏）
/// + 自绘 PiRail/PiBottomNav + IndexedStack 保留页状态 + edge-to-edge。
library;

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_version.dart';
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
import 'ui/theme_effects.dart';
import 'ui/theme_signature.dart';
import 'workspace_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PiFps.start(); // 实测帧率（遥测条 `xx 帧/秒` / `xx FPS` 用真实值，不用设计稿演示值）
  themeNotifier.value = await ThemeConfig.load();
  try {
    final ws = WorkspaceManager.instance;
    final saved = await ws.currentPath();
    if (saved != null && saved.isNotEmpty) {
      // 上架合规迁移（2026-10-20）：旧版的 /sdcard 工作区在新版权限下可能已不可读。
      // 可用就沿用；不可用则切回 App 专属目录并留痕，由引擎页提示重新导入。
      if (await ws.validate(saved) == null) {
        EngineService.instance.cwdOverride = saved;
      } else {
        final fallback = await ws.defaultPath();
        await ws.setCurrentPath(fallback);
        await ws.markLegacyPath(saved);
        EngineService.instance.cwdOverride = fallback;
      }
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
            title: tokens.isOfficial
                ? (tokens.spec.id == 'pipoc' ? 'PiPoC' : 'PiPoG')
                : 'PiPocket · ${tokens.spec.nameZh}',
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

  /// ISSUE-064：平板旋转（854dp↔1280dp）会让 slot 2 在 `ChatPage` 与
  /// `WideChatRow`（内含 ChatPage）之间换 widget 类型 → State 整棵重建：
  /// 未发送的附件、`/` 命令回显、流式中的停止按钮、模型 chip 全丢。
  /// 同一个 GlobalKey 挂在两处的 ChatPage 上，Flutter 会**搬移**而非重建。
  final GlobalKey _chatKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    EngineService.instance.setAppForeground(
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);
    EngineService.instance.autoResumeIfNeeded();
    shellRequest.addListener(_onShellRequest);
  }

  void _onShellRequest() {
    final r = shellRequest.value;
    if (r == null || !mounted) return;
    _select(r.tab);
    // settingsGroup 由设置页自行消费后清空，这里不重置整个请求。
  }

  void _select(int i) {
    activeTab.value = i;
    setState(() => _index = i);
  }

  @override
  void dispose() {
    shellRequest.removeListener(_onShellRequest);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    EngineService.instance.setAppForeground(state == AppLifecycleState.resumed);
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
      density == PiDensity.wide
          ? WideChatRow(chatKey: _chatKey)
          : ChatPage(key: _chatKey),
      const SettingsPage(),
    ];

    final Widget body = switch (density) {
      // 键盘弹起时**底部导航不占位**（2026-10-12 用户手机实测报障「打字时输入框离键盘太高」）：
      // 壳层是 Column(Expanded(页面), PiBottomNav)，而聊天页底部又按 `viewInsets.bottom` 把输入区整体上移
      // ⇒ 若导航条仍占 66dp，输入区会在「已缩短的可用高度」里再上移一次，多出一个导航条高度的空隙。
      // 隐藏后输入框直接贴键盘（与 `resizeToAvoidBottomInset: false` 的既有约定一致：IME 只由聊天页消费一次）。
      PiDensity.phone => Column(children: [
          Expanded(child: IndexedStack(index: _index, children: pages)),
          if (MediaQuery.viewInsetsOf(context).bottom == 0)
            PiBottomNav(index: _index, onSelect: _select),
        ]),
      PiDensity.phoneLandscape => Row(children: [
          PiRail(
            index: _index,
            iconOnly: true,
            onSelect: _select,
          ),
          Expanded(child: IndexedStack(index: _index, children: pages)),
        ]),
      PiDensity.tablet => Row(children: [
          PiRail(
            index: _index,
            version: _version,
            onSelect: _select,
          ),
          Expanded(child: IndexedStack(index: _index, children: pages)),
        ]),
      PiDensity.wide => Row(children: [
          PiRail(
            index: _index,
            version: _version,
            onSelect: _select,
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
          body: SafeArea(
            top: true,
            bottom: false,
            child: PiThemeBackground(
              // 用户实测（2026-10-08）：平板三键导航条会**盖住页面底部最后一排按钮**
              // （「停止引擎 / 导出 HTML / 诊断包」点不到、也拖不到底）。
              // 背景仍铺满全屏，但**页面内容**必须让出系统导航条高度。
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
                child: body,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// ISSUE-064：版本号只在 `app_version.dart` 硬编码一处，必须与 `app/pubspec.yaml` 的 version 同步。
  /// 此前停在 v1.1.0 而 pubspec 已 1.1.1——手机端看不出来（iconOnly 无版本位），
  /// 平板/四栏 rail 底部会显示陈旧版本，是 phase-76 漏掉的平板专有回归。
  /// 手机侧的版本可见位由设置页「关于」卡承担（phase-83 B11，同一常量）。
  static const _version = kAppVersion;
}
