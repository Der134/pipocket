# PiPocket 交付版本清单 — v1.2.14 (203)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **平板端全量交付闭环**：A19 残余收口（18/19·20/22/选择器标定）+ **三处「实底强调块」按稿整改**（用户批准）
> + 平板功能面零成本回归 + 十文档同步。证据包：`_scratch/tablet-closeout-2026-10-10/README.md`。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.14 / 203**（`app/pubspec.yaml` 与 `app/lib/app_version.dart` 三处同步） |
| 产物 | `pipocket-v1.2.14-arm64-release.apk` |
| 体积 | **72,292,558 B** |
| sha256 | `55278AE7E89419C45B0E8CA112C03465B876199427CA4B6BD395AB0FCADCBA75` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.14**（覆盖安装，数据保留） |

**产物复核（AGENTS §5.2 三项 + 三处一致）**：`releases/` 副本**双次读取 sha256 一致** ✓；
`zipfile.testzip()` = None（440 成员）✓；与**构建镜像产物**一致 ✓；与**设备 `pm path` 拉回的 base.apk** 一致 ✓
（三处同一哈希 `55278AE7…BA75`）。

## 2. 代码改动（4 处 + 1 getter + 1 契约测试）

| 文件 | 改动 | 依据 |
|---|---|---|
| `app/lib/ui/tokens.dart` | `brandBg/brandFg` 注释扩为「π logo / 模型键 / 状态徽标」；新增 `chipBg`（`pipog && dark` ⇒ `#383838`，否则 `accentSoft`） | 22 稿逐点采样 |
| `app/lib/ui/engine_page.dart:1148-1161` | 引擎栏「运行中」徽标 `okSoft/ok` → `brandBg/brandFg` | 稿 22 套扫描：19 套 = 该套 `accent` 实底 |
| `app/lib/ui/chat.dart:729` | 工具卡「执行成功」徽标 `ok/okSoft` → `brandFg/brandBg`；失败态 `errText/errBg` 不动 | 稿 4/4 抽检 = `accent` 实底 |
| `app/lib/ui/chat.dart:1136-1162,1244-1262` | 模型键 `accent/btnText` → `brandBg/brandFg`；思考键 + 3 指标胶囊 → `chipBg` | 22 暗稿：模型键白底黑字、胶囊中性 `#383838` |
| `app/test/logic/tool_error_badge_test.dart` | 成功徽标断言随规则更新（仍要求失败分支在前） | 契约测试随规则演进 |

**不变量**：非 pipog 主题 `brandBg == accent`、`brandFg == btnText`、`chipBg == accentSoft` ⇒ 其余 20 套取值逐字节不变。

## 3. 真机复验（FACT，P3→sRGB 比色；稿 ↔ 机）

| 套 | 元素 | 稿 | 改前 | 改后 |
|---|---|---|---|---|
| 19 | 引擎栏徽标 | `#0000FF` | Δ213 | **Δ0** |
| 20 | 引擎栏徽标 | `#D2AE37` | Δ140 | **Δ3** |
| 21 | 引擎栏徽标 | `#D97757` | Δ127 | **Δ0** |
| 22 | 引擎栏徽标 | `#FEFEFE` | Δ223 | **Δ2** |
| 22 | 模型键 | `#FFFFFF` | Δ207 | **Δ0** |
| 22 | 思考键 / 指标胶囊 | `#383838` | Δ25 | **Δ0** |
| 21/19 | 模型键·思考键·指标胶囊 | — | — | **Δ0（无回归）** |
| 20 | 上述四项 | — | — | Δ1/Δ5/Δ7/Δ3 |
| 21 | 工具卡成功徽标 | ≈`#D97757` | `okSoft` 淡绿 | **Δ0（宽 115dp）** |

功能面零成本回归（`/tree`、`/import`×2 含跨工作区同步、工具卡 + 入参条、**F5 图片渲染目视确认**（`read` → 图片块 + caption `图片 · image/png · 约 1.6 KB（点图放大）`）、
失败态徽标、统计条、会话菜单、导出、MCP hub、B15 开关读写、资源页）
与整页走查（横/竖 24 张非白比全部 > 0）见证据包 §4/§5。

## 4. 闸门

```
dart analyze      → No issues found!                       ✅
逻辑测试          → 33/33 全部通过                          ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB)  EXIT=0  ✅
产物              → 双次哈希一致 + testzip + 镜像一致 + 设备一致  ✅
装机              → 平板 1.2.14 覆盖安装（数据保留）        ✅
花费              → 1 次意外真实调用（探针 `%2Ftree`，<$0.01；会话已删，如实登记） 
```

## 5. 未验证（如实，不计 PASS）

1. **MCP「新增/删除 Server」UI 本轮未重跑**（需写用户 `mcp.json`；只做到 hub 页可达 + 空态正确）。
2. **引擎栏「工作区」卡在跨工作区操作后不刷新**（显示陈旧，重启后自证）⇒ 新立项 **ISSUE-092（待拍板）**；
   同条涵盖「切换会话是否应同步工作区」的 UNKNOWN。
3. **导出 HTML 回执文本**未捕获（snackbar）；重命名/克隆/分叉只验证菜单项存在。
4. **04 / 15 的引擎栏徽标**按稿为套内专色（`#FFDE59` / `#606C38`），统一到 `accent` 后残差 Δ89 / Δ22（未新增套级机制）。
5. **18 aurora glow/motif 强度**：要逼近稿需新增参数机制（未做，需拍板）。
6. **22 亮变体无稿**：改动后其模型键亦为白底黑字（与 `brandBg` 定义一致），只能标注语义一致。

## 6. 证据

`_scratch/tablet-closeout-2026-10-10/README.md`（总账）、`shots/`（截图 + dump）、`crops/`（稿机并排）、
`tools/`（标定/比色/回归/还原脚本）、`logic-tests2.log`（33/33）。
台账更新：`_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md`（§22 第二轮 + 新增 F-35/F-36 条目见 CHANGELOG 五十一期）。
