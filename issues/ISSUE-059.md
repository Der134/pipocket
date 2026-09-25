# ISSUE-059 phase-63 渲染层尾巴：mindmap 纵向裁切与拖出边界 + 两处文案/状态残留（全部已修，平板真机 PASS）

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
3. **引擎卡模型文案硬编码**（本 issue 已修）—— `pages.dart` 写死"默认模型 deepseek-v4-flash · 思考档位 off"，
   实际会话是 kimi-k2.6 / off（上一轮是 v4.1-flash / low）。应读 settings 的真实默认值。
   修法：`_ConnectPageState.initState` 里 `_loadDefaults()` 读 `settings.json` 的
   `defaultProvider`/`defaultModel`/`defaultThinkingLevel`（off 存 null → 回退 off），
   卡片文案动态拼接；未配置显示「未配置」。切页返回会重建页面 state，自动重读。
4. **扩展卡状态回显跨重启残留**（本 issue 已修）—— 引擎重启后卡片仍显示上一轮的
   "状态 uidemo：select=cancelled …"，会让人以为新引擎里又跑了一次。
   修法：`ExtensionUiBridge.cancelAll()` 同时清 `statusText`/`widgets`/`lastTitle`/`editorText`
   （它只有两个调用点：用户停止、崩溃自愈，语义都是"引擎没了"）；
   `_ExtCommandsCardState` 补 `_svc.status` 监听触发重绘（清空本身不发流事件，
   且它是 const 子树，父页 rebuild 不会重建它）。

## 【验收标准】

- [x] `flutter analyze` 零告警。
- [x] `tools/run-logic-tests.ps1` 全绿（12 套件；`mindmap_layout_test.dart` 的 fitScale 段扩到
      两轴：仅超宽 / 仅超高 / 两轴都超取更小者 / 某轴不设限 / 缩放后两轴都在框内 ×4 组）。
- [x] 真机（小米平板 v1.0.4，kimi-k2.6）：6 分支 × 3 叶、标签 25–35 字符的 25 节点树
      **整棵落在框内**，最后一行 `Digital Age Internet Transformed Communication Worldwide` 完整可见，
      框高贴合内容；`_scratch/v63-1-tall.png`。
- [x] 真机拖拽边界：对该树做左右两次横向拖动后截图，画面与拖拽前逐像素一致（根节点左缘完整、
      无位移）→ 适配态不可拖出；`_scratch/v63-2-afterdrag.png`。
- [x] 第 3、4 条：真机 PASS（2026-09-25 v1.0.5，小米平板 25053RP5CC）——
      引擎卡实测 `默认模型 opencode-go/deepseek-v4.1-flash · 思考档位 off`，与设置页
      「默认供应商 / 模型」逐字一致（设置前截图显示「未配置」）；
      `/uidemo` 跑完 setStatus/setWidget 后点「停止」→ 卡片状态/告警行**立即清空**，
      再启动引擎仍干净（修复前会跨重启残留）。
- [x] 单测：`extension_ui_test.dart` 新增「cancelAll 同时清落点状态」断言，13/13 套件全绿。

## 影响面

`app/lib/mindmap_layout.dart`（`fitScale` 签名加第二轴）、`app/lib/mindmap_view.dart`
（框高取内容高、`boundaryMargin` 归零）、`app/test/logic/mindmap_layout_test.dart`；
第 3、4 条落在 `app/lib/pages.dart`（`_loadDefaults` + 卡片 status 监听）、
`app/lib/extension_ui.dart`（`cancelAll` 清落点状态）、`app/test/logic/extension_ui_test.dart`。

## ⚠️ 打包备注

`releases/pipocket-v1.0.4-arm64-release.apk`（58,585,634 B，1.0.4/104）是从**共享工作区**打的，
除本 issue 的 mindmap 改动外，还含并发会话当时未提交的 Termux 桥改动
（`AndroidManifest.xml` / `TermuxBridgeReceiver.kt` / `BridgePermissionActivity.kt` / android-dev SKILL）。
并发会话另装了 v1.0.3（01:22）到 OPPO PMA110，本包只装到小米平板，未动 OPPO。
