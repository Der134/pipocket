# ISSUE-058 phase-61 装机验收抓出的三个小项：信任弹窗时序 / 运行态资产过期提示 / mindmap 超宽不自适配

> 起因：2026-09-24 深夜 phase-61 两机验收（OPPO PMA110 + 小米平板 25053RP5CC）全 PASS，
> 但记录里留了三条不阻塞的尾巴（`docs/progress.md`「本轮抓出两个待修小项」实为三条）。
> 三条都是纯客户端逻辑，零 token，符合 PRD §0。

## 【做什么】

1. **信任弹窗错过一次（时序）** —— `_ExtCommandsCardState` 在 `initState` 里才把
   `_maybeTrustPrompt` 挂到 `commandsVersion` 上，而本卡在引擎页 `ListView` 折叠线以下时
   根本不 mounted（`main.dart` 用 `pages[_index]`，切页即 dispose）。于是启动时那一次
   `refreshCommands` 的版本变化没人接 → 首次信任弹窗（D15）错过，要等下一次刷新才有。
   修法：`initState` 末尾 `addPostFrameCallback` 按**当前**状态主动补查一次；
   并加 `_trustChecking` 互斥，防"挂载补查 + 版本监听"同帧弹两次。
2. **运行态资产过期无提示** —— `needsUpdate`（ISSUE-032）此前只在停止态露出：
   `notReady = ready == false && !busy`，而 ISSUE-045 又把提示条收进 `notReady` 分支。
   引擎跑着的时候换 APK，`assetVersion` 已经不一致却毫无提示，用户以为升级已生效。
   修法：`needsUpdate && busy` 时同样出提示条，文案讲清"本次跑的是旧资产、
   要停引擎重装、下次启动才生效"。顺手把三段一样的 warn `Container` 收成一个 `_WarnNote`。
3. **mindmap 超视口需手动平移** —— `MindMapView` 的 child 宽 = 视口宽、框高固定 360，
   树一宽就得手动平移，小树下方还留一大片空白。修法：把布局从绘制层拆成
   **纯 Dart 的 `mindmap_layout.dart`**（文本测量走回调注入，可 `dart run` 单测），
   布局输出内容自然尺寸 → 视图按 `fitScale(视口宽)` 用 `canvas.scale` 整体缩到刚好放得下，
   框高也收到贴合内容（上限仍是 `maxHeight`）；`InteractiveViewer` 保留，放大看小字仍可行。

## 【验收标准】

- [x] `flutter analyze` 零告警。
- [x] `tools/run-logic-tests.ps1` 全绿（11 → **12** 套件；新增 `mindmap_layout_test.dart`
      覆盖列宽/行排布/父居中/内容尺寸/fitScale 边界/深度传递/换行上限/节点不越界）。
- [x] 修 3 真机：平板上 3 层 × 5 分支 × 25–35 字符长标签的树**整体缩放到铺满气泡宽**，
      右侧无裁切、无需横向平移；小树框高同时贴合内容。✅
- [x] 修 1 真机（D15 能弹）：`pm clear` 后竖屏、横屏两次干净环境均弹出信任框
      （路径列表 + 警告 + 双按钮），确认后正常。✅ 平板首次。
- [ ] 修 1 的"挂载补查"分支本身：UI 上不可与旧监听分支区分（ListView 会提前 build cacheExtent 内
      离屏子项 → 卡片其实早已 mounted）。phase-61 记的根因假设需修正，见【真机结果】。
- [ ] 修 2 真机：本轮无资产版本差未露出；同一 `_WarnNote` 的"首启未装"分支已在平板真机渲染正确。
- [x] 平板侧 phase-61 欠的那一轮全量回归 —— 已补齐（/vi-check、六连、发现开关、mindmap）。

## 【被什么阻塞】

无硬阻塞。三条都已落代码并通过本地闸门；真机项里：

- 修 1 的弹窗是**一次性**状态（`SharedPreferences.ext_trust_ack` 写 true 后永不再弹）。
  两台在用设备（平板 / OPPO）昨晚的验收都可能已把它 ack 掉，而 release 包不可 debug、
  设备无 root → 读不到也改不了这个键。要真机复验只有两条路，**都动用户数据，需用户拍板**：
  A. `pm clear com.pipocket.pipocket`（丢 3 家 API Key + 引擎资产重装 + 私有目录会话）；
  B. 另打一个 `applicationIdSuffix .debug` 的调试包（不碰现装 App 数据，
     但要在调试包里重装资产、重开信任开关才能加载扩展）。
- 修 2 的提示只在"APK 内嵌资产比已装的新"时出现；本轮没有资产变更，
  要么下次升级顺带验，要么临时把 `engine_manifest.json` 的 `assetVersion` 抬一位打探针包。

## 影响面

- `app/lib/pages.dart`：`_ExtCommandsCardState`（挂载补查 + 互斥）、`ConnectPage` 提示条分支、
  新增 `_WarnNote`。
- `app/lib/mindmap_layout.dart`（新，纯 Dart）、`app/lib/mindmap_view.dart`（改为消费布局 + 缩放）。
- `app/test/logic/mindmap_layout_test.dart`（新）。
- 不动引擎资产、不动 RPC 面、不引入新依赖 → 无需 bump `assetVersion`。

## 进度（2026-09-25 凌晨，phase-62）

- 代码 + 闸门：三项全落，analyze 零告警、逻辑测试 12/12。
- APK：`releases/pipocket-v1.0.2-arm64-release.apk`（58,585,030 B，versionName 1.0.2 / code 102）。
  ⚠️ 本机 `java` 现指向 **JDK 27**（`D:\Program Files\Java\jdk-27`，经 Oracle `javapath` 抢占 PATH），
  AGP 的 `JdkImageTransform`（jlink）在它下面必挂 → 构建须显式
  `JAVA_HOME="C:/Program Files/Java/jdk-22"`（phase-61 之前没踩到，是这周装的 JDK 27）。
- 真机（小米平板 25053RP5CC）：v1.0.2 覆盖安装成功、**数据与三家 Key 保留**、引擎自动恢复运行中、
  扩展卡"扩展 2 个 · 命令 4 条"（/uidemo 全路径 + /llama）正常上屏 ✅。
  值导入夹具 `valueimport.ts` 已推进工作区，等重启引擎后验 /vi-check。
- **未完成**：`/uidemo` 六连、mindmap 自适应视觉、发现开关回归 —— 平板被用户本机使用中，
  自动化操作已停，避免与真人抢设备。

## 用户拍板（2026-09-25 00:4x）

- 真机回归：**等平板空出来**再继续（不改用 OPPO、不抢设备）；用户会给一句「可以了」。
- 修 1 复验路线：授权 **`pm clear com.pipocket.pipocket`**，接受代价 =
  三家 Key（deepseek / moonshotai-cn / opencode-go）重录 + 引擎资产重装（约 60MB 本地解压，不联网）
  + 私有目录本地会话丢失。平板空闲后的执行顺序：
  ① 先跑不依赖清数据的四项：`/uidemo` 六连、mindmap fit-content 视觉、自动发现开关、重启引擎后的 `/vi-check`；
  ② 再 `pm clear` → 首启装资产 → 启动引擎 → **停在引擎页顶部不动**（扩展卡留在折叠线以下），
     等 `refreshCommands` 完成后才下滑到扩展卡 —— 修 1 生效时此刻应弹信任框；
     不弹即说明"弹窗时机已过"的原始症状仍在，判据就是这一步本身。
- 修 2 复验：本轮无资产变更，挂到下次 `assetVersion` 升级顺带验（或临时抬 `assetVersion` 打探针包，另拍）。

## 真机结果（2026-09-25 00:57–01:3x，小米平板 25053RP5CC / v1.0.2）

- ①②全部执行，细节见 `docs/progress.md` phase-62「平板真机」段。结论：
  `/vi-check`、六连 + notify、自动发现开关、mindmap fit-content、D15 干净环境弹窗 —— 平板全 PASS；
  phase-61 欠的那一轮回归补齐。
- **②的判据设计有缺陷，已修正认知**：ListView 会提前 build cacheExtent 内的离屏子项，
  所以"停在顶部 → 卡片未 mounted → bump 错过"这一前提在竖屏和横屏下都不成立
  （两次都是卡片早已 mounted，走监听分支就能看到弹窗，无法归因给补查）。
  **phase-61 记的根因假设不成立**；真正会让卡片 dispose 的是切走标签页
  （`main.dart` 用 `pages[_index]`，无 IndexedStack）—— 补查覆盖的正是这条，
  但它没有可观测差异，只能靠代码路径 + 逻辑测试保证。
- **设备侧代价（用户已授权，需用户手工恢复）**：三家 API Key 需重录；
  工作区回到默认 `/storage/emulated/0/Android/data/com.pipocket.pipocket/files`
  （原 `/storage/emulated/0/AndroidDev` 需重选，`/sdcard/AndroidDev/.pi/extensions/` 里的夹具仍在）；
  本地会话丢失；主题回到默认亮色。收尾已做：测试夹具从新工作区删除、引擎停止、
  屏幕旋转设置还原（`accelerometer_rotation=1` / `user_rotation=0`）。
- 新尾巴四条（mindmap 纵向截断、适配后仍可拖出边界、引擎卡模型文案漂移、
  扩展卡状态回显跨重启残留）→ 记入 phase-63，见 progress 同段。
