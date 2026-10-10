/// PiPocket 基础组件库 v2：全部基于 PiTokens，无 Material 默认外观依赖。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';

/// 应用 logo：圆角方块 + π 字母（设计稿 low-fi 标记，PiPoC/PiPoG 通过 token 区分）。
class PiLogo extends StatelessWidget {
  const PiLogo({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final bg = t.brandBg;
    final fg = t.brandFg;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: Text(
        'π',
        style: piText(t, size: size * 0.5, weight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// 32dp 图标按钮（热区自动扩到 48）。
class PiIconButton extends StatelessWidget {
  const PiIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.active = false,
    this.size = 32,
    this.iconSize = 17,
    this.color,
    this.badge,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool active;
  final double size, iconSize;
  final Color? color;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final fg = color ?? (active ? t.text : t.text2);
    final btn = Semantics(
      button: true,
      label: tooltip,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: Material(
            color: active ? t.bgSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(icon, size: iconSize, color: fg),
                    if (badge != null)
                      Positioned(
                        right: 2,
                        top: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: t.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(badge!, style: piText(t, size: 7.5, color: Colors.white)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// 胶囊 chip（模型/思考档位/命令/已加载等）。
class PiChip extends StatelessWidget {
  const PiChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.leading,
    this.trailing,
    this.mono = false,
    this.height = 25,
    this.fontSize = 11.5,
    this.maxWidth,
    this.accentText = false,
    this.bg,
    this.fg,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;
  final bool mono;
  final double height, fontSize;
  final double? maxWidth;
  final bool accentText;

  /// 显式底色/字色（设计稿里同一行的键有不同填充：模型键=强调色实底白字，
  /// 思考/指标键=主题暖色实底深字）。为 null 时保持原语义（默认浅底 + 次级字色）。
  final Color? bg;
  final Color? fg;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
        child: Material(
          color: bg ?? (selected ? t.bgSoft : Colors.transparent),
          borderRadius: BorderRadius.circular(t.chipRadius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(t.chipRadius),
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(t.chipRadius),
                border: Border.all(
                  color: bg != null
                      ? Colors.transparent
                      : (selected ? t.borderStrong : t.border),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 5)],
                  Flexible(
                    // 「逐个文字」优先：放不下时**缩放字号**，不用省略号丢字
                    // （用户 2026-10-08：长 provider 如 `opencode-go · deepseek-v4-pro` 被截成 `…`）。
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: piText(
                          t,
                          size: fontSize,
                          mono: mono,
                          color: fg ??
                              (accentText
                                  ? t.accentStrong
                                  : (selected ? t.text : t.text2)),
                          weight: (fg != null || accentText) ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 5), trailing!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 状态点（可选脉冲）。
class PiStatusDot extends StatefulWidget {
  const PiStatusDot({super.key, required this.color, this.size = 7, this.pulse = false});
  final Color color;
  final double size;
  final bool pulse;

  @override
  State<PiStatusDot> createState() => _PiStatusDotState();
}

class _PiStatusDotState extends State<PiStatusDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: widget.color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: widget.color.withValues(alpha: .35), blurRadius: 6, spreadRadius: 1.5),
        ],
      ),
    );
    if (!widget.pulse) return dot;
    return FadeTransition(
      opacity: Tween(begin: 1.0, end: 0.35).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeInOut),
      ),
      child: dot,
    );
  }
}

/// 线框卡片：bgRaised + 描边 + 分级微影（B 风格带暖影）。
class PiCard extends StatelessWidget {
  const PiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.color,
    this.borderColor,
    this.radius,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color, borderColor;
  final double? radius;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final r = radius ?? t.cardRadius;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? t.bgRaised,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(
          color: borderColor ?? t.border,
          width: borderColor == null ? t.cardBorderWidth : 1,
        ),
        boxShadow: shadow ? t.shadow : null,
      ),
      child: child,
    );
  }
}

/// 主按钮（A: 白底黑字 / B: 橙底白字；由 token 决定）。
class PiPrimaryButton extends StatelessWidget {
  const PiPrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.height = 34,
    this.fontSize = 12.5,
    this.expand = true,
    this.danger = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final double height, fontSize;
  final bool expand;
  final bool danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final bg = danger ? t.errText : t.btn;
    final fg = danger ? Colors.white : t.btnText;
    final List<Color>? grad =
        (!danger && t.btnGradient != null && t.btnGradient!.isNotEmpty) ? t.btnGradient : null;
    final child = Material(
      color: Colors.transparent,
      borderRadius: t.btnBorderRadius,
      child: Ink(
        decoration: BoxDecoration(
          color: grad == null ? (onTap == null ? bg.withValues(alpha: .45) : bg) : null,
          gradient: grad == null ? null : LinearGradient(colors: grad),
          borderRadius: t.btnBorderRadius,
          border: t.cardBorderWidth > 1.2
              ? Border.all(color: t.border, width: t.cardBorderWidth)
              : null,
          boxShadow: t.btnShadow.isEmpty ? null : t.btnShadow,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: t.btnBorderRadius,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 6)],
                // ISSUE-064：label 必须是 Flexible。平板四栏的引擎面板只有 296dp
                // （内宽 240dp），而自检/安装回执会被塞进按钮文案——失败时是
                // 「自检失败：<friendlyError 首行>」这种 500dp 级长串，定宽 Row
                // 里必然 RenderFlex overflow（黄黑条）。省略号截断即可。
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: piText(t, size: fontSize, weight: FontWeight.w600, color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: child) : child;
  }
}

/// 幽灵按钮：描边 + 文本色。
class PiGhostButton extends StatelessWidget {
  const PiGhostButton({
    super.key,
    required this.label,
    this.onTap,
    this.height = 32,
    this.fontSize = 12,
    this.expand = true,
    this.danger = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final double height, fontSize;
  final bool expand, danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final fg = danger ? t.errText : t.text;
    final child = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(t.btnRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.btnRadius),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(t.btnRadius),
            border: Border.all(color: danger ? t.errBorder : t.borderStrong),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 6)],
              // ISSUE-064：同 PiPrimaryButton——四栏引擎面板里会有长文案/长回执。
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t, size: fontSize, color: fg)),
              ),
            ],
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: child) : child;
  }
}

/// 开关：40×23 圆钮 18（设计 D.1 规格）。
class PiSwitch extends StatelessWidget {
  const PiSwitch({super.key, required this.value, this.onChanged, this.semanticLabel});
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// A7 全补（2026-10-10）：开关本身无文本，语义树里是**无标签可点节点**（真机审计：设置页 3 个开关即此）。
  /// 传入该开关对应的设置名（如「自动压缩」），TalkBack 才会读出用途；不传则保持原行为（仅 `toggled`）。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final on = value;
    // 视觉 40×23（设计 D.1），热区扩到 48×48（可访问性 §6：触控目标 ≥48dp）。
    return Semantics(
      label: semanticLabel,
      toggled: on,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!on),
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 40,
              height: 23,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: on ? t.accent : t.bgSoft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: on ? t.accent : t.borderStrong),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 150),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: t.dark ? t.bgRaised : Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: t.dark ? null : t.shadow,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 分段单选（高度 27）。
class PiSegmented<T> extends StatelessWidget {
  const PiSegmented({
    super.key,
    required this.options,
    required this.value,
    this.onChanged,
    this.height = 27,
  });

  final List<({T value, String label})> options;
  final T value;
  final ValueChanged<T>? onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: t.bgSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final o in options)
            GestureDetector(
              onTap: onChanged == null || o.value == value ? null : () => onChanged!(o.value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: o.value == value ? t.segSelectedBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  o.label,
                  style: piText(
                    t,
                    size: 11.5,
                    color: o.value == value ? t.segSelectedFg : t.text2,
                    weight: o.value == value ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 小徽章（状态：已配置/运行中/耗时等）。
class PiBadge extends StatelessWidget {
  const PiBadge({
    super.key,
    required this.label,
    this.fg,
    this.bg,
    this.mono = true,
    this.fontSize = 10.5,
    this.dot = false,
  });

  final String label;
  final Color? fg, bg;
  final bool mono;
  final double fontSize;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final color = fg ?? t.ok;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg ?? color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[PiStatusDot(color: color, size: 6), const SizedBox(width: 4)],
          Text(label, style: piText(t, size: fontSize, mono: mono, color: color)),
        ],
      ),
    );
  }
}

/// 细进度条 + 可选宽度。
class PiProgressBar extends StatelessWidget {
  const PiProgressBar({
    super.key,
    required this.value,
    this.width = 104,
    this.color,
    this.height = 4,
  });
  final double value;
  final double width, height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(children: [
          Container(color: t.bgSoft),
          FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(color: color ?? t.accent),
          ),
        ]),
      ),
    );
  }
}

/// 行内图标 + 文本动作链接。
class PiTextAction extends StatelessWidget {
  const PiTextAction({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.color,
    this.fontSize = 11.5,
    this.underline = false,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final double fontSize;
  final bool underline;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final c = color ?? t.text3;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: fontSize + 1, color: c), const SizedBox(width: 4)],
            Text(
              label,
              style: piText(t, size: fontSize, color: c).copyWith(
                decoration: underline ? TextDecoration.underline : null,
                decorationColor: c,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 统一确认对话框（沿用 AlertDialog 但套 token 主题；返回 null 视为取消）。
Future<bool> piConfirm(
  BuildContext context, {
  required String title,
  String? body,
  String confirmText = '确认',
  String cancelText = '取消',
  bool danger = false,
  bool barrierDismissible = false,
}) async {
  final t = PiTokens.of(context);
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: body == null
          ? null
          : Text(body, style: piText(t, size: 13, height: 1.6, color: t.text2)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelText, style: piText(t, size: 13, color: t.text2)),
        ),
        PiPrimaryButton(
          label: confirmText,
          expand: false,
          height: 36,
          danger: danger,
          onTap: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 底部弹层统一入口。
Future<T?> piSheet<T>(BuildContext context, Widget child, {bool isScrollControlled = true}) {
  final t = PiTokens.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: t.bgRaised,
    builder: (_) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: child,
      ),
    ),
  );
}

/// 卡片小标题（11/600 字距 .5）。
class PiSectionLabel extends StatelessWidget {
  const PiSectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Row(
      children: [
        Text(
          text,
          style: piText(t, size: 11, weight: FontWeight.w600, color: t.text2, letterSpacing: .5),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}
