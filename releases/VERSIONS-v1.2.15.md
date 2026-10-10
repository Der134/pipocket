# PiPocket 交付版本清单 — v1.2.15 (204)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **ISSUE-092 修复：切换会话即同步工作区** + 引擎栏「工作区」卡随之刷新（用户 2026-10-10 拍板）。
> 证据包：`_scratch/tablet-closeout-2026-10-10/README.md` §10（+ `shots/op18_*.png`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.15 / 204**（`app/pubspec.yaml` 与 `app/lib/app_version.dart` 三处同步） |
| 产物 | `pipocket-v1.2.15-arm64-release.apk` |
| 体积 | **72,289,214 B** |
| sha256 | `383DBD30481B69F826670313C12C4369CB728C56140CEB5BF5CCB4643EAF0F84` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.15**（覆盖安装，数据保留） |

**产物复核（AGENTS §5.2）**：与 v1.2.14 哈希不同 ✓；`releases/` 副本**双次读取一致** ✓；
`zipfile.testzip()` = None（440 成员）✓；与**构建镜像产物**一致 ✓；与**设备拉回 base.apk** 一致 ✓（三处同哈希）。

## 2. 问题（ISSUE-092）

- **A（显示陈旧，FACT）**：跨工作区 `/import` 后，聊天页头（`_svc.cwdOverride`）立即变，而**同一屏**引擎栏工作区卡
  （`_ws.currentPath()`）保留启动时旧值，**重启 App 后**才正确 ⇒ 持久层没问题、卡片未在变更后重取。
- **B（口径错误，FACT + UNKNOWN）**：`sessions_page._continue → SessionManager.switchSession` **只发 RPC**、不同步工作区，
  而 pi 的 `switch_session` 会采用**目标会话头行的 `cwd`** 重建 runtime ⇒ 页头显示的工作区与引擎实际 cwd 可能不一致。

## 3. 修复（用户拍板：**切换会话应同步工作区**）

| 文件 | 改动 |
|---|---|
| `app/lib/session_files.dart` | 新增**纯函数** `workspaceToSync(headerCwd, currentPath)`：目标 cwd 缺失/为空/与当前逐字相同 ⇒ `null`（不动），否则返回目标 |
| `app/lib/session_manager.dart` | `switchSession()` 在**成功位校验之后**、`sessionChanged++` 之前调用新的 `_syncWorkspaceForSession(path)`：读目标会话头行 cwd → 按 `workspaceToSync` 判据写 `WorkspaceManager.setCurrentPath` + `EngineService.cwdOverride` + `_enteredPath`（与 `/import`、`enterWorkspace` 同一口径 ⇒ 单点覆盖会话列表点选/克隆/分叉前的切换/重命名流程） |
| `app/lib/session_manager.dart` | `importSessionFile` 改为**切换前**记录当前工作区，回执「（已同步）」判据不再被新同步逻辑吃掉；同步动作保留一次**幂等兜底** |
| `app/lib/ui/engine_page.dart` | `attach/detach` 订阅/退订 `_sess.sessionChanged`；新增 `refreshWorkspace()`（只重取工作区 + 该工作区会话数），`refresh()` 复用它 ⇒ 卡片不再停留在启动时旧值 |

**设计要点**：判据抽成纯函数（可逐值断言）；同步失败**不抛**（切换本身已成功）；不在 `sessions_page` 各自写工作区（避免双写分叉）。

## 4. 验证

**闸门**：`dart analyze` 0 问题 ✓ / 逻辑测试 **34/34**（新增 `session_workspace_sync_test`：9 条纯函数断言 + 23 条接线契约）✓ /
单包前台构建 `√ Built …(68.9MB)` EXIT=0 ✓ / 装机 1.2.15 ✓。

**真机 A/B（零成本，`op18_ws_sync.py`，每阶段断言方向 + 归一化尾两段）**：

| 步骤 | 页头（`cwdOverride`） | 引擎卡（`currentPath`） | 判据 |
|---|---|---|---|
| ① `/cd` → `pi agent/default` | `pi agent/default` | `pi agent/default` | ✅ 一致 |
| ② `/cd` → `Download` | `0/Download` | `0/Download` | ✅ 一致 |
| ③ **切到 `pi agent/default` 组的会话 `hi`**（当时工作区 = Download） | **`pi agent/default`** | **`pi agent/default`** | ✅ **修复判据**（修复前页头会停在 `Download`、卡片陈旧） |
| ④ 收尾 `/cd` → `pi agent/default` | `pi agent/default` | `pi agent/default` | ✅ 还原 |

**反向方向**（切到 Download 组会话 ⇒ 两处同变 `0/Download`）见 `shots/op17_02_switch_to_download.png`；
**目视证据**：`shots/op15_03_switch_to_default.png`（v1.2.15，页头 `hi …/pi agent/default` + 引擎卡同值）。

## 5. 未验证（如实，不计 PASS）

1. **引擎进程实际 cwd 仍无零成本回读手段**：本轮的判据是「App 侧两处 UI 一致」，**不等于**直接读到了 pi 进程的 cwd
   （推断依据：pi `switch_session` 采用目标文件头 cwd，与 `enterWorkspace` 的既有注释同源）。要硬判定需加只读命令。
2. `renameSession`（切换过去改名再切回）在**跨工作区**场景会瞬时切两次工作区；本轮未构造该真机样本。
3. 手机侧（PMA110）未装机复验；B15/MCP 等其它未验证项见 v1.2.14 记录 §5。
