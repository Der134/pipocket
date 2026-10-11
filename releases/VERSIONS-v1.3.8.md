# PiPocket 交付版本清单 — v1.3.8 (248)

> 生成：2026-10-12。本批 = **用户新需求：除 21/22 外，每套主题都有「与主题对应的装饰图案」背景，且图案不压住交互按钮区**。
> 前置 v1.3.7 / 247（修手机键盘空隙）；引擎资产未动（assetVersion 10 / pi 1.1.0）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.3.8 / 248** |
| 产物 | `pipocket-v1.3.8-arm64-release.apk` · **75,224,930 B** |
| sha256 | `B7294F7E745A82F133489A7F727252CDE5C7EA7E3635CF9AEEA40BA504CB5FD1` —— **三处同哈希**（2026-10-12 收尾复核）：`releases/` 产物、构建镜像产物、手机 `pm path` 回拉的 `base.apk`；`zipfile.testzip()` = None |
| 装机 | 手机 `3B1647011PA00000` ✅ `1.3.8/248`；平板 `02888C1205441540` ⏸ **未装**（> 已更正：原「设备未连接」→ 现「设备在线，但前台为 `com.android.systemui`，前台安全门拒绝，零操作」；平板仍 `1.3.6/246`） |
| 闸门 | `dart analyze` **0**；逻辑测试 **53/53**（新增 `theme_motif_test`，75 断言） |

## 2. 需求与实现

**用户原话（2026-10-12）**：「所有主题除了 21 和 22，背景加上与主题对应的装饰图片，图案不要挡住界面大部分有交互按钮的地方」。

**现状（FACT）**：改前 22 套里只有 8 套带图案（02 hairlineGrid / 09 scanlines / 14 grid / 16 confetti+stripes / 17 perspectiveGrid+scanlines / 18 aurora / 19 hazard / 20 leather+gauge），
**01、03–08、10–13、15 共 12 套是纯色背景**。

**实现（沿用既有 `PiThemeBackground` + `_PiMotifPainter` 架构）**：
1. `PiMotif` 新增 9 种图案（`ui/theme_specs.dart`）：`bentoGrid / softBlobs / hardDiag / flatShapes / layeredBands / softWaves / heroRays / storyArcs / leaves`；
2. `ui/theme_effects.dart` 补 9 段画法（纯 `Canvas` 绘制，本轮新增的 9 段 alpha 全部 ≤ .12）；
3. **12 套主题接上对应图案**（映射见 §3），**21/22 保持无图案**（用户明确排除）；
4. **交互区安全遮罩（新增，回答「不要挡住按钮」）**：图案先画进独立图层，再用 `BlendMode.dstIn` 做两向渐隐 ——
   **垂直**：顶部 10%（顶栏/工具栏）与底部 26%（输入区 + 统计条 + 底部导航）渐隐为透明；
   **水平**：左侧 6%（平板轨道按钮）渐隐 ⇒ 交互区基本为纯底色，按钮可读性不受影响。

**ASSUMPTION（需用户确认）**：把「装饰图片」理解为**程序化矢量图案**（与既有 8 套同一做法，零位图资产）。若需要插画级位图，属于另一份需求，需要美术资产。

## 3. 图案映射（22 套全表；★ = 本轮新增）

> 已更正（2026-10-12 收尾）：改前本表的 14/15/16/17/19/20 名称是凭记忆誊写的，已按 `ui/theme_specs.dart` 的 `nameZh` 逐条回源替换（17 为「蒸汽波」，不是「赛博朋克」）；**图案列未变**（依据 2026-10-12 实跑的 `theme_table` 输出）。

| # | 主题 | 图案 | | # | 主题 | 图案 |
|---|---|---|---|---|---|---|
| 01 | 便当盒网格 | ★ bentoGrid | | 12 | 叙事驱动 | ★ storyArcs |
| 02 | 瑞士极简 | hairlineGrid | | 13 | 高管驾驶舱 | grid |
| 03 | 毛玻璃拟态 | ★ softBlobs | | 14 | 数据高密 | grid |
| 04 | 新野兽派 | ★ hardDiag | | 15 | 有机亲自然 | ★ leaves |
| 05 | 夸张极简 | dots | | 16 | 孟菲斯波普 | confetti + stripes |
| 06 | 现代纯平 | ★ flatShapes | | 17 | 蒸汽波 | perspectiveGrid + scanlines |
| 07 | 多维分层 | ★ layeredBands | | 18 | 极光弥散 | aurora |
| 08 | 新拟态进化 | ★ softWaves | | 19 | 粗野主义 | hazard |
| 09 | 纯黑 OLED | scanlines | | 20 | 拟物硬件 | leather + gauge |
| 10 | 主角中心 | ★ heroRays | | 21 | PiPoC 暖白典雅（官方） | —（按要求不加） |
| 11 | 功能矩阵 | hairlineGrid | | 22 | PiPoG 深灰极简（官方） | —（按要求不加） |

## 4. 验证

**逻辑测试（纯 Dart，`app/test/logic/theme_motif_test.dart`，75 断言）**：
① 1..20 每套都有 `motif != none`；② 21/22 保持 `none`；③ 9 种新图案都被使用（无死枚举）；④ 主/副图案不重复；⑤ 22 套 num 唯一。

**真机（手机 v1.3.8/248，`_scratch/v138-2026-10-12/`）**：

| 判据 | 结果 | 证据 |
|---|---|---|
| 图案出现在背景（中部） | ✅ | 01 便当盒：分块网格 + 两块淡蓝填色；04 新野兽派：淡黄硬斜纹（`shots_phone/motif2_t01.png` / `motif2_t04.png`，均目视复核） |
| **交互区不被压住** | ✅ | 两张图里**顶部工具栏**（新会话/团队/菜单）与**底部输入区 + 统计条 + 底部导航**均为纯底色、无图案 |
| 主题可还原 | ✅ | 验证后切回 **02 瑞士极简**，设置页复读「App 主题（当前：瑞士极简）」（`shots_phone/now_state.png`），同屏自证 `PiPocket v1.3.8 (248)` |

## 5. 残余与未知

- **平板未装 v1.3.8**（> 已更正：原「设备未连接」→ 现「设备在线，但前台为 `com.android.systemui`，安全门拒绝，零操作」）。平板走宽屏布局 + `PiRail`，图案与遮罩按同一代码生效，待平板回到桌面或 PiPocket 空闲后补装复核。
- **真机只目视抽样 3 套**（01/02/04）；其余 17 套未逐套截图。映射完整性已由逻辑测试覆盖，画法与遮罩对所有主题共用同一代码路径。
- **UNKNOWN：性能影响未测**。遮罩用了一层全屏 `saveLayer`，对帧率/CPU 的影响未测量；判据 = Flutter 性能叠加层或 `dumpsys gfxinfo` 对比切换前后的帧耗时。
- 图案浓淡（alpha）如需调整属**视觉偏好**，等用户看过真机再定。
