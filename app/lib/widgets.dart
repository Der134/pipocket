/// 共享组件：工具调用折叠卡 / 思考折叠卡 / 上下文条 / 状态点 / 模型 chip。
library;
/// 静态版只摆假数据；批次3 由 tool_execution_* 事件驱动的状态机替换。
import 'package:flutter/material.dart';
import 'theme.dart';

class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color, this.size = 9});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: color.withValues(alpha: .3), blurRadius: 6, spreadRadius: 2)]),
      );
}

/// 工具调用折叠卡：折叠行 = 工具名 + 参数摘要 + 耗时；展开 = 完整输出（等宽）。
class ToolCallCard extends StatelessWidget {
  const ToolCallCard({super.key, required this.toolName, required this.args, required this.output, this.seconds, this.running = false});
  final String toolName, args, output;
  final String? seconds;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: EdgeInsets.zero,
          leading: Icon(running ? Icons.play_circle_outline : Icons.terminal, color: p.accent, size: 20),
          title: Text('$toolName  $args', style: TextStyle(fontSize: 13, color: p.onSurface), maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: seconds == null ? null : Text('exit 0 · $seconds', style: TextStyle(fontSize: 11, color: p.onSurfaceDim)),
          children: [
            Container(
              width: double.infinity,
              color: p.scaffold,
              padding: const EdgeInsets.all(12),
              child: Text(output, style: TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.5, color: p.onSurface)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 思考折叠卡：默认收起，标题带耗时。
class ThinkingCard extends StatelessWidget {
  const ThinkingCard({super.key, required this.text, this.seconds});
  final String text;
  final String? seconds;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          leading: Icon(Icons.psychology_alt_outlined, color: p.warn, size: 20),
          title: Text('思考过程${seconds == null ? '' : ' · $seconds'}', style: TextStyle(fontSize: 13, color: p.onSurfaceDim)),
          children: [Align(alignment: Alignment.centerLeft, child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.6, color: p.onSurfaceDim)))],
        ),
      ),
    );
  }
}

/// 上下文用量条 + 费用行（对应 get_session_stats.contextUsage，percent 为 0~1 小数）。
class ContextBar extends StatelessWidget {
  const ContextBar({super.key, this.percent = 0.23, this.cost = r'$0.41'});
  final double percent;
  final String cost;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: percent.clamp(0.0, 1.0), minHeight: 4, backgroundColor: p.surfaceAlt, color: p.warn)),
      const SizedBox(height: 5),
      Text('上下文 ${(percent * 100).toStringAsFixed(0)}% · 本会话 $cost · 输入 62k / 输出 3.1k · settled',
          style: TextStyle(fontSize: 11, color: p.onSurfaceDim)),
    ]);
  }
}

class ModelChip extends StatelessWidget {
  const ModelChip({super.key, required this.label, this.selected = false, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    // ISSUE-037：自绘 chip 对 TalkBack 是"一坨文字"，标成按钮并带选中态
    // 窄屏适配：模型名可能很长，限宽 + 省略号，避免把整行撑出屏幕（手机 360dp）。
    return Semantics(
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: selected ? p.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: selected ? p.accent : p.onSurfaceDim.withValues(alpha: .4)),
            ),
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: selected ? p.accent : p.onSurfaceDim)),
          ),
        ),
      ),
    );
  }
}

/// 主题取值便利入口：避免每处都 Theme.of().copyWith 手挖 token。
class PaletteScope extends InheritedWidget {
  const PaletteScope({super.key, required this.palette, required super.child});
  final Palette palette;
  static Palette of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<PaletteScope>()!.palette;
  @override
  bool updateShouldNotify(PaletteScope old) => old.palette != palette;
}
