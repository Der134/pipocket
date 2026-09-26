/// 导航组件：PiRail（76/56dp）/ PiBottomNav（66dp 含手势区）。
library;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'primitives.dart';

class PiNavItem {
  const PiNavItem({required this.label, required this.icon, required this.selectedIcon});
  final String label;
  final IconData icon, selectedIcon;
}

const piNavItems = <PiNavItem>[
  PiNavItem(label: '引擎', icon: Icons.bolt_outlined, selectedIcon: Icons.bolt),
  PiNavItem(label: '会话', icon: Icons.notes_outlined, selectedIcon: Icons.notes),
  PiNavItem(label: '聊天', icon: Icons.chat_bubble_outline, selectedIcon: Icons.chat_bubble),
  PiNavItem(label: '设置', icon: Icons.wb_sunny_outlined, selectedIcon: Icons.wb_sunny),
];

/// 左侧导航轨：logo + 4 项 + 底部版本号。
class PiRail extends StatelessWidget {
  const PiRail({
    super.key,
    required this.index,
    required this.onSelect,
    this.iconOnly = false,
    this.version,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final bool iconOnly;
  final String? version;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final width = iconOnly ? 56.0 : 76.0;
    return Container(
      width: width,
      color: t.bgSide,
      padding: EdgeInsets.fromLTRB(0, iconOnly ? 10 : 14, 0, iconOnly ? 8 : 12),
      child: Column(children: [
        PiLogo(size: iconOnly ? 32 : 38),
        SizedBox(height: iconOnly ? 12 : 14),
        for (var i = 0; i < piNavItems.length; i++)
          _RailItem(
            item: piNavItems[i],
            selected: i == index,
            iconOnly: iconOnly,
            onTap: () => onSelect(i),
          ),
        const Spacer(),
        if (!iconOnly && version != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(version!, style: piText(t, size: 9.5, color: t.text3)),
          ),
      ]),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.item,
    required this.selected,
    required this.iconOnly,
    required this.onTap,
  });

  final PiNavItem item;
  final bool selected;
  final bool iconOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final fg = selected
        ? (t.isWarm ? t.accentStrong : t.text)
        : t.text2;
    final bg = selected
        ? (t.isWarm ? t.bgSoft : t.bgBubble)
        : Colors.transparent;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: iconOnly ? 6 : 9, vertical: 3),
      child: Tooltip(
        message: iconOnly ? item.label : '',
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(PiTokens.radiusRail),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(PiTokens.radiusRail),
            child: SizedBox(
              height: iconOnly ? 44.0 : 52.0,
              child: iconOnly
                  ? Icon(selected ? item.selectedIcon : item.icon, size: 20, color: fg)
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(selected ? item.selectedIcon : item.icon, size: 20, color: fg),
                        const SizedBox(height: 3),
                        Text(item.label, style: piText(t, size: 10.5, color: fg)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 底部导航（≤700dp）：66dp 含 8dp 手势区。
class PiBottomNav extends StatelessWidget {
  const PiBottomNav({super.key, required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      height: 58 + (bottomInset > 0 ? bottomInset : 8),
      padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset : 8),
      decoration: BoxDecoration(
        color: t.bgSide,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < piNavItems.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onSelect(i),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      i == index ? piNavItems[i].selectedIcon : piNavItems[i].icon,
                      size: 20,
                      color: i == index
                          ? (t.isWarm ? t.accentStrong : t.text)
                          : t.text3,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      piNavItems[i].label,
                      style: piText(
                        t,
                        size: 10,
                        color: i == index
                            ? (t.isWarm ? t.accentStrong : t.text)
                            : t.text3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == index ? t.accent : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
