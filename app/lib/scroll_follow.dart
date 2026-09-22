/// 聊天消息列表「自动跟随到底部」的决策逻辑（从 chat_page._onScrollNotification 抽出）。
///
/// 无 flutter 依赖，可被纯 dart 测试覆盖 —— 背景：OPPO 手机实测"聊天输出拖不动"，
/// 根因就是这段决策写错（用"离底部 80dp 内"判定，拖动期间仍开着跟随，
/// [_followScroll] 每帧把用户拖出的距离按 28% 拽回底部），而真机触屏拖拽
/// 无法在 flutter 层做自动化，所以把规则抽出来用测试锁住。
///
/// 只管"这条滚动通知之后跟随该开还是该关"；滚动/Ticker 留在 chat_page。
library;

/// 滚动通知归一化后的种类（纯逻辑文件不依赖 ScrollNotification 类型）。
enum ScrollKind {
  /// 与判定无关的通知（程序 jumpTo、横向列表等）。
  other,

  /// 用户手指按下开始拖动（ScrollStartNotification，dragDetails != null）。
  dragStart,

  /// 拖动过程中的位置更新（ScrollUpdateNotification，dragDetails != null）。
  dragUpdate,

  /// 滚动活动结束（ScrollEndNotification）。
  end,
}

class ScrollFollow {
  ScrollFollow._();

  /// 贴底判定阈值（像素）：`maxScrollExtent - pixels` 小于它才算"在底部"。
  ///
  /// 旧实现是 80dp 的 slack，太大：用户向上拖 20dp 时仍被判成"在底部"，
  /// 跟随保持打开，于是每帧被拽回 —— 慢速拖动永远逃不出底部附近。
  static const bottomEpsilon = 2.0;

  /// 收到一条滚动通知后，自动跟随应该是什么状态；null = 保持原状。
  ///
  /// - [kind]：通知种类；
  /// - [hasDragDetails]：是否由用户手指拖动产生（惯性滑动/程序滚动为 false）；
  /// - [scrollDelta]：本次像素偏移变化（正 = 往底部方向移动）；
  /// - [remaining]：`maxScrollExtent - pixels`，离底部还有多远；
  /// - [selfInitiated]：是否由本页 [_followScroll] 的 jumpTo 引发。**必须传 true 时
  ///   直接保持原状**：`jumpTo` 也会同步派发 Start/Update/End 三种通知，
  ///   不加此判断的话，跟随自己的滚动会把自己判成"用户停止滚动"而关掉跟随
  ///   （实测：发出消息后列表停在半空不再跟随）。
  ///
  /// 关键规则：**拖动期间只有"向下 + 已贴底"才允许打开跟随**，其余一律关闭。
  /// 手指一按下（dragStart）就先关跟随，绝不在拖动过程中和用户抢滚动。
  static bool? nextFollow({
    required ScrollKind kind,
    required bool hasDragDetails,
    required double scrollDelta,
    required double remaining,
    bool selfInitiated = false,
  }) {
    if (selfInitiated) return null;
    final atBottom = remaining < bottomEpsilon;
    switch (kind) {
      case ScrollKind.dragStart:
        return false;
      case ScrollKind.dragUpdate:
        if (!hasDragDetails) return null;
        return scrollDelta > 0 && atBottom;
      case ScrollKind.end:
        // 手指抬起那一次 End 的 dragDetails 非空：不恢复跟随，否则用户的
        // 惯性上滑会被立刻拽回底部。恢复判定留给弹道结束那一次 End。
        if (hasDragDetails) return null;
        return atBottom;
      case ScrollKind.other:
        return null;
    }
  }
}
