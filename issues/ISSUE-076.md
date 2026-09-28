# ISSUE-076 手机侧：引擎页向下滚动后**无法滚回顶部**（切页签不复位，仅 force-stop 恢复）

> **编号说明**：任务书原写「ISSUE-038（新）」，但 **ISSUE-038 已被既有 issue 占用**（长会话渲染优化）
> ⇒ 写前 `Get-ChildItem pipocket\issues` 复核（当时占到 075），分配为 **ISSUE-076**。
> **状态**：⚠️ **未修；已确认为真实缺陷**（可复现，非取证假象）——**累计 2 轮共 10 次上滑全部无效、2 次切页签无效**，
> 设置页/会话页同会话内对照正常（见下「task-30 D1 补充取证」）。
> **发现**：2026-09-29 02:09 起，ph-runner（task-28）顺带发现，**2 次复现**；
> 设备 OPPO PMA110 / Android 16 / ColorOS / 1440×3168 @640dpi（360×792dp）。
> **观测版本**：**v1.1.6/118**（task-28）与 **v1.1.8/120**（task-30 D1 复现）。
> **落盘**：phase-85 手机侧接管会话（tb-docs）。

## 现象

- 引擎页**向下滚动后，5 次 `input swipe` 均无法把页面滚回顶部**（含 **1200ms 慢拖**；起点 y=2800/2860）。
  每次 dump 内容**完全一致**（`dump-13-engine-top.xml`、`dump-14`、`dump-15`、`dump-17` 逐字相同）。
- **切页签返回不复位**（`dump-16-engine-reenter.xml`）。
- **只有 `am force-stop` 后重启才复位**（`dump-18-after-restart.xml` → `dump-19-engine-fresh.xml`）。
- **对照**：**会话页 / 设置页上下滚动正常**；横屏下引擎页顶部内容可见，**可绕过**。
- 来源：`_scratch/ph-takeover/REPORT.md` §顺带发现 1（`:128-129`）。

## 最小复现（手机）

1. 冷启动 App → 引擎页；
2. 向下滚动到页面底部；
3. `adb shell input swipe <x> <y1> <x> <y2> <ms>` 从下往上拖 **5 次**（其中一次 1200ms 慢拖；起点 y≈2800/2860）；
4. 每次 `uiautomator dump`：页面内容与第 2 步后**完全一致**（未回到顶部）；
5. 切页签再返回：**仍一致**；
6. `am force-stop com.pipocket.pipoc` + 重开 → **复位**到顶部。

> `[未验证]` 更细的逐次 swipe 记录（起点命中节点、每步 dump 对照）**待 task-30 D 补齐**后回填本节。

## task-30 D1 补充取证（**v1.1.8/120**，2026-09-29 02:50–02:53）—— 确认为真实缺陷

> 来源：`_scratch/ph-takeover/D-evidence.md` §D1、`D1-repro-log.txt`、`D1-contrast-log.txt`。
> 竖屏 `cur=1440x3168`。每次尝试后都 dump，「最顶部内容块」作为指纹。

| 步骤 | 手势（`input swipe`） | dump | 最顶部内容块 |
|---|---|---|---|
| S1 初始（顶部） | — | `D1-01-engine-top.xml` | `引擎 / EngineService 只管进程生命周期 · JSONL 帧拆装 · RPC 关联` |
| S2 向下滚 3 次 | `720,2400→800 300ms` | `D1-02-engine-scrolled.xml` | `已加载扩展与技能 信任已开启…` |
| U1 | `720,2400→800 300ms` | `D1-03-attempt1.xml` | 未变 |
| U2 | `720,2700→400 400ms` | `D1-03-attempt2.xml` | 未变 |
| U3 | `720,2860→300` **1200ms 慢拖** | `D1-03-attempt3.xml` | 未变 |
| U4 | `720,700→2500 300ms`（起点在日志面板**之上**） | `D1-03-attempt4.xml` | 未变 |
| U5 | `720,2850→500` **2000ms 极慢拖** | `D1-03-attempt5.xml` | 未变 |
| R1 切页签再回来 | — | `D1-07-engine-reenter.xml` | 未变（**未复位**） |
| R2 `force-stop` + 冷启动 | — | `D1-08-engine-after-restart.xml` | `引擎 / EngineService…`（**复位**） |

**统计**：本轮 **5/5 次上滑无效**（含慢拖、含不同起点）＋切页签 1/1 无效＋force-stop 1/1 有效；
加上 task-28 那轮（5 次），**累计 10 次上滑无效、2 次切页签无效**。

**同会话内对照（同一天、同一设备、同一 App）**：

| 页面 | 下滚后再上滚 | 证据 |
|---|---|---|
| **设置页** | ✅ **回到顶部，指纹逐字相同**（`RESULT: settings returned to initial top = True`） | `D1-09-set-top.xml` / `D1-10-set-down.xml` / `D1-11-set-up.xml`、`D1-contrast-log.txt` |
| 会话页 | 列表短，未构成滚动对照 | `D1-04/05/06` |
| **引擎页** | ❌ **回不去** | 上表 |

**影响面（如实）**：引擎页顶部的「引擎状态卡 + 启动/停止/强制重启」下滚后**拿不回来**，只能 `force-stop` 重启；
横屏下状态卡在首屏可见，**可绕过**（`dump-63-l-engine.xml`）。

## 代码线索（**线索，未验证**）

- 引擎页**页面级滚动是裸 `ListView`**（`app/lib/ui/engine_page.dart:420`），**没有 `ScrollController`**；
- **同页存在第二个可滚动区域**：日志卡的 `SingleChildScrollView`（`app/lib/ui/engine_page.dart:813`）
  ⇒ 若 swipe 起点落在该区域，手势会被**内层**吃掉、外层页面不动 ——
  与 phase-84 记录的环境坑 **#4「`input swipe` 落在日志卡片内部只会滚日志列表自身」同型**；
  **这是当前最可疑的线索，但未验证**（需要记录每次 swipe 起点命中的节点 + 内层/外层滚动位置）；
- 「切页签不复位」与 `IndexedStack` 保活语义一致（页面常驻、offset 保留）⇒ **切页签本就不是复位路径**。

## 未验证（如实）

- ✅ **是否在 v1.1.8/120 复现** —— **已在 task-30 D1 复现**（5/5 上滑无效，见上节）。
- `[未验证]` **直接成因**：内层日志卡吃手势（但 U4 的起点在日志面板**之上**、U5 极慢拖也无效 ⇒ 单纯"内层吃手势"解释不完全）
  / 外层 `ListView` 状态异常 / 其它 —— 需记录每次 swipe **起点命中节点 + 内外层滚动量**。
- `[未验证]` 是否与**日志卡是否展开**有关（本轮未单独切换展开态做对照）。
- ✅ 逐次复现动作与证据链已由 task-30 D1 补齐（上表 + `D1-repro-log.txt`）。
- `[未验证]` **是否在平板（宽屏/四栏）同样出现**（本轮只在手机侧观测）。
- `[未验证]` 与「设置页可正常回顶」的差异根因（两页滚动结构不同处尚未逐行比对）。

## 关联

- `_scratch/ph-takeover/REPORT.md` §顺带发现 1；`dump-13/14/15/16/17/18/19-engine-*.xml`
- 环境坑同型：`docs/progress.md` phase-84 环境坑 #4（日志卡内部 swipe 只滚内层）
- 代码：`app/lib/ui/engine_page.dart:420`（页面 `ListView`）、`:813`（日志卡内层 `SingleChildScrollView`）
