/// 组件入口（兼容旧 import）：统一导出 token / 主题 / 基础组件，
/// 并保留旧组件名的适配实现（chat_page 迁移到 ui/chat.dart 后逐步删减）。
library;

import 'package:flutter/material.dart';

import 'ui/primitives.dart';

export 'theme.dart' show Palette, PaletteScope, PiTokens, PiDensity, resolveDensity, piText, piTitle;
export 'ui/primitives.dart';

/// 旧名保留：状态点。
class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color, this.size = 9});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => PiStatusDot(color: color, size: size);
}

/// 旧名保留：模型 chip（内部转发 PiChip）。
class ModelChip extends StatelessWidget {
  const ModelChip({super.key, required this.label, this.selected = false, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => PiChip(
        label: label,
        selected: selected,
        onTap: onTap,
        maxWidth: 240,
      );
}
