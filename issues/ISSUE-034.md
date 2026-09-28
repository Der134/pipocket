# ISSUE-034 引擎日志落盘 + 一键诊断导出（key 脱敏）——排查不再依赖 adb

## 【做什么】

现状：引擎 stdout/stderr 只进内存 `stdoutBuf`（`engine_service.dart:46`），App 一重启就没了；
每次排查「某供应商不能用」都要连 adb + 解 APK 里的 pi.tgz 本地复现（phase-19 方法论）。
用户侧完全没有自助手段。

**① 引擎日志落盘（`lib/engine_log.dart`，纯 dart）**

- 位置：`<support>/logs/engine-YYYYMMDD.log`（私有目录，不占共享存储）。
- 写入点：`EngineService.start()` 起一条"=== 启动（cwd=…）==="分隔；
  stdout/stderr 每行落盘（stderr 带 `[stderr]` 前缀，与 cliLog 同格式）；崩溃时落退出码。
- 滚动：按天分文件；单文件超 2MB 截断重开；启动时清理 3 天前的旧文件。
- **落盘原文不做脱敏**（私有目录 + 自己用），脱敏只在导出时做。

**② 一键诊断导出**

- 引擎页自检卡加「导出诊断包」按钮（与「运行」同排）。
- 收集：最近 400 行引擎日志 + `settings.json` 全文（脱敏后）+ auth.json **只取供应商 id 列表**
  （key 绝不进包）+ models.json 的 baseUrl 配置（脱敏）+ 当前工作区/引擎版本（manifest）
  + `Platform.operatingSystemVersion` + 导出时间。
- 输出：`<appExternalFilesDir>/diagnostics/diagnostics-<时间戳>.txt`，snackbar 显示完整路径
  （用户可用文件管理器取走/分享）。不申请新权限、不走分享 intent（保持零插件）。
- **脱敏规则**（导出时统一过一遍，宁可误伤不可漏）：
  - `sk-` 开头的长 token → 保留前 5 字符 + `***`；
  - `Bearer <token>` / `Authorization` 头 → `***`；
  - auth.json / models.json 一律**结构化取字段后重组**，敏感字段根本不进包。

## 【验收标准 checkbox】

- [x] 启动引擎 → logs/ 出现当天日志，含启动分隔行（真机：`14:04:02 ════ 引擎启动（cwd=…）════`）
- [x] 引擎退出路径落退出行（停止/崩溃共用 exitCode 回调）
- [x] 点「导出诊断包」→ 文件生成、路径在 snackbar 可见；**包内 grep 不到任何 key 原文**
      （真机：`grep -cE "sk-[A-Za-z0-9_-]{10,}"` = 0）
- [x] 3 天清理逻辑随 startSection 触发（每次引擎启动检查一次）
- [x] `dart analyze` 零问题
- [ ] 构造一次错误请求验证错误行落盘（需真实 key 触发失败，挂 ISSUE-022 在线回归一起做）
      — **phase-83 D2(c) 实测 = FAIL（本项仍开放）**：离线两次失败（21:48 聊天 `网络连接失败或超时`、
      21:52 连通性自检 `自检失败：请求失败。`）在**导出的诊断包里没有任何错误行** ——
      包内日志段最后一条时间戳仍是 `21:35:49 ════ 引擎启动（cwd=/storage/emulated/0/Documents）════`，
      `grep 自检|请求失败|Network is unreachable|unreachable` **命中 0**。
      ⇒ **RPC 层失败（`success:false`）不落盘**，与独立验证读出的「只有非 JSON stdout/stderr 落盘」
      （`_scratch/ph2_verify.md`、本 issue 下方「设计微调」段）一致。
      **同轮 PASS 的部分**：key 脱敏 OK（诊断包 15881 B / 128 行：`sk-…` **0**、`Bearer <非***>` **0**，
      32+ 长度串 70 命中去重 65 **全是 UUID**）。证据 `_scratch/ph3/d2_diag_pkg.txt`、
      `_scratch/ph3_report.md` §①D2(c)、§③.1。⚠️ release 无 `run-as` ⇒ **无法验证**引擎 stderr 是否有别的落盘通道。
      ⇒ **交叉引用**：手机侧 phase-83 与平板 phase-84 的 F4（`ISSUE-073` 第一部分）**同结论**
      （失败后诊断包日志段只有启动/退出行）；本项验收口径（PASS 只指脱敏/导出 **vs** 扩展日志做 prompt 级失败落盘）
      **仍待拍板**，见 `ISSUE-073` 第一部分与 `acceptance.md` §6 O16。

## 真机验收记录（2026-09-21，phase-33）

诊断包实测内容：引擎 0.85.1（资产版本 2）/ 当前工作区 / running / 系统版本 /
引擎日志分隔行 / settings.json 快照（shellPath 等非敏感字段原样）/ auth.json 只列
`deepseek, moonshotai-cn` / models.json 无自定义路由。输出到
`/sdcard/Android/data/com.pipocket.pipocket/files/diagnostics/`，文件管理器可直接取。

设计微调（与规格的差异）：JSON 帧不落盘 —— 体积大且内容已在会话文件里，
落了只是噪音；落盘范围 = 引擎启动/退出分隔行 + 非 JSON 行（报错所在）+ stderr。

## 【被什么阻塞】

ISSUE-033（同批改动 chat_page/engine_service 邻近区域，先合避免冲突）。

## 事实依据

- `engine_service.dart:46`（stdoutBuf 内存态）、`:142-149`（stdout/stderr 流挂接点）
- `pages.dart` 自检卡（「内嵌引擎自检（实验）」区域，导出按钮的接线点）
- 相位-19 方法论（`_scratch/probe-kimi.mjs`）——本 issue 把"复现"的用户侧成本从 adb 降到一次点击
