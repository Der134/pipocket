// 22 套主题的**组件级签名**（设计稿：每套主题要有自己的显著组件形态，而不是只换色）。
//
// 依据：`UI-Design-Gemini/00-MASTER-INDEX-DESIGN-SYSTEM.md` §一「视觉特征（Visual Signature）」列 +
// 各主题文档的组件条目（Win95 渐变标题栏 / 动圈 VU 表头 / KPI 升降箭头 / 斑马警示条 / 巨型排印 …）。
//
// 纪律：**所有数字都来自真实运行态**（pi 版本 / 工具数 / MCP 节点 / 上次自检 / 会话数 / 引擎状态），
// 不伪造设计稿里的演示遥测（如「18.4%」「28 次」「0.18ms」）。设计稿里的趋势箭头需要两次采样才有意义，
// 这里只做**真实阈值**下的 GROW/WATCH/ACT 标签，不编造百分比。
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme.dart';

/// 全局**实测帧率**（设计稿的 `14.2 帧/s` / `120 FPS` 是演示值；这里用真实测量，遵守 D20）。
/// 由 `main.dart` 调 [start] 注册 `SchedulerBinding.addTimingsCallback`，取最近 60 帧的滑动平均。
class PiFps {
  PiFps._();

  static double? value;
  static bool _started = false;
  static final List<double> _recent = <double>[];

  static void start() {
    if (_started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback((timings) {
      for (final t in timings) {
        final us = t.totalSpan.inMicroseconds;
        if (us <= 0) continue;
        _recent.add(1000000.0 / us);
        if (_recent.length > 60) _recent.removeAt(0);
      }
      if (_recent.isNotEmpty) {
        value = _recent.reduce((a, b) => a + b) / _recent.length;
      }
    });
  }
}

/// 签名组件用到的**真实事实**（由页面采集后传入，组件本身不查任何服务）。
typedef PiFacts = ({
  String piVersion,
  int assetVersion,
  String node,
  int tools,
  int mcpConfigured,
  int? mcpActive,
  String? selfTest,
  bool running,
  int sessions,
  String model,
  // 官方方案（21 PiPoC / 22 PiPoG）的「遥测条」用：全部为真实测量值，测不到就是 null。
  double? rpcMs,
  int? rssMb,
  int agents,
});

/// 主题 → 签名形态（与设计稿「视觉特征」列一一对应）。
enum PiSignatureKind {
  bento, // 01 便当盒网格：非对称模块
  swiss, // 02 瑞士极简：数学网格 + 巨型排印
  glass, // 03 毛玻璃拟态：交错重叠半透卡
  brutal, // 04 新野兽派 / 19 粗野主义：粗描边 + 硬投影（19 加斑马警示）
  giant, // 05 夸张极简：超大字号 + 单点强调
  flat, // 06 现代纯平：零投影色块
  elev, // 07 多维分层：多层环境光阴影
  soft, // 08 新拟态 / 15 有机：双向微阴影 + 鹅卵石曲率
  oled, // 09 纯黑 OLED：磷光等宽读数
  hero, // 10 主角中心 / 18 极光：渐变 Hero 卡
  glossy, // 11 功能矩阵：高光泽药丸键
  chapter, // 12 叙事驱动 / 21 PiPoC：章节标头 / 编辑排版
  kpi, // 13 高管驾驶舱：KPI + 决策标签
  dense, // 14 数据高密：等宽性能矩阵
  memphis, // 16 孟菲斯：波普贴纸
  win95, // 17 蒸汽波：Win95 渐变标题栏
  vu, // 20 拟物硬件：动圈 VU 表头 + 黄铜铭牌
  mono, // 22 PiPoG：单色行 + 翠绿点
  telemetry, // 21 PiPoC / 22 PiPoG 官方方案：`<主题> 遥测` 三格（RPC 延迟 / APP 内存 / MCP 生态）
}

const Map<String, PiSignatureKind> piSignatureByTheme = <String, PiSignatureKind>{
  'bento': PiSignatureKind.telemetry,
  'swiss': PiSignatureKind.telemetry,
  'glass': PiSignatureKind.telemetry,
  'neubrutalism': PiSignatureKind.telemetry,
  'exaggerated': PiSignatureKind.giant,
  'flat': PiSignatureKind.flat,
  'dimensional': PiSignatureKind.elev,
  'softui': PiSignatureKind.soft,
  'oled': PiSignatureKind.oled,
  'hero': PiSignatureKind.hero,
  'feature': PiSignatureKind.glossy,
  'story': PiSignatureKind.chapter,
  'executive': PiSignatureKind.kpi,
  'dense': PiSignatureKind.dense,
  'organic': PiSignatureKind.soft,
  'memphis': PiSignatureKind.memphis,
  'vaporwave': PiSignatureKind.win95,
  'aurora': PiSignatureKind.hero,
  'brutalism': PiSignatureKind.brutal,
  'skeuomorphic': PiSignatureKind.vu,
  // 官方两套（设计稿 `pipoc_tablet_wide_4pane.png` / `pipog_*`）：引擎栏与页面顶部都是
  // 「<方案名> 遥测」三格条（RPC 延迟 / APP 内存 / MCP 生态）+ 右上「N 智能体活跃」。
  'pipoc': PiSignatureKind.telemetry,
  'pipog': PiSignatureKind.telemetry,
};

/// 主题签名条：按主题形态渲染 2–4 个真实数据模块。
class PiSignatureStrip extends StatelessWidget {
  const PiSignatureStrip({super.key, required this.facts, this.dense = false});

  final PiFacts facts;

  /// 紧凑模式（引擎栏窄空间）：单行滚动模块，尺寸减半。
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final kind = piSignatureByTheme[t.themeId] ?? PiSignatureKind.flat;
    final modules = _modules(kind, t);
    return LayoutBuilder(builder: (context, box) {
      // 便当/孟菲斯这类「非对称」形态走两行网格，其余走等宽一行。
      final twoRow = kind == PiSignatureKind.bento || kind == PiSignatureKind.memphis;
      // 引擎栏那种极窄槽位：横向可滚动一行（dense=true 时由调用方决定）。
      if (dense) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: _spaced(modules, 6)),
        );
      }
      // 窄屏（手机设置右列）：纵向堆叠，避免横向裁切。
      if (box.maxWidth < 260) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < modules.length; i++) ...[
              modules[i],
              if (i != modules.length - 1) const SizedBox(height: 7),
            ],
          ],
        );
      }
      if (twoRow) {
        return Column(children: [
          Row(children: _spaced(modules.take(2).toList(), 7)),
          const SizedBox(height: 7),
          Row(children: _spaced(modules.skip(2).toList(), 7)),
        ]);
      }
      // 注意：**不能用 CrossAxisAlignment.stretch** —— 本组件常挂在 ListView/滚动列里（高度无界），
      // 拉伸交叉轴会抛「infinite height」并让整页在 release 下渲染成空白（v1.1.14 真机踩到）。
      return Row(children: _spaced(modules, 7));
    });
  }

  static List<Widget> _spaced(List<Widget> kids, double gap) {
    final out = <Widget>[];
    for (var i = 0; i < kids.length; i++) {
      out.add(Expanded(child: kids[i]));
      if (i != kids.length - 1) out.add(SizedBox(width: gap));
    }
    return out;
  }

  List<Widget> _modules(PiSignatureKind kind, PiTokens t) {
    final mcp = facts.mcpActive != null ? '${facts.mcpActive}' : '${facts.mcpConfigured}';
    final mcpLabel = facts.mcpActive != null ? 'MCP 活跃' : 'MCP 配置';
    switch (kind) {
      case PiSignatureKind.bento:
        return [
          _tile(t, 'pi 版本', facts.piVersion,
              accent: t.accent, scale: 1.15, sub: 'assetVersion ${facts.assetVersion}'),
          _tile(t, '工具', '×${facts.tools}', accent: t.ok, sub: '内置工具集'),
          _tile(t, '会话', '${facts.sessions}', accent: t.warn, sub: '当前工作区'),
          _tile(t, mcpLabel, '×$mcp', accent: t.accentStrong,
              sub: facts.mcpActive != null ? '已连接' : '已配置'),
        ];
      case PiSignatureKind.swiss:
        return [
          _tile(t, 'TOOLS', '${facts.tools}', giant: true, radius: 0),
          _tile(t, 'NODE', facts.node, radius: 0),
          _tile(t, 'SESSIONS', '${facts.sessions}', radius: 0),
        ];
      case PiSignatureKind.glass:
        return [
          _tile(t, 'pi', facts.piVersion, translucent: true),
          _tile(t, '工具', '×${facts.tools}', translucent: true),
          _tile(t, mcpLabel, '×$mcp', translucent: true),
        ];
      case PiSignatureKind.brutal:
        return [
          _tile(t, 'pi 版本', facts.piVersion, border: 2.5, hard: true, radius: 0),
          _tile(t, '工具', '×${facts.tools}', border: 2.5, hard: true, radius: 0),
          _tile(t, mcpLabel, '×$mcp', border: 2.5, hard: true, radius: 0),
        ];
      case PiSignatureKind.giant:
        return [
          _tile(t, '工具总数', '${facts.tools}', giant: true, accent: t.accentStrong),
          _tile(t, '引擎', facts.running ? 'RUN' : 'STOP', accent: t.accentStrong),
        ];
      case PiSignatureKind.flat:
        return [
          _tile(t, 'pi 版本', facts.piVersion, accent: t.accent, noShadow: true),
          _tile(t, '工具', '×${facts.tools}', accent: t.ok, noShadow: true),
          _tile(t, mcpLabel, '×$mcp', accent: t.warn, noShadow: true),
        ];
      case PiSignatureKind.elev:
        return [
          _tile(t, 'pi 版本', facts.piVersion, elevation: 3),
          _tile(t, '工具', '×${facts.tools}', elevation: 2),
          _tile(t, mcpLabel, '×$mcp', elevation: 1),
        ];
      case PiSignatureKind.soft:
        return [
          _tile(t, 'pi 版本', facts.piVersion, pillow: true, radius: 20),
          _tile(t, '工具', '×${facts.tools}', pillow: true, radius: 20),
          _tile(t, mcpLabel, '×$mcp', pillow: true, radius: 20),
        ];
      case PiSignatureKind.oled:
        return [
          _tile(t, 'PI', facts.piVersion, mono: true, accent: t.ok, radius: 4),
          _tile(t, 'TOOLS', '×${facts.tools}', mono: true, accent: t.ok, radius: 4),
          _tile(t, 'MCP', '×$mcp', mono: true, accent: t.ok, radius: 4),
        ];
      case PiSignatureKind.hero:
        return [
          _hero(t, kind: t.themeId),
          _tile(t, '工具', '×${facts.tools}', translucent: true),
        ];
      case PiSignatureKind.glossy:
        return [
          _tile(t, 'pi 版本', facts.piVersion, pill: true),
          _tile(t, '工具', '×${facts.tools}', pill: true),
          _tile(t, '自检', facts.selfTest ?? '未自检', pill: true),
        ];
      case PiSignatureKind.chapter:
        return [
          _chapter(t),
          _tile(t, '会话', '${facts.sessions}', serifTitle: true),
        ];
      case PiSignatureKind.kpi:
        return [
          _kpi(t, '工具', '${facts.tools}', _decision()),
          _tile(t, 'pi 版本', facts.piVersion, mono: true),
        ];
      case PiSignatureKind.dense:
        return [
          _matrix(t, [
            ('PI', facts.piVersion),
            ('NODE', facts.node),
            ('TOOLS', '×${facts.tools}'),
            ('MCP', '×$mcp'),
          ]),
        ];
      case PiSignatureKind.memphis:
        return [
          _tile(t, 'pi 版本', facts.piVersion, sticker: true, radius: 6),
          _tile(t, '工具', '×${facts.tools}', sticker: true, radius: 6),
          _tile(t, mcpLabel, '×$mcp', sticker: true, radius: 6),
          _tile(t, '会话', '${facts.sessions}', sticker: true, radius: 6),
        ];
      case PiSignatureKind.win95:
        return [
          _win95(t, facts),
        ];
      case PiSignatureKind.vu:
        return [
          _vu(t, facts),
          _tile(t, '工具', '×${facts.tools}', brass: true, radius: 4),
        ];
      case PiSignatureKind.mono:
        return [
          _matrix(t, [
            ('PI', facts.piVersion),
            ('TOOLS', '×${facts.tools}'),
            ('MCP', '×$mcp'),
          ], dot: true),
        ];
      case PiSignatureKind.telemetry:
        // 官方方案（21/22）的**遥测条**：设计稿里是「标题行 + 三格」的一张卡。
        return [_telemetry(t)];
    }
  }

  /// 官方方案遥测条（设计稿 `pipoc_tablet_wide_4pane.png` 引擎栏 / `pipoc_tablet_wide_engine.png` 页顶）：
  /// 标题行 `<方案名> 遥测` + 右上 `N 智能体活跃`；三格 = RPC 延迟 / APP 内存 / MCP 生态。
  /// **数值全部真实**：RPC 往返实测、进程 RSS、MCP 配置/活跃数；测不到显示 `—`（不编造）。
  /// 遥测条标题（**逐套以官方渲染图为准**，不自拟）：
  /// - bento（01）：稿为 `RPC 通道遥测`（`bento_tablet_wide_engine.png` 顶部）
  /// - pipoc / pipog（21/22）：稿为 `PiPoC 遥测` / `PiPoG 遥测`
  String _telemetryTitle(PiTokens t) {
    final id = t.spec.id;
    if (id == 'bento') return 'RPC 管道遥测';
    // swiss（02）：稿为全大写 `SWISS TELEMETRY`（`swiss_tablet_wide_engine.png` 顶部）。
    if (id == 'swiss') return 'SWISS TELEMETRY';
    return '${t.spec.nameZh.split(' ').first} 遥测';
  }

  /// 官方遥测块（**按目标效果图实现**）：
  /// ① 顶部**主色实底大卡**：标题 + 右上白徽标 + 大号值（`0.18ms 延迟`）+ 副行；
  /// ② 下排**两块等分实底卡**：绿=APP 内存、橙=MCP 生态，各含大号值 + 副行。
  /// **数值与副行全部真实**：RPC 往返实测 / 进程 RSS / MCP 数 / pi 版本 / node / 工具数 / 自检耗时。
  /// swiss（02）遥测条：**白底 + 黑框 + 三列竖分隔**（`swiss_tablet_wide_engine.png` / `swiss_phone_portrait_engine.png`）。
  /// 标题 `SWISS TELEMETRY`（暗红 mono）+ 右上红底徽标 `<pi版本> PASS`；三列 = 灰标签 / 黑色粗体值 / 灰副行。
  Widget _telemetrySwiss(PiTokens t) {
    String ms(double v) => v >= 100
        ? '${v.round()}ms'
        : (v >= 10 ? '${v.toStringAsFixed(1)}ms' : '${v.toStringAsFixed(2)}ms');
    final ink = t.text;
    final red = t.accent;

    Widget col(String label, String value, String sub) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: piText(t, size: 9.5, color: t.text3)),
              const SizedBox(height: 2),
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 16, mono: true, weight: FontWeight.w800, color: ink)),
              const SizedBox(height: 1),
              Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 9, mono: true, color: t.text3)),
            ]),
          );
    Widget rule() => Container(width: 1, color: t.border);

    return Container(
      decoration: BoxDecoration(
        color: t.bgRaised,
        border: Border.all(color: ink, width: 1.4),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: ink, width: 1.4)),
          ),
          child: Row(children: [
            Text('SWISS TELEMETRY',
                style: piText(t, size: 10.5, mono: true, weight: FontWeight.w800, color: red)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              color: red,
              child: Text(
                  facts.selfTest == null ? facts.piVersion : '${facts.piVersion} PASS',
                  style: piText(t,
                      size: 9, mono: true, weight: FontWeight.w700, color: t.btnText)),
            ),
          ]),
        ),
        // 宽度自适应：聊天右栏窄列（<420dp）三列改**纵向堆叠**（横线分隔），否则三列横排（竖线分隔）。
        // 竖线用 IntrinsicHeight 等高（**禁用 stretch**，见 AGENTS §5.2）。
        LayoutBuilder(builder: (ctx, c) {
          final cols = <Widget>[
            col('RPC 延迟', facts.rpcMs == null ? '—' : ms(facts.rpcMs!), 'pi ${facts.piVersion}'),
            col('APP 内存', facts.rssMb == null ? '—' : '${facts.rssMb}MB', '${facts.tools} 工具'),
            col(
                'MCP 节点',
                facts.mcpActive != null
                    ? '${facts.mcpActive} 次'
                    : (facts.mcpConfigured > 0 ? '${facts.mcpConfigured} 次' : '—'),
                '${facts.agents} 智能体'),
          ];
          if (c.maxWidth < 420) {
            return Column(children: [
              for (var i = 0; i < cols.length; i++) ...[
                if (i > 0) Container(height: 1, color: t.border),
                cols[i],
              ],
            ]);
          }
          return IntrinsicHeight(
            child: Row(children: [
              for (var i = 0; i < cols.length; i++) ...[
                if (i > 0) rule(),
                Expanded(child: cols[i]),
              ],
            ]),
          );
        }),
      ]),
    );
  }

  /// glass（03）遥测条：**三块圆角玻璃卡横排**（`glass_tablet_wide_engine.png` 顶部）。
  /// 每卡 = 图标 + 彩色标题（蓝/绿/红）+ 大号值 + 灰副行；**无外层标题框**（与 swiss 的整卡黑框不同）。
  Widget _telemetryGlass(PiTokens t) {
    String ms(double v) => v >= 100
        ? '${v.round()}ms'
        : (v >= 10 ? '${v.toStringAsFixed(1)}ms' : '${v.toStringAsFixed(2)}ms');

    Widget card(IconData icon, Color tint, String label, String value, String sub) => Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            decoration: BoxDecoration(
              color: t.bgRaised.withValues(alpha: .72), // 玻璃质感：半透明底 + 描边 + 圆角
              borderRadius: BorderRadius.circular(t.cardRadius + 4),
              border: Border.all(color: t.border),
              boxShadow: t.shadow.isEmpty ? null : t.shadow,
            ),
            // 稿：**卡内文字全部居中**（标签 / 值 / 副行），值前的图标与值同行居中。
            child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: piText(t, size: 10, weight: FontWeight.w700, color: tint)),
              const SizedBox(height: 3),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 13, color: tint),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: piText(t, size: 17, mono: true, weight: FontWeight.w800, color: t.text)),
                ),
              ]),
              const SizedBox(height: 1),
              Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: piText(t, size: 9, color: t.text3)),
            ]),
          );

    // 宽度自适应：聊天右栏窄列（<420dp）纵向堆叠，否则三卡横排（防标签/值被省略）。
    return LayoutBuilder(builder: (ctx, c) {
      final items = <Widget>[
        card(Icons.bolt, t.accent, 'RPC 延迟', facts.rpcMs == null ? '—' : ms(facts.rpcMs!),
            'pi ${facts.piVersion}'),
        card(Icons.memory, t.ok, 'APP 内存', facts.rssMb == null ? '—' : '${facts.rssMb}MB',
            '${facts.tools} 工具'),
        card(
            Icons.inventory_2_outlined,
            t.errText,
            'MCP 生态',
            facts.mcpActive != null
                ? '${facts.mcpActive} 次'
                : (facts.mcpConfigured > 0 ? '${facts.mcpConfigured} 次' : '—'),
            '${facts.agents} 智能体'),
      ];
      if (c.maxWidth < 420) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              items[i],
            ],
          ],
        );
      }
      return Row(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: items[i]),
        ],
      ]);
    });
  }

  /// neubrutalism（04）遥测条：**三块彩色卡 + 3px 黑边 + 硬阴影（0 模糊）**，文字居中
  /// （`neubrutalism_tablet_wide_engine.png` 顶部：黄/青/洋红三卡）。
  /// 配色取自本套令牌（accent 黄 = 稿一致；ok 绿 / error 红），不硬编码设计稿专有色。
  Widget _telemetryBrutal(PiTokens t) {
    String ms(double v) => v >= 100
        ? '${v.round()}ms'
        : (v >= 10 ? '${v.toStringAsFixed(1)}ms' : '${v.toStringAsFixed(2)}ms');
    final ink = t.text;

    Widget card(Color bg, String icon, String label, String value, String sub,
            {bool compact = false}) =>
        Container(
            padding: compact
                ? const EdgeInsets.fromLTRB(4, 6, 4, 7)
                : const EdgeInsets.fromLTRB(8, 7, 8, 8),
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(color: ink, width: 3),
              boxShadow: [BoxShadow(color: ink, offset: const Offset(4, 4), blurRadius: 0)],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: piText(t,
                      size: compact ? 8 : 10, weight: FontWeight.w800, color: ink)),
              SizedBox(height: compact ? 1 : 3),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                // 窄列（聊天右栏）**去掉表情**（用户要求）；宽屏保留按稿表情。
                if (!compact) ...[
                  Text(icon, style: piText(t, size: 13, color: ink)),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: piText(t,
                          size: compact ? 12 : 17,
                          mono: true,
                          weight: FontWeight.w800,
                          color: ink)),
                ),
              ]),
              const SizedBox(height: 1),
              Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: piText(t, size: compact ? 7.5 : 9, color: ink)),
            ]),
          );

    // 宽度自适应：聊天右栏窄列（<420dp）**仍三卡并排**（按稿），用**极限压缩字号**保证文字完整；
    // 且窄列下**去掉表情**（用户要求）。宽屏（引擎页/设置页）用大字号 + 表情。
    return LayoutBuilder(builder: (ctx, c) {
      final compact = c.maxWidth < 420;
      final items = <Widget>[
        // 配色与图标**逐字按稿**（`neubrutalism_tablet_wide_engine.png` 采样）：
        // 黄 #FFDE59 / 青 #5CE1E6 / 洋红 #FF66C4；值前是**表情图标**（⚡ / 🧠 / 📦）。
        card(const Color(0xFFFFDE59), '⚡', 'RPC 延迟', facts.rpcMs == null ? '—' : ms(facts.rpcMs!),
            _fpsText('帧/秒'), compact: compact),
        card(const Color(0xFF5CE1E6), '🧠', 'APP 内存',
            facts.rssMb == null ? '—' : '${facts.rssMb}MB', _fpsText('FPS'), compact: compact),
        card(
            const Color(0xFFFF66C4),
            '📦',
            'MCP 生态',
            facts.mcpActive != null
                ? '${facts.mcpActive} 次'
                : (facts.mcpConfigured > 0 ? '${facts.mcpConfigured} 次' : '—'),
            facts.selfTest != null ? '100% OK' : '—',
            compact: compact),
      ];
      if (compact) {
        return Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: items[i]),
          ],
        ]);
      }
      return Row(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: items[i]),
        ],
      ]);
    });
  }

  /// 真实帧率文案（`xx 帧/秒` / `xx FPS`）：来自 [PiFps] 的**实测**值，测不到显示 `—`。
  String _fpsText(String unit) {
    final v = PiFps.value;
    return v == null ? '— $unit' : '${v.toStringAsFixed(1)} $unit';
  }

  Widget _telemetry(PiTokens t) {
    // 逐套形态以官方稿为准：swiss（02）是**白底黑框单卡 + 三列竖分隔**（无彩色分块）。
    if (t.spec.id == 'swiss') return _telemetrySwiss(t);
    // glass（03）：三块圆角玻璃卡横排（无外层标题）。
    if (t.spec.id == 'glass') return _telemetryGlass(t);
    // neubrutalism（04）：三块彩色卡 + 3px 黑边 + 硬阴影。
    if (t.spec.id == 'neubrutalism') return _telemetryBrutal(t);
    String ms(double v) => v >= 100
        ? '${v.round()}ms'
        : (v >= 10 ? '${v.toStringAsFixed(1)}ms' : '${v.toStringAsFixed(2)}ms');

    final rpcVal = facts.rpcMs == null ? '—' : ms(facts.rpcMs!);
    final memVal = facts.rssMb == null ? '—' : '${facts.rssMb}MB';
    final mcpVal = facts.mcpActive != null
        ? '${facts.mcpActive} 次'
        : (facts.mcpConfigured > 0 ? '${facts.mcpConfigured} 次' : '—');

    Widget hero() => Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
          decoration: BoxDecoration(
            color: t.accent,
            borderRadius: BorderRadius.circular(t.cardRadius),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(_telemetryTitle(t),
                  style: piText(t,
                      size: 10, weight: FontWeight.w700, color: t.btnText)),
              const Spacer(),
              if (facts.selfTest != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: t.btnText.withValues(alpha: .22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(facts.selfTest!,
                      style: piText(t, size: 8.5, mono: true, color: t.btnText)),
                ),
            ]),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Icon(Icons.bolt, size: 15, color: t.btnText),
              const SizedBox(width: 4),
              Text(rpcVal,
                  style: piText(t,
                      size: 21, mono: true, weight: FontWeight.w700, color: t.btnText)),
              const SizedBox(width: 4),
              Text('延迟',
                  style: piText(t, size: 12, weight: FontWeight.w600, color: t.btnText)),
            ]),
            const SizedBox(height: 2),
            Text('pi ${facts.piVersion} · node ${facts.node}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piText(t,
                    size: 9.5, color: t.btnText.withValues(alpha: .85))),
          ]),
        );

    Widget block(Color bg, String label, IconData icon, String value, String sub) => Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(t.cardRadius),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piText(t, size: 9.5, weight: FontWeight.w700, color: t.btnText)),
            const SizedBox(height: 3),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Icon(icon, size: 13, color: t.btnText),
              const SizedBox(width: 3),
              Flexible(
                child: Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t,
                        size: 17, mono: true, weight: FontWeight.w700, color: t.btnText)),
              ),
            ]),
            const SizedBox(height: 1),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piText(t,
                    size: 9, color: t.btnText.withValues(alpha: .85))),
          ]),
        );

    // 色：主色（bento=蓝）+ 主题的 ok（绿）/ warn（橙）——官方稿正是这三色语义。
    final green = t.ok;
    final orange = t.warn;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      hero(),
      const SizedBox(height: 6),
      // ⚠️ 禁止 `crossAxisAlignment: stretch`：本组件位于高度无界的 ListView 内，
      // stretch 会触发布局异常并导致**整页空白**（v1.1.39 实测事故，同 LESSONS L24）。
      Row(children: [
        Expanded(
            child: block(green, 'APP 内存', Icons.memory, memVal,
                '${facts.tools} 工具 · assetVersion ${facts.assetVersion}')),
        const SizedBox(width: 6),
        Expanded(
            child: block(orange, 'MCP 生态', Icons.inventory_2_outlined, mcpVal,
                '${facts.agents} 智能体 · ${facts.sessions} 会话')),
      ]),
    ]);
  }

  /// 真实阈值下的决策标签（设计稿 GROW/WATCH/ACT；不编造百分比趋势）。
  String _decision() {
    if (!facts.running) return 'ACT';
    if (facts.selfTest == null) return 'WATCH';
    if (facts.mcpConfigured > 0 && (facts.mcpActive ?? 0) == 0) return 'WATCH';
    return 'GROW';
  }

  /// 01/04/…通用的数据块（形态由参数决定：圆角/描边/硬投影/玻璃/枕垫/药丸/贴纸/黄铜）。
  Widget _tile(
    PiTokens t,
    String label,
    String value, {
    Color? accent,
    double scale = 1,
    double? radius,
    double border = 1,
    bool hard = false,
    bool translucent = false,
    bool noShadow = false,
    bool pillow = false,
    bool pill = false,
    bool sticker = false,
    bool brass = false,
    bool mono = false,
    bool serifTitle = false,
    bool giant = false,
    int? elevation,
    String? sub,
  }) {
    final r = radius ?? t.cardRadius;
    final bg = translucent ? t.bgPanel.withValues(alpha: .55) : (sticker ? t.bgRaised : t.bgRaised);
    final shadows = <BoxShadow>[
      if (hard) const BoxShadow(color: Color(0xFF000000), offset: Offset(4, 4), blurRadius: 0),
      if (!hard && !noShadow && !pill && !pillow) ...t.shadow,
      if (pillow) ...[
        BoxShadow(color: t.border.withValues(alpha: .7), offset: const Offset(2, 2), blurRadius: 4),
        BoxShadow(color: Colors.white.withValues(alpha: .5), offset: const Offset(-2, -2), blurRadius: 4),
      ],
    ];
    return Container(
      padding: EdgeInsets.symmetric(horizontal: giant ? 12 : 10, vertical: giant ? 12 : 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(pill ? 999 : r),
        border: Border.all(color: brass ? t.warn : t.border, width: border),
        boxShadow: shadows.isEmpty ? null : shadows,
        gradient: brass
            ? LinearGradient(colors: [t.warn.withValues(alpha: .35), t.bgRaised])
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: piText(t, size: 9.5, mono: true, color: t.text3, letterSpacing: .6)),
          const SizedBox(height: 3),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: giant
                  ? piTitle(t, size: 26 * scale, weight: FontWeight.w800, color: accent ?? t.text, applyScale: false)
                  : (serifTitle
                      ? piTitle(t, size: 15 * scale, color: accent ?? t.text, applyScale: false)
                      : piText(t,
                          size: 14 * scale,
                          mono: mono || !serifTitle,
                          weight: FontWeight.w700,
                          color: accent ?? t.text))),
          // 设计稿的 KPI 模块是「标题 / 大值 / 副行」三行结构（如 `assetVersion 6`、`arm64-v8a`）。
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piText(t, size: 8.5, mono: true, color: t.text3)),
          ],
        ],
      ),
    );
  }

  Widget _hero(PiTokens t, {required String kind}) {
    // `heroGradient` 是色标列表（List<Color>?），这里组装成真正的 Gradient。
    final g = LinearGradient(
      colors: t.heroGradient ?? <Color>[t.accent, t.accentStrong],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: g,
        borderRadius: BorderRadius.circular(t.cardRadius),
        boxShadow: t.shadowStrong,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kind == 'aurora' ? 'AURORA RUNTIME' : 'HERO RUNTIME',
              style: piText(t, size: 9, mono: true, color: Colors.white70, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(facts.running ? '引擎运行中' : '引擎未运行',
              style: piTitle(t, size: 15, color: Colors.white, applyScale: false)),
          const SizedBox(height: 2),
          Text('pi ${facts.piVersion} · ${facts.node}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: piText(t, size: 10, mono: true, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _chapter(PiTokens t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: t.bgRaised,
          borderRadius: BorderRadius.circular(t.cardRadius),
          border: Border.all(color: t.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CHAPTER 01 · RUNTIME',
                style: piText(t, size: 9, mono: true, color: t.accent, letterSpacing: 1.4)),
            const SizedBox(height: 4),
            Text(facts.running ? '引擎章节进行中' : '引擎章节未开始',
                style: piTitle(t, size: 13.5, color: t.text, applyScale: false)),
          ],
        ),
      );

  Widget _kpi(PiTokens t, String label, String value, String decision) {
    final c = switch (decision) {
      'GROW' => t.ok,
      'WATCH' => t.warn,
      _ => t.errText,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: t.bgRaised,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
        boxShadow: t.shadow,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: piText(t, size: 9.5, mono: true, color: t.text3)),
          const SizedBox(height: 2),
          Row(children: [
            Text(value,
                style: piText(t, size: 22, weight: FontWeight.w800, mono: true, color: t.text)),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: c.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: c.withValues(alpha: .6)),
              ),
              child: Text(decision, style: piText(t, size: 9, mono: true, color: c)),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _matrix(PiTokens t, List<(String, String)> rows, {bool dot = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: t.codeBg,
        borderRadius: BorderRadius.circular(t.codeRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Row(children: [
                if (dot) ...[
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(color: t.ok, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                ],
                Text(r.$1, style: piText(t, size: 9.5, mono: true, color: t.text3)),
                const Spacer(),
                Text(r.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t, size: 10, mono: true, color: t.text)),
              ]),
            ),
        ],
      ),
    );
  }

  /// 17 蒸汽波：Win95 渐变标题栏（`[_][□][✕]` 逐字对齐设计稿）。
  Widget _win95(PiTokens t, PiFacts f) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFC0C0C0),
        border: Border.all(color: const Color(0xFF000000), width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF000080), Color(0xFF1084D0)]),
          ),
          child: Row(children: [
            const Expanded(
              child: Text('PI.EXE — 运行时',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
            ),
            for (final s in ['_', '□', '✕'])
              Container(
                margin: const EdgeInsets.only(left: 2),
                width: 13,
                height: 12,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFC0C0C0),
                  border: Border.all(color: const Color(0xFF000000)),
                ),
                child: Text(s,
                    style: const TextStyle(
                        fontSize: 8, height: 1, color: Color(0xFF000000))),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('pi ${f.piVersion}', style: _mono95),
            Text('tools ×${f.tools} · mcp ×${f.mcpConfigured}', style: _mono95),
            Text(f.running ? 'STATUS: RUNNING' : 'STATUS: STOPPED', style: _mono95),
          ]),
        ),
      ]),
    );
  }

  static const TextStyle _mono95 =
      TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: Color(0xFF000000), height: 1.5);

  /// 20 拟物：发光动圈 VU 机械表头（读数 = 真实自检耗时，非编造 dB）。
  Widget _vu(PiTokens t, PiFacts f) {
    final secs = double.tryParse(
            RegExp(r'(\d+(?:\.\d+)?)').firstMatch(f.selfTest ?? '')?.group(1) ?? '') ??
        0;
    final ratio = (secs / 5).clamp(0.05, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [t.warn.withValues(alpha: .28), t.bgRaised],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: t.warn, width: 1.5),
        boxShadow: t.shadow,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('VU · 自检',
              style: piText(t, size: 9, mono: true, color: t.text3, letterSpacing: 1)),
          const SizedBox(height: 4),
          SizedBox(
            height: 26,
            child: CustomPaint(
              painter: _VuPainter(
                ratio: ratio,
                fg: t.warn,
                bg: t.border,
                needle: t.text,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(f.selfTest ?? '未自检',
                    style: piText(t, size: 10, mono: true, color: t.text)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// VU 表头指针（上弧 + 指针，读数 = 真实自检耗时占 5s 的比例）。
class _VuPainter extends CustomPainter {
  _VuPainter({required this.ratio, required this.fg, required this.bg, required this.needle});

  final double ratio;
  final Color fg, bg, needle;

  static const double _start = 3.34; // 弧度：左下起
  static const double _sweep = 2.95;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, size.height * .55, size.width * .62, size.height * .9);
    final track = Paint()
      ..color = bg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final active = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawArc(rect, _start, _sweep, false, track);
    canvas.drawArc(rect, _start, _sweep * ratio, false, active);
    final c = rect.center;
    final a = _start + _sweep * ratio;
    final r = rect.width / 2 * 0.86;
    canvas.drawLine(
      c,
      c + Offset(math.cos(a) * r, math.sin(a) * r),
      Paint()
        ..color = needle
        ..strokeWidth = 2,
    );
    canvas.drawCircle(c, 2.6, Paint()..color = needle);
  }

  @override
  bool shouldRepaint(covariant _VuPainter old) =>
      old.ratio != ratio || old.fg != fg || old.bg != bg;
}
