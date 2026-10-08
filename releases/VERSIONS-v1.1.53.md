# PiPocket 交付版本清单 — v1.1.53 (165)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 21:0x。本批 = **用户要求「第 05 套设计方案起逐套像素级实现 + 每套至少比对五遍」**（平板）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.53 / 165** |
| pipoc | 72,212,386 B · sha256 `BEE6C206DD563A6B891BEA11A436ED4C957192AF10BDD1D272A0388172182E3E` |
| pipog | 72,200,518 B · sha256 `E25BBECAB1A542E589E44C942D88505F9EC76A44A2453EF3B34F3944841D7699` |
| 被取代（产物与台账均已删） | **v1.1.52 / 164**（签名已按稿、窄槽未自适应）→ **v1.1.51 / 163**（字号未校准） |
| 装机 | 平板 `02888C1205441540`：pipoc + pipog 覆盖安装，`dumpsys` 复核 `versionName=1.1.53` |

## 2. 用户要求 → 实现（逐条）

| 要求（用户原话） | 实现 | 验证 |
|---|---|---|
| 「从第五套设计方案开始到最后一套」 | 05–22 共 **18 套**（exaggerated → pipog） | 逐套三视口截图（改前 / 改后各一轮） |
| 「逐个功能按钮，逐个设计元素，逐个文字，逐页面」 | 五轮扫描 R1 结构 / R2 按钮 / R3 文字 / R4 令牌 / R5 回归，逐条登记 | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` |
| 「截图检查比对设备和 UI-Design-Gemini 里的设计方案」 | `tools/` 全链路：切主题（dump 定位 + **语义反查**）→ 三视口截图 → 对齐比对 → 复核单 | `shots/`、`<NN>-<id>/`、`SHEET.png` |
| 「要求像素级实现每个设计方案」 | ① 签名组件按稿重写 ② 字号按稿量测校准 ③ 窄槽自适应 ④ 逐套 chrome 修正（极光压暗 / VU 改横向刻度条） | `BANDS-post-*.png`、`PANEBANDS-*.png`、`tools/textprobe.py` |
| 「每个方案至少比对五遍」 | 每套 R1–R5 五轮（改前 4 轮 + 改后回归 1 轮） | `DIFF-DIGEST-{pre,post}.md` |
| 「检查 TODO」 | TODO A19 更新（已完成 + 残余 6 项）；A13 第三期范围收敛到「平板 18 套 × 3 视口」 | `TODO.md` A19 |

## 3. 代码改动（`pipocket/app/lib/**`）

| 文件 | 改动 |
|---|---|
| `ui/theme_signature.dart` | ① **`PiFps` 语义修复**：`FrameTiming.totalSpan` 取倒数 → **相邻帧 `vsyncStart` 间隔**（真机曾显示 `1299.4 帧/秒`，修复后 `90.1 帧/s`）；② **05–22 签名组件按稿重写**：`_TelSkin` 参数化皮肤 + `_renderSkin` 渲染器（13 套皮肤）+ 5 个专用 builder（`_telExaggerated` 巨型排印 / `_telStory` 章节式 / `_telDense` 终端矩阵 / `_telVaporwave` Win95 / `_telSkeuo` 黄铜 VU）；③ `piSignatureByTheme` 05–20 全部改走 `telemetry`；④ 字号按稿校准（标签 9 / 值 13 / 副行 8.5 / 05 巨型 26）；⑤ **窄槽（<420dp）自适应**：去表情 + 字号降一档 + 内边距收紧 + 短标题；⑥ 18 极光容器改「深空底 + 微光」（首版铺 alt 原色整块过曝）；⑦ 20 VU 由圆弧指针改**横向刻度条**（按稿） |
| `chat_page.dart` | 平板模型键限宽 **150 → 200dp**（稿为完整 `● deepseek · deepseek-v4-pro ▾`；手机仍 128） |
| `pubspec.yaml` / `app_version.dart` | 版本三处同步 `1.1.53 / 165` |

**数据纪律（D20 不变）**：稿中的 `0.18ms` / `68MB` / `28 次` / `14.2 帧/s` / `120 FPS` / `100% OK` / `+1.7dB`
**一律不落实现**，界面显示实测值（用户 2026-10-08 拍板）。

## 4. 闸门（构建三校验）

```
dart analyze            → "No issues found!"                                     ✅
逻辑测试                → 逻辑测试：27/27 全部通过                                 ✅
构建输出                → "√ Built build\app\outputs\flutter-apk\app-{pipoc,pipog}-release.apk (68.9MB)" ✅
复制前哈希比对          → v1.1.53 BEE6C206… ≠ v1.1.52 D29B1953…（且 ≠ v1.1.51 D9BE5D8E…） ✅
装机复核                → versionName=1.1.53                                     ✅
```

## 5. 逐套比对结论（平板，18 套 × 5 轮）

> 完整台账（每条含「稿出处 → 实现位置 → 真机截图」三件套）：`_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md`

- **结构（R1/R2）**：18 套的 rail / 会话栏 / 聊天两行页头 / 引擎栏四段 / 四按钮组与稿**一一对应**；
  `*_tablet_wide_4pane.png` 与真机同为含 rail 的四栏 ⇒ **可 1:1 比对**，栏位边界 Δ≤2dp。
- **签名组件（R3/R4）**：05–22 逐套按稿还原容器 / 表头 / 徽章 / 三格 / 字色 / 字号；
  宽屏（引擎页顶）与窄槽（四栏引擎栏）两处都已复核（`BANDS-post-*.png` + `PANEBANDS-*.png`）。
- **修复的真实缺陷 8 项**：签名内容不符（05–20）｜签名结构不符（21/22）｜帧率语义错误｜字号偏大 36%｜
  模型键截断｜窄槽真实值被省略（06/07/08/13/16/19）｜18 极光容器过曝｜20 VU 形状不符。
- **不可比因素（如实）**：`*_tablet_wide_engine.png` 与 `*_tablet_portrait.png` 两类稿**不含 rail、按满屏宽度排版**
  （真机页面在 rail 右侧内容列：横屏 1156dp / 竖屏 730dp）⇒ 这两类按**归一化元素比对**，不做逐像素恒等断言。
- **残余（登记 TODO A19）**：手机侧未做（用户拍板「只做平板先」）；15/18 的 canvas 稿为插图渐变（spec 单色近似 Δ≈5）；
  `TOKEN-AUDIT.txt` 51 项「未命中」待逐条定性；引擎页「保活与自愈」多出的 `httpIdleTimeoutMs` 行属有意增补。

## 6. 证据索引

| 内容 | 路径 |
|---|---|
| 台账（5 轮 × 18 套） | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` |
| 逐套改前 / 改后截图 | `_scratch/scheme-sweep-2026-10-08/<NN>-<id>/{,post/}`（另有中间版 `post-v151/`、`post-v152/`） |
| 逐套复核单（4pane + 引擎页 + 签名 1:1） | `<NN>-<id>/SHEET.png` |
| 量化摘要 | `DIFF-DIGEST-pre.md` / `DIFF-DIGEST-post.md` |
| 签名带成对拼图（宽屏 / 窄槽） | `BANDS-post-*.png`、`PANEBANDS-*.png`、`sig_top_1..3.png`（稿） |
| 渲染侧令牌审计 | `TOKEN-AUDIT.txt` |
| 工具链 | `tools/{pi,pick,sweep,cmp,sheet,digest,bands,panebands,audit,textprobe}.py` |
