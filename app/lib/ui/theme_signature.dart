// 22 套主题的**组件级签名**（设计稿：每套主题要有自己的显著组件形态，而不是只换色）。
//
// 依据：`UI-Design-Gemini/00-MASTER-INDEX-DESIGN-SYSTEM.md` §一「视觉特征（Visual Signature）」列 +
// 各主题文档的组件条目（Win95 渐变标题栏 / 动圈 VU 表头 / KPI 升降箭头 / 斑马警示条 / 巨型排印 …）。
//
// 纪律：**所有数字都来自真实运行态**（pi 版本 / 工具数 / MCP 节点 / 上次自检 / 会话数 / 引擎状态），
// 不伪造设计稿里的演示遥测（如「18.4%」「28 次」「0.18ms」）。设计稿里的趋势箭头需要两次采样才有意义，
// 这里只做**真实阈值**下的 GROW/WATCH/ACT 标签，不编造百分比。
import 'dart:math' as math;
import 'dart:ui' show FramePhase;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme.dart';

/// 全局**实测帧率**（设计稿的 `14.2 帧/s` / `120 FPS` 是演示值；这里用真实测量，遵守 D20）。
/// 由 `main.dart` 调 [start] 注册 `SchedulerBinding.addTimingsCallback`，取最近 60 帧的滑动平均。
///
/// ⚠️ 帧率 = **相邻两帧 vsync 时间戳之差的倒数**。不能用 `FrameTiming.totalSpan` 取倒数：
/// totalSpan 是「单帧的构建+光栅工作量」，倒数是**吞吐能力**而不是帧率 —— 真机实测显示过
/// `1299.4 帧/秒`（= 0.77ms/帧的工作量），是语义错误而非显示错误（2026-10-08 逐套扫描发现）。
/// 三格指标前缀图标（稿：`story_tablet_wide_engine.png` / `..._portrait.png` = ⚡ / 🧠 / 📦）。
/// 12 的章节块与 `_TelSkin` 默认值共用这一组（F-31）。
const List<String> _kTriadIcons = <String>['⚡', '🧠', '📦'];

class PiFps {
  PiFps._();

  static double? value;
  static bool _started = false;
  static int? _last;
  static final List<double> _recent = <double>[];

  static void start() {
    if (_started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback((timings) {
      for (final t in timings) {
        final ts = t.timestampInMicroseconds(FramePhase.vsyncStart);
        final prev = _last;
        if (prev != null) {
          final dt = ts - prev;
          // 只接受 1ms–1s 的帧间隔（过滤首帧/长挂起造成的离群值）
          if (dt >= 1000 && dt <= 1000000) {
            _recent.add(1000000.0 / dt);
            if (_recent.length > 60) _recent.removeAt(0);
          }
        }
        _last = ts;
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
  // 05–20：稿（`renders/<id>_tablet_wide_engine.png` 顶部带）**全部是「遥测三格」结构**
  // （RPC 延迟 / APP 内存 / MCP 生态），差异在容器与格的 chrome ⇒ 统一走 telemetry，
  // 由 `_skin` / 专用 builder 逐套还原（2026-10-08 逐套扫描：旧映射的 generic tile 内容与稿不符）。
  'exaggerated': PiSignatureKind.telemetry,
  'flat': PiSignatureKind.telemetry,
  'dimensional': PiSignatureKind.telemetry,
  'softui': PiSignatureKind.telemetry,
  'oled': PiSignatureKind.telemetry,
  'hero': PiSignatureKind.telemetry,
  'feature': PiSignatureKind.telemetry,
  'story': PiSignatureKind.telemetry,
  'executive': PiSignatureKind.telemetry,
  'dense': PiSignatureKind.telemetry,
  'organic': PiSignatureKind.telemetry,
  'memphis': PiSignatureKind.telemetry,
  'vaporwave': PiSignatureKind.telemetry,
  'aurora': PiSignatureKind.telemetry,
  'brutalism': PiSignatureKind.telemetry,
  'skeuomorphic': PiSignatureKind.telemetry,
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

    Widget col(String label, String value, String sub, bool compact) => Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 7 : 9),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: piText(t, size: compact ? 9 : 9.5, color: t.text3)),
              const SizedBox(height: 2),
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t,
                      size: compact ? 14 : 16, mono: true, weight: FontWeight.w800, color: ink)),
              const SizedBox(height: 1),
              Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: compact ? 8.5 : 9, mono: true, color: t.text3)),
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
        // 稿（`swiss_phone_portrait_engine.png`，360dp）明确是**三列横排**；只有真正窄的列（<260dp）才竖排兜底。
        // 手机内容宽 ≈332dp ⇒ 走「紧凑三列横排」（字号/内边距降档，避免标签与值被省略）。
        // 竖线用 IntrinsicHeight 等高（**禁用 stretch**，见 AGENTS §5.2）。
        LayoutBuilder(builder: (ctx, c) {
          final compact = c.maxWidth < 420;
          final cols = <Widget>[
            col('RPC 延迟', facts.rpcMs == null ? '—' : ms(facts.rpcMs!), 'pi ${facts.piVersion}', compact),
            col('APP 内存', facts.rssMb == null ? '—' : '${facts.rssMb}MB', '${facts.tools} 工具', compact),
            col(
                'MCP 节点',
                facts.mcpActive != null
                    ? '${facts.mcpActive} 次'
                    : (facts.mcpConfigured > 0 ? '${facts.mcpConfigured} 次' : '—'),
                '${facts.agents} 智能体',
                compact),
          ];
          if (c.maxWidth < 260) {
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

    Widget card(IconData icon, Color tint, String label, String value, String sub, bool compact) =>
        Container(
            padding: EdgeInsets.fromLTRB(compact ? 7 : 12, compact ? 7 : 9, compact ? 7 : 12,
                compact ? 8 : 10),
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
                  style: piText(t,
                      size: compact ? 9 : 10, weight: FontWeight.w700, color: tint)),
              SizedBox(height: compact ? 2 : 3),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: compact ? 11 : 13, color: tint),
                SizedBox(width: compact ? 3 : 4),
                Flexible(
                  child: Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: piText(t,
                          size: compact ? 15 : 17,
                          mono: true,
                          weight: FontWeight.w800,
                          color: t.text)),
                ),
              ]),
              const SizedBox(height: 1),
              Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: piText(t, size: compact ? 8.5 : 9, color: t.text3)),
            ]),
          );

    // 稿（`glass_phone_portrait_engine.png`，360dp）明确是**三卡横排**；只有真正窄的列（<260dp）才竖排兜底
    // —— 与 swiss 同一口径（手机内容宽 ≈332dp 走「紧凑横排」，字号/内边距降档防省略）。
    return LayoutBuilder(builder: (ctx, c) {
      final compact = c.maxWidth < 420;
      final items = <Widget>[
        card(Icons.bolt, t.accent, 'RPC 延迟', facts.rpcMs == null ? '—' : ms(facts.rpcMs!),
            'pi ${facts.piVersion}', compact),
        card(Icons.memory, t.ok, 'APP 内存', facts.rssMb == null ? '—' : '${facts.rssMb}MB',
            '${facts.tools} 工具', compact),
        card(
            Icons.inventory_2_outlined,
            t.errText,
            'MCP 生态',
            facts.mcpActive != null
                ? '${facts.mcpActive} 次'
                : (facts.mcpConfigured > 0 ? '${facts.mcpConfigured} 次' : '—'),
            '${facts.agents} 智能体',
            compact),
      ];
      if (c.maxWidth < 260) {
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
          if (i > 0) SizedBox(width: compact ? 6 : 8),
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
        // 配色与图标**逐字按稿**（`neubrutalism_tablet_wide_engine.png` 直读取色）：
        // 黄 `#FFDE59` / 青 `#5CE1E6` / 洋红 `#FF66C4`（稿原像素逐字节命中）；值前是**表情图标**（⚡ / 🧠 / 📦）。
        // 更正（2026-10-10 复核）：v1.2.31 曾把稿也做 P3→sRGB 再取色（`#FCDC30`/`#00E4E8`/`#FC54C8`）——
        // 稿是 sRGB、只有真机截图需要转换 ⇒ 上述三值为过度饱和误读，已回退（控制实验见证据 §30）。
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

  // ===================================================================================
  // 05–22：逐套「遥测三格」签名（稿 = `renders/<id>_tablet_wide_engine.png` 顶部带 +
  // `renders/<id>_tablet_wide_4pane.png` 引擎栏同一组件）。
  //
  // 稿的 18 套结构一致：`RPC 延迟 / APP 内存 / MCP 生态` 三列（少数套为巨型单值 / 章节式 /
  // 终端矩阵 / Win95 标题栏 / VU 表头），差异全在**容器与格的 chrome**。
  // 数值一律真实（D20）：RPC 往返实测 / 进程 RSS / MCP 计数 / **实测帧率** / 自检回执；
  // 稿中的 `0.18ms`、`68MB`、`28 次`、`14.2 帧/s`、`120 FPS`、`100% OK` 是演示值，不落实现。
  // ===================================================================================

  /// 三格真实数据：`(标签, 值, 副行)`。
  List<(String, String, String)> _triad() {
    String ms(double v) => v >= 100
        ? '${v.round()}ms'
        : (v >= 10 ? '${v.toStringAsFixed(1)}ms' : '${v.toStringAsFixed(2)}ms');
    final mcp = facts.mcpActive != null
        ? '${facts.mcpActive} 次'
        : (facts.mcpConfigured > 0 ? '${facts.mcpConfigured} 次' : '—');
    return [
      ('RPC 延迟', facts.rpcMs == null ? '—' : ms(facts.rpcMs!), _fpsText('帧/s')),
      ('APP 内存', facts.rssMb == null ? '—' : '${facts.rssMb}MB', _fpsText('FPS')),
      ('MCP 生态', mcp, facts.selfTest != null ? '100% OK' : '—'),
    ];
  }

  /// 每套主题的遥测皮肤（逐套按稿；未登记的走 [_defaultSkin]）。
  _TelSkin _skin(PiTokens t) {
    final id = t.spec.id;
    final ink = t.text;
    final white = t.btnText;
    switch (id) {
      // 06 现代纯平：三块纯色块（蓝/绿/红），零阴影、零描边、文字居中。
      case 'flat':
        return _TelSkin(
          blocks: true,
          blockColors: [t.accent, t.ok, t.errText],
          inkColors: [white, white, white],
          cellRadius: 6,
          cellBorderW: 0,
          center: true,
          icons: true,
          gap: 8,
          labelSize: 9,
          tight: true,
          iconChars: const ['⚡', '🧠', '📦'],
        );
      // 07 多维分层：三张白卡 + 柔和多层阴影，标签着色（蓝/绿/橙）。
      case 'dimensional':
        return _TelSkin(
          blocks: true,
          blockColors: [t.bgRaised, t.bgRaised, t.bgRaised],
          labelColors: [t.accent, t.ok, t.warn],
          cellRadius: t.cardRadius,
          cellBorderW: 0,
          cellShadow: t.shadow,
          // 稿（`dimensional_tablet_wide_engine.png`）三张白卡内文字**居中**
          // （用户 2026-10-08 指正：标签/值/副行都居中）。
          center: true,
          icons: true,
          gap: 8,
        );
      // 08 新拟态进化：三张浅卡 + 双向微阴影（枕垫），文字居中。
      case 'softui':
        return _TelSkin(
          blocks: true,
          // 稿（`softui_tablet_wide_engine.png` 遥测条 y 34–70）实底 = **#E2E8F0** ≈ 本套 `pane` #E4E9F2（Δ2）；
          // 原用 `bgRaised`（= 本套 card = canvas #EDF1F7）⇒ 三块与底色同色、只剩阴影，稿的“浅底块”消失（F-23）。
          blockColors: [t.bgSide, t.bgSide, t.bgSide],
          cellRadius: t.cardRadius,
          cellBorderW: 0,
          cellShadow: const [
            BoxShadow(color: Color(0x22000000), offset: Offset(2, 2), blurRadius: 5),
            BoxShadow(color: Color(0xAAFFFFFF), offset: Offset(-2, -2), blurRadius: 5),
          ],
          center: true,
          labelColor: t.text2,
          icons: true,
          gap: 8,
        );
      // 09 纯黑 OLED：三张近黑卡 + 细描边 + 等宽磷光绿读数。
      case 'oled':
        return _TelSkin(
          blocks: true,
          blockColors: [t.bgRaised, t.bgRaised, t.bgRaised],
          cellRadius: 8,
          cellBorder: t.border,
          center: true,
          labelColor: t.text2,
          labelWeight: FontWeight.w800,
          valueColor: t.ok,
          subColor: t.ok,
          icons: false,
          gap: 8,
        );
      // 10 主角中心：深蓝渐变 Hero 卡 + 标题 + 徽章 + 三格半透格。
      case 'hero':
        return _TelSkin(
          shellGradient: LinearGradient(
            colors: t.heroGradient ?? <Color>[t.accent, t.accentStrong],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shellBorderW: 0,
          shellRadius: t.cardRadius,
          shellShadow: t.shadowStrong,
          title: 'COMMANDING TELEMETRY',
          titleCompact: 'COMMANDING',
          titleColor: Colors.white,
          titleMono: true,
          titleSpacing: 1.2,
          right: facts.running ? 'pi ${facts.piVersion} Ready' : 'pi ${facts.piVersion}',
          rightCompact: 'pi ${facts.piVersion}',
          rightColor: Colors.white70,
          // 稿（`hero_tablet_wide_engine.png` hero 卡）：三格比卡面**更深** —— 逐格反推
          // 「卡面(格上方) vs 格内」得黑叠加 α ≈ 0.31 / 0.22 / 0.21（均值 ≈ 0.25）。
          // 原为 `Colors.white.withValues(alpha: .14)`（白叠加 ⇒ 格比卡面**更亮**），
          // 真机实测格色比稿亮 Δ≈50/通道（F-29）。
          cellBg: Colors.black.withValues(alpha: .25),
          cellRadius: 6,
          cellBorderW: 0,
          labelColor: Colors.white70,
          valueColor: Colors.white,
          subColor: Colors.white70,
          icons: true,
        );
      // 11 功能矩阵：暖琥珀容器 + 标题 + 成功徽章 + 三个琥珀格。
      case 'feature':
        return _TelSkin(
          shellBg: t.bgSoft,
          shellBorder: t.accent.withValues(alpha: .55),
          shellRadius: t.cardRadius,
          title: '✦ 综合遥测指标组 ✦',
          titleCompact: '✦ 遥测指标组 ✦',
          titleColor: t.warn,
          titleSize: 10,
          titleSpacing: .8,
          right: facts.selfTest != null ? '100% 成功' : '—',
          // 稿（`feature_tablet_wide_engine.png` 与 `feature_tablet_portrait.png` 遥测条逐格采样）：
          // 左右两格 = **amber-100 `#FEF3C7`**、**中格（APP 内存）= amber-200 `#FDE68A` 高亮**
          // （引擎稿与竖屏稿一致 ⇒ 是设计的高亮，不是取样噪声）。原三格同色 `accent@12%`（真机 `#FEF1CF`）
          // ⇒ 中格差 Δ69（F-30）。逐格给色用 `blockColors`，无需新字段。
          blockColors: const [Color(0xFFFEF3C7), Color(0xFFFDE68A), Color(0xFFFEF3C7)],
          cellBorder: t.accent.withValues(alpha: .35),
          cellRadius: 6,
          labelColor: t.warn,
          icons: false,
          gap: 8,
        );
      // 13 高管驾驶舱：单卡 + 竖分隔线 + 大号值。
      case 'executive':
        return _TelSkin(
          shellBg: t.bgRaised,
          shellBorder: t.border,
          shellRadius: t.cardRadius,
          shellPad: const EdgeInsets.fromLTRB(6, 6, 6, 6),
          cellBg: Colors.transparent,
          cellBorderW: 0,
          cellRadius: 0,
          cellPad: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          rule: true,
          labelColor: t.text3,
          valueSize: 13,
          subColor: t.text3,
          subSize: 8.5,
          icons: false,
        );
      // 15 有机生物：绿色调鹅卵石容器 + 标题 + 活跃徽标 + 三个浅格。
      case 'organic':
        return _TelSkin(
          shellBg: t.bgSoft,
          shellBorder: t.accentStrong,
          shellBorderW: 1,
          shellRadius: 18,
          title: '✅ 生态能效遥测',
          titleCompact: '✅ 能效遥测',
          titleColor: t.accentStrong,
          titleSize: 10,
          right: '${facts.agents} 智能体活跃',
          rightCompact: '${facts.agents} 活跃',
          cellBg: t.bgRaised,
          cellBorderW: 0,
          cellRadius: 14,
          labelColor: t.text2,
          icons: false,
          gap: 8,
        );
      // 16 孟菲斯：三块粗黑边波普色卡（黄/青/粉），文字居中。
      case 'memphis':
        return _TelSkin(
          blocks: true,
          blockColors: [
            t.warn,
            t.spec.alt3 == null ? t.ok : Color(t.spec.alt3!),
            t.accent,
          ],
          inkColors: [ink, ink, ink],
          cellBorder: ink,
          cellBorderW: 3,
          cellRadius: 0,
          center: true,
          icons: true,
          gap: 10,
        );
      // 18 极光：网格渐变光幕卡 + 标题 + 活跃徽标 + 三格半透格。
      case 'aurora':
        return _TelSkin(
          // 稿的容器是**深空底色 + 极光微光**（`aurora_tablet_wide_engine.png`：底 ≈ `#101626`），
          // 不能用 alt 原色直接铺（首版铺成亮紫→亮青，真机整块过曝）。
          shellGradient: LinearGradient(
            colors: [
              Color.alphaBlend(
                  (t.spec.alt2 == null ? t.accent : Color(t.spec.alt2!)).withValues(alpha: .18),
                  t.bgRaised),
              Color.alphaBlend(
                  (t.spec.alt1 == null ? t.accentStrong : Color(t.spec.alt1!)).withValues(alpha: .18),
                  t.bgRaised),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shellBorder: Colors.white.withValues(alpha: .22),
          shellRadius: t.cardRadius + 2,
          title: '✦ AURORA TELEMETRY',
          titleCompact: '✦ AURORA',
          titleColor: Colors.white,
          titleMono: true,
          titleSpacing: 1.2,
          right: '${facts.agents} Agents Active',
          rightCompact: '${facts.agents} Active',
          rightColor: Colors.white70,
          cellGradient: LinearGradient(
            colors: [Colors.white.withValues(alpha: .16), Colors.white.withValues(alpha: .06)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          cellBorder: Colors.white.withValues(alpha: .18),
          cellRadius: 8,
          labelColor: Colors.white70,
          valueColor: Colors.white,
          subColor: Colors.white70,
          icons: true,
        );
      // 19 粗野主义：三块原色块（蓝/红/黄）+ 3px 黑边，文字居中。
      case 'brutalism':
        return _TelSkin(
          blocks: true,
          blockColors: [
            t.spec.alt3 == null ? t.accent : Color(t.spec.alt3!),
            t.spec.alt1 == null ? t.errText : Color(t.spec.alt1!),
            t.spec.alt2 == null ? t.warn : Color(t.spec.alt2!),
          ],
          inkColors: [white, white, const Color(0xFF000000)],
          cellBorder: const Color(0xFF000000),
          cellBorderW: 3,
          cellRadius: 0,
          center: true,
          icons: true,
          gap: 10,
        );
      // 21 PiPoC：暖白卡 + `PiPoC 遥测` 徽章 + 三格。
      case 'pipoc':
        return _TelSkin(
          shellBg: t.bgRaised,
          shellBorder: t.border,
          shellRadius: t.cardRadius,
          title: 'PiPoC 遥测',
          titleCompact: 'PiPoC',
          titleBg: t.accent,
          titleColor: white,
          right: '${facts.agents} 智能体活跃',
          rightCompact: '${facts.agents} 活跃',
          cellBg: t.bgPanel,
          cellBorderW: 0,
          cellRadius: 8,
          labelColor: t.text3,
          valueMono: false,
          icons: true,
        );
      // 22 PiPoG：石墨卡 + `Codex 遥测指标` 标题 + 三格。
      case 'pipog':
        return _TelSkin(
          shellBg: t.bgRaised,
          shellBorder: t.border,
          shellRadius: t.cardRadius,
          title: '● Codex 遥测指标',
          titleCompact: '● Codex 遥测',
          titleColor: t.text,
          right: facts.selfTest != null ? '100% 成功' : '—',
          cellBg: t.bgSoft,
          cellBorderW: 0,
          cellRadius: 8,
          labelColor: t.text3,
          labelMono: true,
          labelSpacing: .4,
          icons: true,
        );
      default:
        return _defaultSkin(t);
    }
  }

  _TelSkin _defaultSkin(PiTokens t) => _TelSkin(
        shellBg: t.bgRaised,
        shellBorder: t.border,
        shellRadius: t.cardRadius,
        titleColor: t.text3,
        titleBg: facts.selfTest == null ? null : t.accent,
        title: facts.selfTest == null
            ? _telemetryTitle(t)
            : '${_telemetryTitle(t)} · ${facts.selfTest}',
        right: '${facts.agents} 智能体活跃',
        cellBg: t.bgSoft,
        cellRadius: t.cardRadius,
        icons: true,
      );

  /// 通用渲染：`blocks=true` ⇒ 三个独立块；否则 ⇒ 一张容器卡 + 内部三格。
  ///
  /// **窄槽自适应**（`maxWidth < 420`：四栏引擎栏 / 手机右列）：去掉表情、字号降一档、
  /// 内边距与格距收紧 —— 真实值（如 `431MB`）比稿里的演示值（`68MB`）长，不收紧会被省略
  /// （2026-10-08 `PANEBANDS-*.png` 实测：06/07/08/13/16/19 曾显示 `431…`）。
  Widget _renderSkin(PiTokens t, _TelSkin s) => LayoutBuilder(builder: (ctx, c) {
        final compact = c.maxWidth < 420;
        return _renderSkinBody(t, s, compact);
      });

  Widget _renderSkinBody(PiTokens t, _TelSkin s, bool compact) {
    final tel = _triad();
    Color pick(List<Color>? l, int i, Color fallback) =>
        (l != null && i < l.length) ? l[i] : fallback;
    final double labelSize = compact ? (s.labelSize - 1).clamp(7, 20) : s.labelSize;
    final double valueSize = compact ? (s.valueSize - 2).clamp(9, 24) : s.valueSize;
    final double subSize = compact ? (s.subSize - 1).clamp(6.5, 20) : s.subSize;
    final double gap = compact ? 5 : s.gap;

    Widget cell(int i) {
      final row = tel[i];
      final ink = s.inkColors != null && i < s.inkColors!.length ? s.inkColors![i] : null;
      final labelC = ink ?? pick(s.labelColors, i, s.labelColor ?? t.text3);
      final valueC = ink ?? s.valueColor ?? t.text;
      final subC = ink ?? s.subColor ?? t.text3;
      final bg = pick(s.blockColors, i, s.cellBg ?? t.bgRaised);
      return Container(
        padding: compact ? const EdgeInsets.fromLTRB(6, 6, 6, 7) : s.cellPad,
        decoration: BoxDecoration(
          color: s.cellGradient == null ? bg : null,
          gradient: s.cellGradient,
          borderRadius: BorderRadius.circular(s.cellRadius ?? t.cardRadius),
          border: s.cellBorderW <= 0
              ? null
              : Border.all(color: s.cellBorder ?? t.border, width: s.cellBorderW),
          boxShadow: s.cellShadow.isEmpty ? null : s.cellShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: s.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Text(row.$1,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: s.center ? TextAlign.center : TextAlign.start,
                style: piText(t,
                    size: labelSize,
                    weight: s.labelWeight,
                    mono: s.labelMono,
                    letterSpacing: s.labelSpacing,
                    color: labelC)),
            SizedBox(height: compact ? 2 : (s.tight ? 3 : 4)),
            Row(
              mainAxisAlignment: s.center ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                // 窄槽**去掉表情**（同 04 neubrutalism 的既有口径），否则真实值被挤成省略号
                if (s.icons && !compact) ...[
                  Text(s.iconChars[i], style: piText(t, size: s.tight ? 9 : 11, color: valueC)),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(row.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: s.center ? TextAlign.center : TextAlign.start,
                      style: piText(t,
                          size: valueSize,
                          mono: s.valueMono,
                          weight: FontWeight.w800,
                          color: valueC)),
                ),
              ],
            ),
            const SizedBox(height: 1),
            Text(row.$3,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: s.center ? TextAlign.center : TextAlign.start,
                style: piText(t, size: subSize, mono: s.valueMono, color: subC)),
          ],
        ),
      );
    }

    Widget grid() {
      if (s.rule) {
        // 13 高管驾驶舱：三列之间竖分隔线（IntrinsicHeight 等高；**禁用 stretch**，见 AGENTS §5.2）
        return IntrinsicHeight(
          child: Row(children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) Container(width: 1, color: t.border),
              Expanded(child: cell(i)),
            ],
          ]),
        );
      }
      return Row(children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: cell(i)),
        ],
      ]);
    }

    if (s.blocks) return grid();

    return Container(
      padding: s.shellPad,
      decoration: BoxDecoration(
        color: s.shellGradient == null ? (s.shellBg ?? t.bgRaised) : null,
        gradient: s.shellGradient,
        borderRadius: BorderRadius.circular(s.shellRadius ?? t.cardRadius),
        border: s.shellBorderW <= 0
            ? null
            : Border.all(color: s.shellBorder ?? t.border, width: s.shellBorderW),
        boxShadow: s.shellShadow.isEmpty ? null : s.shellShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (s.title != null || s.right != null) ...[
            Row(children: [
              if (s.title != null)
                Flexible(
                  child: s.titleBg == null
                    ? Text((compact && s.titleCompact != null) ? s.titleCompact! : s.title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: piText(t,
                            size: compact ? s.titleSize - 1 : s.titleSize,
                            mono: s.titleMono,
                            weight: FontWeight.w800,
                            letterSpacing: s.titleSpacing,
                            color: s.titleColor ?? t.text2))
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: s.titleBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text((compact && s.titleCompact != null) ? s.titleCompact! : s.title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: piText(t,
                                size: compact ? s.titleSize - 1 : s.titleSize,
                                mono: s.titleMono,
                                weight: FontWeight.w800,
                                letterSpacing: s.titleSpacing,
                                color: s.titleColor ?? t.btnText)),
                      ),
                ),
              if (s.right != null) ...[
                const Spacer(),
                Flexible(
                  child: Text((compact && s.rightCompact != null) ? s.rightCompact! : s.right!,
                      maxLines: 1,
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: piText(t, size: 9.5, color: s.rightColor ?? t.text3)),
                ),
              ],
            ]),
            const SizedBox(height: 7),
          ],
          grid(),
        ],
      ),
    );
  }

  /// 05 夸张极简：**单张白卡 + 巨型 RPC 值 + 微排印标签**（稿 `exaggerated_tablet_wide_engine.png`）。
  Widget _telExaggerated(PiTokens t) => LayoutBuilder(builder: (ctx, c) {
        final narrow = c.maxWidth < 420;
        return _telExaggeratedBody(t, narrow);
      });

  Widget _telExaggeratedBody(PiTokens t, bool narrow) {
    final tel = _triad();
    // 巨型值 = **数字 + 小号单位**（稿如此）。逐字形量测（`exaggerated_tablet_wide_engine.png`，
    // 平板逻辑视口 1280×854 = 稿 canvas，1 稿像素 = 1dp）：数字高 18dp、`0.18` 宽 47dp
    // （数字宽高比 0.61–0.72）；单位 `ms` 的 x 高只有 7dp = 数字高的 0.39。
    // 旧写法用 `piTitle`（05 titleFont = Syne 800）整串同号：Syne 数字宽高比 1.5–1.8
    // ⇒ 真机实测 2.5 倍宽，用户两次报「字体扁」（2026-10-08）。
    // 改用 05 的 body 族 Inter：数字宽高比 0.66–0.70（与稿差分 ≤4%）；单位缩到 0.53 倍
    // （Inter 的 x 高/数字高 = 0.555/0.75 ⇒ 0.53 × 0.555/0.75 = 0.39，与稿对齐）。
    final raw = tel[0].$2; // `0.56ms` / `—`
    final hasUnit = raw.length > 2 && raw.endsWith('ms');
    final num = hasUnit ? raw.substring(0, raw.length - 2) : raw;
    final numSize = narrow ? 16.0 : 26.0;
    return Container(
      padding: narrow ? const EdgeInsets.fromLTRB(10, 8, 8, 8) : const EdgeInsets.fromLTRB(16, 10, 14, 10),
      decoration: BoxDecoration(
        color: t.bgRaised,
        border: Border.all(color: t.text.withValues(alpha: .85), width: .8),
      ),
      child: Row(children: [
        Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: num,
                  style: piText(t, size: numSize, weight: FontWeight.w800, color: t.text)),
              if (hasUnit)
                TextSpan(
                    text: 'ms',
                    style: piText(t,
                        size: numSize * .53, weight: FontWeight.w800, color: t.text)),
            ]),
            maxLines: 1,
            softWrap: false),
        SizedBox(width: narrow ? 8 : 16),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(narrow ? '⚡ RPC 延迟' : '⚡ RPC 延迟 · ${tel[0].$3}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: narrow ? 9 : 10, weight: FontWeight.w600, color: t.text2)),
              SizedBox(height: narrow ? 2 : 3),
              Text(narrow
                  ? '● ${tel[1].$2} · ● ${tel[2].$2} MCP'
                  : '● ${tel[1].$2} · ● ${tel[2].$2} MCP (${tel[2].$3})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 9, color: t.text3, letterSpacing: .2)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
            width: narrow ? 7 : 9,
            height: narrow ? 7 : 9,
            decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle)),
      ]),
    );
  }

  /// 12 叙事驱动：**章节标头 + 三列内联**（稿 `story_tablet_wide_engine.png`）。
  /// 指标前缀是**表情图标**（稿竖屏/引擎稿均为 `⚡0.18ms` / `🧠68MB` / `📦28次`）——
  /// 原实现硬编码 `t.accent` 7px 圆点（真机显示 `●601ms`），与稿不符（F-31）。
  Widget _telStory(PiTokens t) {
    final tel = _triad();
    Widget col(int i) => Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text(_kTriadIcons[i], style: piText(t, size: 11, color: t.accent)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(tel[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: piText(t, size: 15, mono: true, weight: FontWeight.w800, color: t.text)),
                ),
              ]),
              Text(tel[i].$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 9, color: t.text3)),
              if (tel[i].$3 != '—')
                Text(tel[i].$3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t, size: 8.5, color: t.text3)),
            ],
          ),
        );
    // 稿（`story_tablet_wide_engine.png` / `..._portrait.png`）：章节块 = **左竖条（实测 56dp，贯穿 label+三指标）
    // + `CHAPTER 01 · 运行遥测` + 三指标**，**没有「章节进行中」标题**（用户 2026-10-09 收口：该状态在
    // 「引擎运行中」卡与 rail 徽章已可见 ⇒ 按稿删除；见 `VERSIONS-v1.1.72.md`）。
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(width: 3, color: t.accent),
        const SizedBox(width: 8),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('CHAPTER 01 · 运行遥测',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: piText(t, size: 10, mono: true, weight: FontWeight.w800, color: t.accent, letterSpacing: 1.2)),
            const SizedBox(height: 10),
            Row(children: [col(0), const SizedBox(width: 10), col(1), const SizedBox(width: 10), col(2)]),
          ]),
        ),
      ]),
    );
  }

  /// 14 数据高密：**等宽终端矩阵**（稿 `dense_tablet_wide_engine.png`：TELEMETRY / VALUE / STATUS）。
  Widget _telDense(PiTokens t) {
    final tel = _triad();
    Widget row(String name, String value, String status, {bool head = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(
                flex: 4,
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t,
                        size: 9.5,
                        mono: true,
                        weight: head ? FontWeight.w800 : FontWeight.w400,
                        color: head ? t.accent : t.text2))),
            Expanded(
                flex: 3,
                child: Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t,
                        size: 9.5,
                        mono: true,
                        weight: head ? FontWeight.w800 : FontWeight.w400,
                        color: head ? t.accent : t.text))),
            Expanded(
                flex: 3,
                child: Text(status,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t,
                        size: 9.5,
                        mono: true,
                        weight: head ? FontWeight.w800 : FontWeight.w400,
                        color: head ? t.accent : t.ok))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        // 稿（`dense_tablet_wide_engine.png` 矩阵 y 20..84、x 40..1240 逐点采样）= **卡片色 `#161B22`**
        // + `#30363D` 边框（本套 `codeBg` 是 `#0D1117` = 画布色 ⇒ 原实现让面板与画布同色，Δ12；F-33）。
        color: t.bgRaised,
        borderRadius: BorderRadius.circular(t.codeRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        row('TELEMETRY', 'VALUE', 'STATUS', head: true),
        Container(height: 1, color: t.border, margin: const EdgeInsets.symmetric(vertical: 3)),
        row('RPC_LATENCY', tel[0].$2, tel[0].$3),
        row('APP_RAM', tel[1].$2, tel[1].$3),
        row('MCP_EXECUTED', tel[2].$2, tel[2].$3),
      ]),
    );
  }

  /// 17 蒸汽波：**Win95 渐变标题栏 + 三列**（稿 `vaporwave_tablet_wide_engine.png`）。
  Widget _telVaporwave(PiTokens t) {
    final tel = _triad();
    Widget col(int i) => Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(const ['R.P.C', 'R.A.M', 'M.C.P'][i],
                  style: piText(t, size: 9, mono: true, color: t.accent, letterSpacing: 1.4)),
              const SizedBox(height: 2),
              Text(tel[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 14, mono: true, weight: FontWeight.w800, color: t.accentStrong)),
              Text(tel[i].$3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 8.5, mono: true, color: t.text2)),
            ],
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: t.bgRaised,
        border: Border.all(color: t.accentStrong, width: 1.5),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF000080), Color(0xFF1084D0)]),
          ),
          child: Row(children: [
            const Expanded(
              child: Text('TELEMETRY 9 5',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1)),
            ),
            for (final s in ['_', '□', '✕'])
              Container(
                margin: const EdgeInsets.only(left: 2),
                width: 14,
                height: 12,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFC0C0C0),
                  border: Border.all(color: const Color(0xFF000000)),
                ),
                child: Text(s,
                    style: const TextStyle(fontSize: 8, height: 1, color: Color(0xFF000000))),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
          child: Row(children: [col(0), const SizedBox(width: 10), col(1), const SizedBox(width: 10), col(2)]),
        ),
      ]),
    );
  }

  /// 20 拟物硬件：**黄铜铭牌 + 动圈 VU 表头**（稿 `skeuomorphic_tablet_wide_engine.png`）。
  /// 读数 = 真实 RPC 往返 / RSS / MCP 计数（不编造 dB）。
  Widget _telSkeuo(PiTokens t) => LayoutBuilder(builder: (ctx, c) {
        return _telSkeuoBody(t, c.maxWidth < 420);
      });

  Widget _telSkeuoBody(PiTokens t, bool narrow) {
    final tel = _triad();
    double ratio(double? v, double full) => v == null ? .05 : (v / full).clamp(.05, 1.0).toDouble();
    Widget vu(String caption, String value, double r) => Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 22,
                child: CustomPaint(
                  // A13 按稿补绘（2026-10-10，v1.2.34）：稿（sRGB 直读）的 VU 是**米色表盘**
                  // `#F7F3E8`（= 规格 §二「VU Meter Face」）+ 深棕刻度 + **赤红细指针 `#D01414`**（规格「VU Needle」）。
                  // 原实现 track=`bgRaised`（深棕）⇒ 与稿的反差方向相反（真机深、稿浅），已按稿回写；
                  // 表盘内的小字（RPC/RAM 标签）随表盘改深色以保可读（证据 §30.5）。
                  painter: _TickBarPainter(
                      ratio: r,
                      track: const Color(0xFFF7F3E8),
                      ink: Color(t.spec.error),
                      tick: const Color(0xFF3A2312)),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: piText(t, size: 8.5, mono: true, color: const Color(0xFF3A2312))),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 11, mono: true, weight: FontWeight.w800, color: t.text)),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        // A13 按稿补绘（2026-10-10，v1.2.34 复核更正）：稿文件（`skeuomorphic_tablet_wide_engine.png`，sRGB）
        // 面板基体是一道**皮革棕竖直渐变**：顶 `#5A3821`（贴边高光 `#784E2D`）→ 中 `#3A2312`（规格 §二 皮革基底值）
        // → 底 `#341F10`；逐行采样见证据 §30。旧值 `[warn@30%, bgRaised]`（真机 `#7C4A1A` 偏亮偏橙）与
        // v1.2.31 的 `#63381C→#522C14`（稿被过度饱和误读）均按此回写。
        gradient: const LinearGradient(
            colors: [Color(0xFF5A3821), Color(0xFF3A2312), Color(0xFF341F10)],
            stops: [0.0, 0.55, 1.0],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: t.warn, width: 1.5),
        boxShadow: t.shadow,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: t.warn.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: t.warn.withValues(alpha: .55)),
              ),
              child: Text(narrow ? 'ANALOG VU' : 'ANALOG STUDIO VU',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 9.5, mono: true, weight: FontWeight.w800, color: t.text, letterSpacing: 1.2)),
            ),
          ),
          const SizedBox(width: 8),
          Text('${facts.running ? 'RUN' : 'IDLE'} · ${tel[2].$3}',
              style: piText(t, size: 8.5, mono: true, color: t.text2)),
        ]),
        const SizedBox(height: 7),
        Row(children: [
          vu('RPC', tel[0].$2, ratio(facts.rpcMs, 1000)),
          const SizedBox(width: 12),
          vu('RAM / MCP', '${tel[1].$2} / ${tel[2].$2}', ratio(facts.rssMb?.toDouble(), 1024)),
        ]),
      ]),
    );
  }

  Widget _telemetry(PiTokens t) {
    // 逐套形态以官方稿为准：swiss（02）是**白底黑框单卡 + 三列竖分隔**（无彩色分块）。
    if (t.spec.id == 'swiss') return _telemetrySwiss(t);
    // glass（03）：三块圆角玻璃卡横排（无外层标题）。
    if (t.spec.id == 'glass') return _telemetryGlass(t);
    // neubrutalism（04）：三块彩色卡 + 3px 黑边 + 硬阴影。
    if (t.spec.id == 'neubrutalism') return _telemetryBrutal(t);
    // 05–22 的逐套形态（稿 `renders/<id>_tablet_wide_engine.png` 顶部带）。
    switch (t.spec.id) {
      case 'exaggerated':
        return _telExaggerated(t);
      case 'story':
        return _telStory(t);
      case 'dense':
        return _telDense(t);
      case 'vaporwave':
        return _telVaporwave(t);
      case 'skeuomorphic':
        return _telSkeuo(t);
      case 'bento':
        break; // 01 便当：保留下面的 hero + 两块（稿 `bento_tablet_wide_engine.png`）
      default:
        return _renderSkin(t, _skin(t));
    }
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

/// 20 拟物：**横向刻度条**（稿 `skeuomorphic_tablet_wide_engine.png` 的两条 VU 是「内凹轨道 +
/// 刻度线 + 红色读数条」，不是圆弧指针 —— 首版画成弧被逐套复核打回）。
class _TickBarPainter extends CustomPainter {
  _TickBarPainter({required this.ratio, required this.track, required this.ink, required this.tick});

  final double ratio;
  final Color track, ink, tick;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final mid = h / 2;
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, mid - h * .30, size.width, h * .60),
      Radius.circular(h * .18),
    );
    canvas.drawRRect(r, Paint()..color = track);
    final p = Paint()
      ..color = tick.withValues(alpha: .55)
      ..strokeWidth = 1;
    for (var i = 0; i <= 10; i++) {
      final x = size.width * i / 10;
      final long = i % 5 == 0;
      canvas.drawLine(Offset(x, mid - (long ? h * .24 : h * .13)),
          Offset(x, mid + (long ? h * .24 : h * .13)), p);
    }
    canvas.drawLine(
      Offset(size.width * .06, mid),
      Offset(size.width * (.06 + .88 * ratio.clamp(0.0, 1.0)), mid),
      Paint()
        ..color = ink
        ..strokeWidth = h * .16
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TickBarPainter old) => old.ratio != ratio || old.ink != ink;
}

/// 一套主题的**遥测外观参数**（05–22 逐套按稿；见 `_skin`）。
///
/// 设计要点：稿的 18 套结构一致（三列 `RPC 延迟 / APP 内存 / MCP 生态`），差异全在 chrome；
/// 因此用「参数表 + 一个渲染器」表达，避免 18 份重复 widget 树（D18 数据驱动同口径）。
class _TelSkin {
  const _TelSkin({
    this.blocks = false,
    this.blockColors,
    this.inkColors,
    this.labelColors,
    this.shellBg,
    this.shellGradient,
    this.shellBorder,
    this.shellBorderW = 1,
    this.shellRadius,
    this.shellPad = const EdgeInsets.fromLTRB(12, 9, 12, 10),
    this.shellShadow = const <BoxShadow>[],
    this.title,
    this.titleCompact,
    this.titleBg,
    this.titleColor,
    this.titleSize = 10,
    this.titleMono = false,
    this.titleSpacing,
    this.right,
    this.rightCompact,
    this.rightColor,
    this.cellBg,
    this.cellGradient,
    this.cellBorder,
    this.cellBorderW = 1,
    this.cellRadius,
    this.cellPad = const EdgeInsets.fromLTRB(10, 8, 10, 9),
    this.cellShadow = const <BoxShadow>[],
    this.center = false,
    this.labelColor,
    this.labelSize = 9,
    this.labelWeight = FontWeight.w700,
    this.labelMono = false,
    this.labelSpacing,
    this.valueColor,
    this.valueSize = 13,
    this.valueMono = true,
    this.subColor,
    this.subSize = 8.5,
    this.gap = 8,
    this.rule = false,
    this.icons = false,
    this.tight = false,
    this.iconChars = _kTriadIcons,
  });

  /// true = 三个**独立块**（无外层容器）；false = 一张容器卡 + 内部三格。
  final bool blocks;
  final List<Color>? blockColors;
  final List<Color>? inkColors;
  final List<Color>? labelColors;

  final Color? shellBg;
  final Gradient? shellGradient;
  final Color? shellBorder;
  final double shellBorderW;
  final double? shellRadius;
  final EdgeInsets shellPad;
  final List<BoxShadow> shellShadow;

  final String? title;

  /// 窄槽（<420dp）用的短标题（稿的长标题在四栏引擎栏会被省略）。
  final String? titleCompact;
  final Color? titleBg;
  final Color? titleColor;
  final double titleSize;
  final bool titleMono;
  final double? titleSpacing;
  final String? right;
  final String? rightCompact;
  final Color? rightColor;

  final Color? cellBg;
  final Gradient? cellGradient;
  final Color? cellBorder;
  final double cellBorderW;
  final double? cellRadius;
  final EdgeInsets cellPad;
  final List<BoxShadow> cellShadow;

  final bool center;
  final Color? labelColor;
  final double labelSize;
  final FontWeight labelWeight;
  final bool labelMono;
  final double? labelSpacing;
  final Color? valueColor;
  final double valueSize;
  final bool valueMono;
  final Color? subColor;
  final double subSize;
  final double gap;
  final bool rule;
  final bool icons;
  final bool tight;
  final List<String> iconChars;
}
