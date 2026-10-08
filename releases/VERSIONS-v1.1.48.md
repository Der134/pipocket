# PiPocket 交付版本清单 — v1.1.48 (160)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:5x。本批 = **swiss 遥测三列宽度自适应**（承接 v1.1.47 同因问题）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.48 / 160** |
| pipoc | 72,190,466 B · sha256 `B225FE4CCDDB1DA6886CC56F7A4EA80EDD9F6EE83F48781326BF3EE575D4C94D` |
| 安装 | 平板已装 v1.1.48（当前风格 **04 neubrutalism**） |
| 被取代 | v1.1.47/159（产物已删） |

## 2. 改动（FACT）

**同因**：`_telemetrySwiss()` 的三列是横排（`IntrinsicHeight` + 三列 + 竖分隔），为**满宽**设计 ⇒ 聊天右栏窄列会截断。

**修复**：包一层 `LayoutBuilder`：
- `maxWidth < 420` ⇒ **纵向堆叠**三列（用 **1px 横线**分隔）；
- 否则 ⇒ 原「三列 + 竖线分隔」（仍未使用 `stretch`，遵守 AGENTS §5.2）。

## 3. 闸门（构建三校验）

```
analyze → "No issues found!"                      ✅
build   → 输出匹配 "Built build ... (68.8MB)"       ✅
copy 前 → 源 sha256 B225FE4C… ≠ 上一版 6BDE3E51…    ✅
```

真机：聊天页健康度 **0.096**（无空白）；窄列堆叠遥测完整显示（`RPC 延迟 651ms / pi 1.0.4`、`APP 内存 354MB / 8 工具`）。

## 4. UNKNOWN（必须说清）

- **swiss 窄列路径未做真机目视验证**：平板当前风格是 04 neubrutalism，截图看到的是 **brutal 变体**。
  缺的证据：切到 **02 swiss** 后截聊天右栏 —— 判据=`SWISS TELEMETRY` 卡在窄列是否三列纵排且无省略。
- 逐套**字体/文案**回稿核对（字号/字重/大小写/副行文案）仍未做。

## 5. 下一步

1. 切到 02 swiss 复验窄列（或由用户切换后我抓图）。
2. 逐套回稿核对字体与文案（从已改的 01/02/03/04 开始）。
3. 第五套（05 exaggerated）起按三处流程滚动。
