/// 导航组件：PiRail（76/56dp）/ PiBottomNav（66dp 含手势区）。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'primitives.dart';
import 'theme_effects.dart';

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

/// 轨道纵向尺寸（dp）。ISSUE-069：正常布局与「键盘态是否需要压缩」的判据共用同一组数，
/// 避免判据与实际布局各写一份数值而漂移（阈值用 [normalHeight] 计算）。
class _RailMetrics {
  const _RailMetrics({
    required this.topPad,
    required this.logo,
    required this.logoGap,
    required this.itemHeight,
    required this.bottomPad,
    required this.hasVersion,
  });

  factory _RailMetrics.of({required bool iconOnly, required bool hasVersion}) =>
      _RailMetrics(
        topPad: iconOnly ? 10.0 : 14.0,
        logo: iconOnly ? 32.0 : 38.0,
        logoGap: iconOnly ? 12.0 : 14.0,
        itemHeight: iconOnly ? 44.0 : 52.0,
        bottomPad: iconOnly ? 8.0 : 12.0,
        hasVersion: hasVersion,
      );

  final double topPad, logo, logoGap, itemHeight, bottomPad;
  final bool hasVersion;

  /// 单项占位 = 项高 + `_RailItem` 上下各 3dp 的外间距。
  static const double itemVPad = 3.0;
  double get itemBlock => itemHeight + 2 * itemVPad;

  /// 版本号块（9.5pt 文字 + 2dp 下间距）约 14dp，阈值里保守取 16dp。
  double get versionBlock => hasVersion ? 16.0 : 0.0;

  /// 正常（非键盘态）轨道装下 logo + 四项 + 版本号所需的固有高度。
  double get normalHeight =>
      topPad + logo + logoGap + piNavItems.length * itemBlock + versionBlock + bottomPad;
}

/// ISSUE-069：键盘态轨道压缩判据（纯数值函数）。
///
/// [available] = 轨道盒高度 − `viewInsets.bottom`，即**未被键盘覆盖、仍然可见**的那段高度；
/// [normalHeight] = [_RailMetrics.normalHeight]，[ime] = `viewInsets.bottom`。
///
/// 只有**键盘真的弹起**（`ime > 0`）且正常轨道装不下（留 4dp 余量）时才压缩：
/// - 无键盘态恒为 false ⇒ 走原布局（外观与改动前一致）；
/// - 竖屏走 [PiBottomNav]，根本不经过本函数；
/// - 平板/四栏（854/1280dp）的可用高度远大于阈值（阈值分别 ≈910dp / ≈484dp 的键盘高度），
///   真机 IME 达不到 ⇒ 不压缩。数值与复核见 `app/test/logic/rail_ime_layout_test.dart`。
bool piRailCompactForIme({
  required double ime,
  required double available,
  required double normalHeight,
}) =>
    ime > 0 && available < normalHeight + 4;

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
    // ISSUE-069：Shell 关了全局 IME 缩放（main.dart），键盘不压缩窗口、只画在窗口上；
    // 轨道盒底与窗口底边重合 ⇒ viewInsets.bottom 正好是「被键盘盖住的那段轨道高度」。
    // 改动前 PiRail 完全不消费 viewInsets，横屏（792dp，走 iconOnly 轨道）键盘弹起时
    // 「会话/聊天/设置」三项整体落在键盘带内（真机每项被盖 176px = 44dp）。
    final ime = MediaQuery.viewInsetsOf(context).bottom;
    final m = _RailMetrics.of(
      iconOnly: iconOnly,
      hasVersion: !iconOnly && version != null,
    );
    return PiPaneSurface(
      color: t.bgSide,
      child: SizedBox(
        width: width,
        child: LayoutBuilder(
          builder: (context, c) {
            // LayoutBuilder 直接量到轨道自己的盒高（已扣掉 SafeArea top），
            // 比用 MediaQuery.sizeOf 推算更稳（不受 Scaffold 是否消费 padding 影响）。
            final available = c.maxHeight - ime;
            if (piRailCompactForIme(
                ime: ime, available: available, normalHeight: m.normalHeight)) {
              return _compactRail(available, m);
            }
            return _normalRail(t, m);
          },
        ),
      ),
    );
  }

  /// 键盘态紧凑轨道：logo/版本号让位，四项均分「未被键盘覆盖的高度」。
  ///
  /// 用 `Expanded`（而不是固定项高）是判据的落点：Flex 精确等分这段高度，
  /// 四项既不溢出（无 RenderFlex overflow）、也不会有一项掉到键盘底下，
  /// 命中区域整体落在键盘顶边之上。块高再被正常轨道高度封顶，
  /// 免得键盘很矮时项被拉得比平时还大。轨道底色仍铺满整列，下方留白被键盘盖住。
  Widget _compactRail(double available, _RailMetrics m) {
    final band = math.min(math.max(available, 0.0), piNavItems.length * m.itemBlock);
    return Column(children: [
      SizedBox(
        height: band,
        child: Column(children: [
          for (var i = 0; i < piNavItems.length; i++)
            Expanded(
              child: _RailItem(
                item: piNavItems[i],
                selected: i == index,
                iconOnly: iconOnly,
                compact: true,
                onTap: () => onSelect(i),
              ),
            ),
        ]),
      ),
      const Spacer(),
    ]);
  }

  Widget _normalRail(PiTokens t, _RailMetrics m) {
    return Padding(
      padding: EdgeInsets.fromLTRB(0, m.topPad, 0, m.bottomPad),
      child: Column(children: [
        PiLogo(size: m.logo),
        SizedBox(height: m.logoGap),
        for (var i = 0; i < piNavItems.length; i++)
          _RailItem(
            item: piNavItems[i],
            selected: i == index,
            iconOnly: iconOnly,
            onTap: () => onSelect(i),
          ),
        const Spacer(),
        if (m.hasVersion)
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
    this.compact = false,
  });

  final PiNavItem item;
  final bool selected;
  final bool iconOnly;

  /// ISSUE-069 键盘态：项高由外层 `Expanded` 决定，只画图标（文字放不下）。
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final fg = selected ? t.navSelectedFg : t.text2;
    final bg = selected ? t.navSelectedBg : Colors.transparent;
    // 设计稿（`pipoc_tablet_wide_4pane.png` 最左 rail）：图标装在**圆角方块**里
    // （选中 = 主题浅底方块 + 主题色图标与文字），不是裸图标。
    final tile = Container(
      width: iconOnly ? 34 : 30,
      height: iconOnly ? 34 : 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(t.railRadius),
      ),
      child: Icon(selected ? item.selectedIcon : item.icon,
          size: iconOnly ? 21 : 17, color: fg),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: iconOnly ? 5.0 : 7.0, vertical: compact ? 1.0 : 3.0),
      child: Tooltip(
        message: iconOnly ? item.label : '',
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(t.railRadius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(t.railRadius),
            child: SizedBox(
              height: iconOnly ? 46.0 : 54.0,
              child: (iconOnly || compact)
                  ? Center(child: tile)
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        tile,
                        const SizedBox(height: 2),
                        SizedBox(
                          height: 20,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(item.label, maxLines: 1, style: piText(t, size: 10.5, color: fg)),
                          ),
                        ),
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
    return PiPaneSurface(
      color: t.bgSide,
      border: Border(top: BorderSide(color: t.border)),
      padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset : 8),
      child: SizedBox(
        height: 58,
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
                      color: i == index ? t.navSelectedFg : t.text3,
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 25,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          piNavItems[i].label,
                          maxLines: 1,
                          style: piText(
                            t,
                            size: 10,
                            color: i == index ? t.navSelectedFg : t.text3,
                          ),
                        ),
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
      ),
    );
  }
}
