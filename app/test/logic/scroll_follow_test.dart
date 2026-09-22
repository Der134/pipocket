// ISSUE-043 正式逻辑测试：聊天列表自动跟随的决策规则（ScrollFollow 真实现）。
//
// 背景：OPPO 手机实测"聊天输出拖不动"——旧规则用"离底部 80dp 内"判定在底部，
// 用户向上拖不到 80dp 时跟随仍开着，_followScroll 每帧把拖出的距离按 28% 拽回，
// 慢速拖动永远逃不出底部。真机触屏拖拽无法自动化，这里把规则锁死。
//
// 运行：dart run app/test/logic/scroll_follow_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/scroll_follow.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 快捷构造：一次拖动更新。
bool? update({required double delta, required double remaining}) =>
    ScrollFollow.nextFollow(
      kind: ScrollKind.dragUpdate,
      hasDragDetails: true,
      scrollDelta: delta,
      remaining: remaining,
    );

void main() {
  // —— 复现 bug 的核心用例：拖动中只要不是"向下 + 贴底"，必须关跟随 ——
  check(update(delta: -1, remaining: 200) == false, '向上拖 1px（远离底部）→ 关跟随');
  check(update(delta: -1, remaining: 79) == false, '向上拖且仍在旧 slack(80dp) 内 → 必须关跟随（旧实现会保持开）');
  check(update(delta: -1, remaining: 0) == false, '贴底但向上拖 → 关跟随（方向优先）');
  check(update(delta: -1, remaining: 1) == false, '距离底部 1px 向上拖 → 关跟随');

  // 手指按下（dragStart）先关跟随，绝不在拖动期间抢滚动
  check(
      ScrollFollow.nextFollow(
          kind: ScrollKind.dragStart, hasDragDetails: true, scrollDelta: 0, remaining: 0) ==
          false,
      '手指按下 → 立即关跟随');

  // —— 向下 + 贴底才恢复 ——
  check(update(delta: 5, remaining: 0) == true, '手指向下且贴底 → 开跟随');
  check(update(delta: 5, remaining: 1) == true, '向下且距底 1px（< epsilon）→ 开跟随');
  check(update(delta: 5, remaining: 50) == false, '向下但没贴底 → 不开跟随');
  check(update(delta: 0, remaining: 0) == false, '贴底但本次无位移 → 不开跟随');

  // —— End：手指抬起那次不恢复（dragDetails 非空），弹道结束才判 ——
  check(
      ScrollFollow.nextFollow(
          kind: ScrollKind.end, hasDragDetails: true, scrollDelta: 0, remaining: 0) == null,
      '手指抬起（dragDetails 非空）→ 不改状态（避免把惯性上滑拽回）');
  check(
      ScrollFollow.nextFollow(
          kind: ScrollKind.end, hasDragDetails: false, scrollDelta: 0, remaining: 0) == true,
      '弹道结束且贴底 → 恢复跟随');
  check(
      ScrollFollow.nextFollow(
          kind: ScrollKind.end, hasDragDetails: false, scrollDelta: 0, remaining: 120) == false,
      '弹道结束但远离底部 → 保持关闭');

  // —— 无关通知保持原状 ——
  check(
      ScrollFollow.nextFollow(
          kind: ScrollKind.other, hasDragDetails: false, scrollDelta: 0, remaining: 0) == null,
      '无关通知 → 不改状态');
  check(
      ScrollFollow.nextFollow(
          kind: ScrollKind.dragUpdate, hasDragDetails: false, scrollDelta: -50, remaining: 0) ==
          null,
      '非手指拖动（程序 jumpTo/弹道）→ 不改状态');

  // —— 边界：阈值本身 ——
  check(ScrollFollow.bottomEpsilon < 10, 'bottomEpsilon 是"贴底"而非旧 80dp 的 slack');

  // —— 自发滚动（本页 jumpTo）派发的通知必须一律忽略 ——
  // jumpTo 会同步派发 Start/Update/End，不看这个标记的话会把跟随自己判成
  // "用户停止滚动"，跟随会自己把自己关掉（实测：发消息后列表停在半空）。
  for (final kind in ScrollKind.values) {
    check(
        ScrollFollow.nextFollow(
              kind: kind,
              hasDragDetails: false,
              scrollDelta: 0,
              remaining: 1000,
              selfInitiated: true,
            ) ==
            null,
        '自发 jumpTo 通知（$kind）→ 保持原状');
  }
  check(
      ScrollFollow.nextFollow(
            kind: ScrollKind.end,
            hasDragDetails: false,
            scrollDelta: 0,
            remaining: 1000,
            selfInitiated: true,
          ) ==
          null,
      '自发 jumpTo 的 End 即使不在底部也不许关跟随（关键回归）');

  if (failures > 0) {
    print('\nscroll_follow_test: $failures 项失败');
    exit(1);
  }
  print('\nscroll_follow_test: 全部通过');
}
