# ISSUE-059 phase-63 渲染层尾巴：mindmap 纵向裁切与拖出边界（已修）+ 两处文案/状态残留（待修）

> 起因：2026-09-25 phase-62 平板真机回归抓出的四条尾巴（`docs/progress.md` phase-62「本轮抓出的四个新尾巴」）。
> 本 issue 一次收两条、留两条，全在渲染层与引擎页文案，零 token、不动 RPC 面。

## 【做什么】

1. **mindmap 底部被裁**（本 issue 已修）—— phase-62 的 fit-content 只算了宽：
   `fitScale(vpW)` 后 `shownH = min(maxHeight, H*fit)`，树高超过 360dp 时底部节点被切一半
   （真机实测：6 分支 × 3 叶的树，最后一行只露出上半截），只能靠纵向平移看全。
   修法：`fitScale` 收两个轴（`min(vpW/W, maxH/H)`，某轴传 0/负 = 该轴不设限），
   框高直接等于缩放后的内容高 → 整棵树一次看全，不需要平移。
2. **适配后仍能把树拖出画框**（本 issue 已修）—— `InteractiveViewer.boundaryMargin: 80`
   在缩放态是好事，但 1:1 适配态下手指轻微横移就把根节点推出左边界约 30px 且不会弹回
   （phase-62 真机截图可见 "istributed Systems Overview"）。
   修法：`boundaryMargin` 归零 —— 适配态不可平移，放大到 >1 后照常拖动查看。
3. **引擎卡模型文案硬编码**（待修）—— `pages.dart` 写死"默认模型 deepseek-v4-flash · 思考档位 off"，
   实际会话是 kimi-k2.6 / off（上一轮是 v4.1-flash / low）。应读 settings 的真实默认值。
4. **扩展卡状态回显跨重启残留**（待修）—— 引擎重启后卡片仍显示上一轮的
   "状态 uidemo：select=cancelled …"，会让人以为新引擎里又跑了一次。`_svc.extUi` 应在
   引擎 stop/start 时清一次。

## 【验收标准】

- [x] `flutter analyze` 零告警。
- [x] `tools/run-logic-tests.ps1` 全绿（12 套件；`mindmap_layout_test.dart` 的 fitScale 段扩到
      两轴：仅超宽 / 仅超高 / 两轴都超取更小者 / 某轴不设限 / 缩放后两轴都在框内 ×4 组）。
- [x] 真机（小米平板 v1.0.4，kimi-k2.6）：6 分支 × 3 叶、标签 25–35 字符的 25 节点树
      **整棵落在框内**，最后一行 `Digital Age Internet Transformed Communication Worldwide` 完整可见，
      框高贴合内容；`_scratch/v63-1-tall.png`。
- [x] 真机拖拽边界：对该树做左右两次横向拖动后截图，画面与拖拽前逐像素一致（根节点左缘完整、
      无位移）→ 适配态不可拖出；`_scratch/v63-2-afterdrag.png`。
- [ ] 第 3、4 条：未开工。

## 影响面

`app/lib/mindmap_layout.dart`（`fitScale` 签名加第二轴）、`app/lib/mindmap_view.dart`
（框高取内容高、`boundaryMargin` 归零）、`app/test/logic/mindmap_layout_test.dart`。
第 3、4 条届时落在 `pages.dart` / `engine_service.dart`，本 issue 未动。

## ⚠️ 打包备注

`releases/pipocket-v1.0.4-arm64-release.apk`（58,585,634 B，1.0.4/104）是从**共享工作区**打的，
除本 issue 的 mindmap 改动外，还含并发会话当时未提交的 Termux 桥改动
（`AndroidManifest.xml` / `TermuxBridgeReceiver.kt` / `BridgePermissionActivity.kt` / android-dev SKILL）。
并发会话另装了 v1.0.3（01:22）到 OPPO PMA110，本包只装到小米平板，未动 OPPO。
