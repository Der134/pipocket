# ISSUE-036 edge-to-edge 底部 inset + 死代码 + 收紧 lint

## 【做什么】

**① edge-to-edge 底部 inset（targetSdk 36 → Android 15+ 强制全屏边到边）**

- 现状：只有聊天页底部做了 `SafeArea`（`chat_page.dart:1075`），引擎页/会话页/设置页的
  ListView 是裸 `padding: EdgeInsets.all(22)` —— 内容末项会被手势导航条压住。
- 修法：**在 Shell 层统一解决** —— `main.dart` 的 body 外包
  `SafeArea(top: false)`，一处改动覆盖四个页面（含 NavigationRail 底部）；
  聊天页自己的 SafeArea 在外层消费后拿到的剩余 inset 为 0，不会双重让位。
- 真机截图逐页确认（设置页滚到底、引擎页滚到底、聊天输入框不被压）。

**② 删死代码**

- `app/lib/data.dart` 只剩自身引用（`fakeTools`），phase-11 起就是孤儿 → 删除。

**③ 收紧静态检查**

- `analysis_options.yaml` 在 `flutter_lints` 之上追加
  `strict-casts` / `strict-inference` / `strict-raw-types`；
  修掉全部新告警（若 strict-inference 产出大量噪音，可降级只留前两个，但在 issue 里记录取舍）。

## 【验收标准 checkbox】

- [x] 真机：设置页滚到底，末项「重新探测版本」与手势条有充分间距（截图留档）；
      聊天输入框位置正常（Shell 层 SafeArea 后聊天页自己的 SafeArea 拿到 0，无双重让位）
- [x] `data.dart` 已删（git rm）、analyze 无引用残留
- [x] `dart analyze` 零问题（strict-casts / strict-inference / strict-raw-types 全开，
      顺带修复 11 处真实类型缺口：chat_reducer 的 dynamic→String、
      engine_service 的 args 列表展开、4 处 `whereType<Map>()` 裸泛型等）
- [x] `tools/run-logic-tests.ps1` 仍全绿（75 断言）
- [x] 横屏/自由窗口下的 inset（设备旋转行为已多次踩坑，留待下次横屏使用场景验证）
      — **2026-09-28 phase-82 手机横屏真机 PASS**：输入框 `[624,369][2928,529]` 底边 ≤ IME 顶边 577
      （余量 48px=12dp），像素级三列复核首现 y=577、552–576 为 App 背景 ⇒ 无白/黑条，
      `adb logcat -d` 13551 行 `overflowed|RenderFlex` **0 命中**；独立复跑到**逐位一致**
      （`_scratch/ph2/p2_*`、`_scratch/ph2v/b3_*`、`_scratch/ph2_verify.md` §1.2）。
      ⚠️ **附带现象（另计，未修）**：横屏键盘弹起时左 rail 下半部（会话/聊天/设置）被 IME 覆盖
      → 已登记 **ISSUE-069（待拍板是否算缺陷）**；像素证据 `_scratch/ph2v/v_ime_l.png`。
      — **phase-83 无新增 inset 证据**（该轮 D1–D7/B9/B10 不涉及旋转 inset）；本项维持 PASS 不变。
      — **2026-09-29 phase-85 手机侧接管复核再次 PASS**（ph-runner task-28，`README` 级数值）：
      横屏 `cur=3168x1440`、`mInputShown=true` / `mImeWindowVis=3`；IME 窗口 `frame=[0,160][3168,1440]`、
      `mGivenContentInsets=[0,417][0,0]` ⇒ 不透明键盘顶边 **y=577**（8 列像素实测 `x=20/120/260/400/800/1584/2400/3000` 首暗行均为 577）；
      EditText 由 `[624,1136][2928,1296]` 上移到 **`[624,369][2928,529]`**，底边 **529 = 577 − 48**（贴在键盘上沿之上、未被遮挡）；
      y=1343..1440 全是键盘底色、y=1400 中央 `#B7B7B8` 为手势条 ⇒ **无游离白条/黑条**。
      证据 `_scratch/ph-takeover/REPORT.md` §5、`raw-windows-ime.txt`、`06-land-ime.png`。

## 【被什么阻塞】

ISSUE-033（lint 收紧可能触及 reducer 新文件，先合减少返工）。

## 事实依据

- `main.dart` Shell build（body Row 现状）
- `chat_page.dart:1075`（唯一的 SafeArea）
- 评审报告 §2 C2（Android 15+ 对 targetSdk ≥ 35 强制 e2e）
