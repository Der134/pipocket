# PiPocket 交付版本清单 — v1.2.13 (202)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10 04:4x。
> 本批 = **ISSUE-090 收口**（手机窄屏也显示副串；「步」口径写进 UI）+ **A10 横屏补测取证**（无代码修复）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.13 / 202** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.13-arm64-release.apk` |
| 体积 | **72,292,154 B** |
| sha256 | `9F8F67F91FF130BC11EC7DF84614B40C54B5DF82CE2DDDDFBBADA9CA7C0F137D` |
| 上一版（交付） | v1.2.12 72,292,054 B sha256 `87F9375B…8A78` ⇒ **不同**（+100 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.13/202，数据保留） |

## 2. 变更

1. **手机窄屏也显示副串**：`compact` 时不再整段隐藏统计副串，改为**短副串** `1.6M tok · 95.2%`
   （省标签不省数值）；实现 = 新纯逻辑 `LiveStats.stripSecondaryShort` + `_statsBar` 按 `compact` 选用（+1 断言）。
2. **「步」口径写进 UI**：面板行标签 → 「**轮次 · 步数（模型推进）**」，避免与 pi TUI 定义歧义
   （仍未逐字对齐：其标签不在随包资产内，无法回源 —— 见 ISSUE-090 §7）。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 33/33 文件全绿（usage_metrics_test +1 断言）      ✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.13 / versionCode=202 ✅
```

## 4. 同批：A10 横屏补测（FACT，无代码改动）

- **几何**：横屏页面视口 **2014 px**；折叠内层 **280 px（112 dp）** ⇒ 死区 **13.9%**（整卡 27.6%）；
  **展开**态内层**可见 424 px**（内容 380 dp = 950 px，被视口下沿截断）⇒ **可见 21.1% / 内容 47.2%**（整卡内容 60.8%）。
  ⇒ 再次验证「日志卡固定 dp、死区只由视口高度决定」，且横屏展开必须**两口径并列**。
- **行为**：卡外起点回顶反复拖动后，4 个锚点**精确回到顶态**（`1050`/`1545`）—— **两次独立复现** ⇒ 「可正常回顶」成立（折叠态）。
- **踩坑回写**：横屏屏高仅 2136，沿用竖屏的 `y=2400` 终点会**越界触发 home 手势**把 App 滑到桌面（假象：「一直回不去」）
  ⇒ 与 ISSUE-076 方法学第 ① 条同源，横屏下再次踩到，已回写。
- **同日 part5 补齐（关键更正）**：日志卡**一直是展开态**（展开状态跨重启保留）—— 上一轮判「展开失败」是**标记文本识别错**；
  改用**内层卡高度判形态**后两个空白格都有有效样本：① **展开内层实测 950 px = 380 dp**（到底态卡完整可见时直接量到，
  「固定 dp」由推导升为**实测**）；② **Test A 成立** —— 起点取卡内 bounds `[308,134][3083,1084]`、swipe `(1696,656)→(1696,956)` ⇒
  **外层锚点与到底态全同（零位移）**；③ **Test B 第三次复现**（卡外回顶 ⇒ 锚点精确回到 `1050`/`1545`）⇒ 回顶在**展开态**同样成立。
  ⚠️ 仍未达成的一半：该位置内层**无滚动空间**（内容 950 px 全可见）⇒ 「内层真的滚了」在横屏未复现，只有「外层收不到拖动」有证据。

## 4bis. 同批补验：A12 残余 HTTP MCP 通道 + OAuth（**无版本变更**）

host 侧 Streamable HTTP MCP 服务器 + `adb reverse tcp:8899 tcp:8899`（**不碰用户 MCP 配置**）⇒ pi 1.0.4 走完
`initialize(2025-11-25) → notifications/initialized → GET /mcp(405 可容忍) → tools/list → tools/call(带 _meta.progressToken) → DELETE`，
会话文件 `MCPHTTP:A12PROBE`/`isError:false`；`exposure=hidden` 只 `initialize`+`DELETE`、会话文件 `not found`/`isError:true`（**与 stdio 同语义**）；
OAuth：401+`resource_metadata` → RFC 9728/8414 → DCR → pi 打印 **PKCE(S256)+loopback+state** 授权 URL（回调超时符合预期）。
App 侧 `mcp_manager.dart:82` = `mcp login <name> --timeout 90` + 「复制授权 URL 兜底」⇒ 设计匹配。详见 ISSUE-080 末段。

## 5. 花费

**零真实调用**（本批只有 UI 文案/短副串改动 + 设备侧测量）。

## 6. 证据

- A10：`_scratch/a10-landscape-2026-10-10/`（各步 dump + 脚本 + 锚点记录 + 桌面假象截图）
- ISSUE-090 §7（收口）；ISSUE-076「A10 补测」段；`docs/progress.md` phase-130；`docs/acceptance.md` §32
