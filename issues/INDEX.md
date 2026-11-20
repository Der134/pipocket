# PiPocket 本地 Issue 列表（A3）

> **状态口径（2026-10-10 五档化，E6 收口）**：表格「被什么阻塞」列的状态一律归入五档 ——
> `未修` / `已修 PASS` / `已定性非缺陷` / `已证伪` / `不可判定`；**禁止**再用「待拍板 / 状态不明 / 未复现 / 未定性」这类
> **无时点模糊标记**（若确需保留判断语，必须写成「已拍板（日期）→ …」或「判定：<五档之一>（日期）」）。
> 复核来源：`_scratch/standards-reorg/VERIFY-STALE-ADDENDUM.md` A-20（19 处扫描：真错 2 / 过时 1 / 其余 16 对照无误）。

| 编号 | 标题 | 被什么阻塞 | 批次 |
|------|------|-----------|------|
| ISSUE-001 | 桥接骨架：HTTP+WS 服务、pi 子进程拉起、JSONL↔WS 双向转发 | 无 | 3 |
| ISSUE-002 | 桥接安全：配对 token 生成与校验、仅局域网绑定、限速与安全说明 | 001 | 3 |
| ISSUE-003 | 桥接会话 API：sessionDir 扫描解析 /sessions、删除、导出下载、workdir 浏览 | 001 | 3 |
| ISSUE-004 | 桥接设置与代理 API：settings.json 白名单读写（备份）、/exec 白名单（install/remove/update/list/config）、auth.json 凭证状态、qrcode | 001 | 3 |
| ISSUE-005 | 桥接保活与自检：pi 崩溃自动重启、优雅退出、`npm start` 启动自检（node 版本/pi 可用/端口/打印连接二维码） | 001-004 | 3 |
| ISSUE-006 | 批次2补充实测：工具调用事件、extension_ui 往返、switch_session/fork/clone/get_entries/export_html、会话文件格式、bash 直连、prompt.images | 无（可与 001 并行） | 2 |
| ISSUE-007 | Flutter 工程搭建 + 3 套风格 HTML mockup（demo 静态页，供选定） | 无 | 2 |
| ISSUE-008 | A2 设计规范 ui-spec.md + 全部页面 Flutter 静态实现（假数据） | 007 且用户选定风格 | 2 |
| ISSUE-009 | P1 连接页 + 配对流程 + 连接状态机（不可达/认证失败/已连接）+ 工作目录选择与项目信任开关 | 002、004、008 | 3 |
| ISSUE-010 | P3 聊天页核心：流式渲染（text/thinking 组装）、发送/停止、steer/followUp 询问、模型与思考档位快捷切换、用量费用条 | 001、006、008 | 3 |
| ISSUE-011 | P3 工具调用折叠卡：tool_execution_* 三事件驱动、参数/输出展开、运行中可中止 | 010 | 3 |
| ISSUE-012 | P2 会话列表页：列表/继续/新建/删除/重命名/分叉/克隆/导出 HTML | ✅ **PASS**（phase-16 全量落地：真数据列表/切换/新建 + 删除/重命名/导出 HTML/克隆/分叉；fork 在线回归 phase-64、删除与导出 HTML 复验 phase-75/76，见 `acceptance.md` §2） | 3 |
| ISSUE-013 | P4 设置页：PRD §5 映射表 42 项逐项落地（模型/工具/会话/压缩/扩展/上下文/信任/网络/Shell/图片/llama/关于），无空白项 | 004、009、010 | 3 |
| ISSUE-014 | 断线重连与错误区分：指数退避、get_entries 游标补齐、桥接不可达 vs 模型报错 vs pi 崩溃三种展示 | 010 | 3 |
| ISSUE-015 | 全链路走查与 UI 打磨：连接→建会话→提问→看工具调用→继续会话→分叉→导出，双端联调 | 009-014 | 4 |
| ISSUE-016 | 交付：签名 release APK + 真机（Xiaomi Pad 7S Pro）安装验证 + docs/install.md + docs/acceptance.md + README 终稿 | 015 | 4 |

依赖图（简化）：001 → 002/003/004 → 005；008 → 009 → 010 → 011/012/013/014 → 015 → 016。

## 主线变更（2026-09-20 用户拍板：B1 纯本机单 APK，见 ISSUE-017）

| 编号 | 标题 | 被什么阻塞 | 批次 |
|------|------|-----------|------|
| ISSUE-017 | 闸门实测：单 APK 内嵌 Node 引擎跑 pi（A/B PASS；**C 已于 phase-05 PASS、D 已于 phase-49 关闭**，见 `acceptance.md` §1） | 无 | 2.5 |
| ISSUE-018 | 引擎资产打包与 node_modules 裁剪（393→59MB）+ 首启落盘 + 通信实测 | 017 闸门 C PASS ✅ **PASS** | 2.5 |
| ISSUE-019 | App 内嵌引擎服务化 + 聊天页真实接线（流式/统计/停止） | 018 ✅ **PASS（E2E）** | 2.5 |
| ISSUE-020 | key 录入页 → 写 auth.json（私有目录）+ 供应商状态展示 | 019 ✅ **PASS** | 2.5 |
| ISSUE-021 | 内置 bash 工具链（jniLibs libbash.so + shellPath 刷新） | 019 ✅ **PASS（工具调用闭环）** | 2.5 |

原 ISSUE-001~005（电脑端远程桥接）降级为**可选迭代**；原 009~016 页面与交付主线不变，
仅"连接页"范围改为引擎模式（详见 PRD §9）。

## 批次3 拆解（2026-09-20 晚，phase-16 之后）

| 编号 | 标题 | 被什么阻塞 | 优先级 |
|------|------|-----------|--------|
| ISSUE-022 | 真实 key 在线回归（key 注入通道 + 首启引导 + unknown 模型显示 + 6 项在线回归） | **已无阻塞**：手机已有可用凭证（phase-81 手机复验仍为「已配置 1 家 / opencode-go」，`_scratch/ph/ph05`），在线回归由 phase-64/76/81 分批覆盖；ISSUE-024 曾更正「卡点不在 key，而在供应商目录缺项」（第 110 行） | **P0** |
| ISSUE-023 | 内嵌 Node 执行 pi CLI（扩展安装/列表/移除、pi 版本、llama.cpp） | 无 ✅ **真机 PASS（冷启动两轮）** | P1 |
| ISSUE-024 | Kimi / Moonshot 供应商录入缺项与 401 归因（补 `moonshotai` + `moonshotai-cn`） | 无 ✅ **真 key 回归 PASS（2026-09-28 phase-84 平板真机，v1.1.6/118）**：设备已录 `{opencode-go, deepseek, moonshotai-cn}` 三家；picker 选 `moonshotai-cn/kimi-k2.6`（chip 逐字）→ 发 `Reply with only OK` → 助手回复 **`OK`**（8.5s，`$0.00 · 3 条`），**无 401 / 无错误气泡**（`_scratch/tb81/evidence2/TASK7_REPORT.md` K2、`k2_*.xml/png`）。原「待用户真 key 回归」关闭 | **P0** |
| ISSUE-025 | 回答渲染改打字机 + 平滑跟随滚动（修「每行字快速上跳」） | 无 ✅ **真机 PASS（流式全流程）** | **P0** |
| ISSUE-026 | 工作区（工作目录）与文件导入对话：能力查证 + 落地 | 目录选择器需加依赖；图片附件依赖 ISSUE-010 余项 | P1 |
| ISSUE-027 | 返回到根页面会杀掉 pi 引擎进程（前台 Service 却仍常驻） | 无 | P1 |
| ISSUE-028 | 聊天输入框「插入文件」：图片走 `prompt.images`、文本内联、大文件走 `bash cat` | 无（SAF 不需要权限、不加插件）✅ **通道已闭环**：文本内联/图片/附件 chip 旋转三面均有真机证据（详见 `acceptance.md` §2 附件行与 §6 O5）。**2026-09-29 phase-85**：手机侧换视觉模型 `opencode-go/deepseek-v4-flash-vision-exp` 复测 **PASS**（逐字母 `Z-Q-7-MARBLE-4419` + 三图形全对）⇒ 图片通道成立。**附注（已修：ISSUE-093 / v1.2.16，方案 A；原「未修」为历史）**：**文本模型**下 App 仍写「（附件：图片，已作为视觉输入）」且不提示该模型不支持图片 → 见 `ISSUE-028.md` 附注 | P1 |
| ISSUE-029 | 聊天框 `/cd` 切换工作区（零模型调用）：种 session 文件 + `switch_session` | ✅ **主体 + 阶段 2/3 均 PASS**：机制 1（phase-16/phase-75 已验）、本地命令（阶段 2）与真机工作区切换（阶段 3）均通；**2026-09-29 phase-85 手机侧接管复验** —— GUI 选 `/storage/emulated/0/Documents` 作工作区（App 内自带浏览器，非 SAF）→ `/pwd` 气泡 `当前工作区：/storage/emulated/0/Documents` 且统计条 `上下文 0% · $0.00 · 0 条`（**零 token**）→ 模型 `read` 相对路径 `ph_probe_note.txt` 成功（答复逐字 `ZQ7-MARBLE-4419`）（`_scratch/ph-takeover/ISSUE-029-evidence.md`、`REPORT.md` §4）。**仍开放**：SAF 单目录授权（降级可选）、会话列表按工作区过滤/分组；trust.json 实测在 `ISSUE-029.md` §七 | P1 |
| ISSUE-010 余 | 附件（prompt.images base64）+ 命令面板（get_commands） | 无 | P1 |

**ISSUE-029 的核心结论（2026-09-20 实测，`_scratch/probe-cd-switch.mjs`）**：

- **pi 没有 `/cd` 命令**（内置斜杠命令 23 个，无 cd/cwd/directory）。终端里换工作区的做法是
  `cd /path && pi` —— cwd 在**进程启动时**定死；**没有任何 RPC 命令能直接设 cwd**。
- **但 `switch_session` 会采用目标 session 文件里记录的 cwd**，并据此重建 runtime。
  实测：种一个 `cwd=X` 的最小 session 文件（只有头行 `{"type":"session","version":3,…,"cwd":X}`）
  → `switch_session` → `success`，**新会话也落在 X 的 sessions 目录下**
  （= 与"在 X 里新开一个 pi"完全等价）。目标目录不存在则报 `MissingSessionCwdError` 且不崩。
- → **`/cd` 可以做到「不重启引擎 + 零模型调用」**：整个过程是本地文件 + 进程操作，
  从不通过 prompt 告诉模型"换目录"。机制 2（重启引擎改 `workingDirectory`）作为兜底。
- **⚠️ Android 拦路虎**：引擎做裸文件系统 I/O，**SAF 选出的 URI 不能当 cwd**。
  要支持任意文件夹（如 `/sdcard/Documents`）必须声明 `MANAGE_EXTERNAL_STORAGE`；
  否则只能用 `getExternalFilesDir()` 或私有目录。⇒ 引擎页那张写死的
  `/storage/emulated/0/Documents` 卡片，**不补权限即便接线也不可用**。
- **入口选型结论**：`/cd` 与「点按钮选文件夹」**不是并列方案，是同一个核心的两个前端**
  （切换机制/校验/刷新/权限/信任完全共享）。GUI 更有可行性 —— 因为它消灭了最容易失败的
  一环：**手打 Android 长路径**；且能顺势承载权限引导与"最近工作区"；还直接接线引擎页已有的假卡片。
  `/cd` 几乎白送（复用同一个 `enter()`），在"已知/粘贴路径、写脚本"场景无可替代。**两个都做，GUI 为主。**
  ⚠️ 两条入口必须走同一个 `enter(path)`，否则会漂移成"按钮能进、命令进不去"。
- **实现路线修正**：既然 cwd 必须是真实路径、权限反正要申请，**SAF 是多余的一层**
  （还要 URI→路径转换，非 primary volume 不可靠）。→ 改成 **"所有文件访问 + 自建目录浏览器"**，
  直接 `Directory(path).listSync()`，不需要原生代码，还能只列可读目录。
- **权限引导已验证可直达**：真机 `resolve-activity` 显示
  `MANAGE_APP_ALL_FILES_ACCESS_PERMISSION` → `Settings$AppManageExternalStorageActivity`。

**ISSUE-028 的能力结论（2026-09-20 实测，见 ISSUE-026）**：

| 文件类型 | 能否进对话 | 通道 |
|---|---|---|
| 图片 jpg/png/gif/webp/bmp | ✅ 视觉输入 | `prompt.images` base64（或放工作目录让 `read` 读） |
| 纯文本/代码/CSV/JSON | ✅ | 内联进 `prompt.message`，或 `read`，或 `bash cat` |
| PDF / Office / 压缩包 | ❌ | pi 无解析器，UI 必须明说做不到 |
| `@file` 写法 | ❌ | pi 在 RPC 模式**显式拒绝**（源码印证） |

**关键补充**：RPC 有一个之前漏掉的 `bash` 命令 —— 它默认把命令输出写进对话上下文
（`excludeFromContext:false`），输出落为 `role:"bashExecution"` 的会话条目。
所以 `bash cat <文件>` 就是 RPC 侧「把文件内容送进对话」的正规通道。

**ISSUE-026 查证结论（2026-09-20，依据 pi 官方文档 + 本地 0.85.1 实测）**：

- **pi 没有「工作区」抽象**，等价物是**工作目录（cwd）**——会话按 working directory
  分组存储在 `~/.pi/agent/sessions/`；没有任何 RPC 命令能设 cwd。
  所以「新建/选择/导入文件夹作为工作区」= 换 cwd 重启引擎。
- **导入文件**：CLI 支持 `@file`（`pi @a.md @b.ts "..."`，可多个）；RPC 的 `prompt`
  **只支持 `images`（base64）**，没有通用 file attachment 字段。
  pi 的设计是「agent 有 read/bash 工具、自己读工作目录」——所以文件导入是
  **工作目录的副产品**，不是"上传"。
- **发现的真实缺陷**：PiPocket 的 cwd 写死成 App 私有目录（`_cwd = support.path`），
  引擎页「工作目录」卡片是硬编码假 UI，「信任该项目」开关不落盘不传参；
  且 `--mode rpc` 属非交互模式，`defaultProjectTrust=ask` 的实际行为是**忽略项目级资源**。

**关于「外部阻塞一个 API key」的修正（ISSUE-024）**：用户实际已有可用 key，卡点不在 key，
而在**供应商目录缺项** —— App 里没有 `moonshotai` / `moonshotai-cn`，用户面对的唯一 Kimi
选项 `kimi-coding` 是会员订阅专用端点（只认 OAuth Bearer），开放平台 key 必然 401。
已补入两家并给 `kimi-coding` 加警示。用户换供应商后无需重新申请 key。

ISSUE-012 的 fork/compact/steer 与 ISSUE-013 的 steering/followUp RPC 共 6 个验收项，
在用户换到 `moonshotai-cn` 恢复对话后即可一并执行。
（**2026-09-28 注**：这 6 项已由 phase-64（小米平板）与 phase-76/81（OPPO 手机）分批完成，
不再待「moonshotai-cn 恢复对话」；ISSUE-024 自身的真 key 回归 = **已修 PASS**（phase-84 平板真机 v1.1.6/118，
设备凭证为 `opencode-go`；历史上是否曾有 `moonshotai-cn` 无记录）——原「**状态不明**」已于 2026-10-10 按五档口径归位，见 `issues/INDEX.md:46`。）

未编号的收尾项（非阻塞）：`docs/install.md` 旧版与 `docs/install2.md` 占位清理**已完成**
（phase-17）。`releases/*.apk` 已随每个 phase 重打（最新 **v1.1.5 / 117**，phase-81 手机端交付）。

## 批次4 候选（2026-09-21 移动应用工程评审产出，**已拍板（D1=D5，2026-10-06）：D1–D5 全部已办；D7 无障碍降级可选、D16 四项明令不做**，尚未写规格）

评审全文：`docs/app-improvement-plan-2026-09-21.md`（基线 git `78eec28`）。
原则：**先让 App 可信（不死），再让工程可测（能改），最后补功能与观感。**

批次 A「可信」（P0）—— **已完成（phase-29/30/31，真机验证见 docs/progress.md）**：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-030 | 引擎生命周期止血：返回键改 `moveTaskToBack` + 前台 Service 与引擎真实状态绑定（关掉 ISSUE-027） | 无 ✅ **真机 PASS** |
| ISSUE-031 | 引擎自愈与回前台对账：`WidgetsBindingObserver` + 崩溃指数退避重启 + `resumed` 时 `get_state` | 030 ✅ **大部分 PASS**；**kill 模拟已于 2026-09-28 phase-84 真机补齐 PASS**（私有 debug 验证包 `.tbverify` + `run-as kill -9`：`已自愈 1/2/3 次` 后放弃、手动停止后不重启；`_scratch/tb81/evidence3/TASK8_REPORT.md` §1） |
| ISSUE-032 | 引擎资产版本号机制：marker 写 JSON（assetVersion/piVersion）+ `needsUpdate` 状态 + 一键重装 | 无 ✅ **真机 PASS（含旧 marker 升级路径）**；**marker=1 精确变体已于 2026-09-28 phase-84 补齐 PASS**（debug 包 `run-as` 改 marker → 冷启动出条 `引擎资产已过期…` + 按钮变 `重装引擎资产`，已还原；`_scratch/tb81/evidence3/TASK8_REPORT.md` §2） |

批次 B「底座 + 观感」（P1）—— **已完成（phase-32/33/34，真机验证见 docs/progress.md）**：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-033 | 纯逻辑抽出（ChatReducer/key_parse/workspace_paths）+ 收编 verify 脚本成正式测试 + 一键脚本 | 无 ✅ **75 断言全绿** |
| ISSUE-034 | 引擎日志落盘 + 诊断导出（key 脱敏） | **判定：已修 PASS（口径）+ 已拍板（2026-09-29 phase-86）** —— 033 ✅ **真机 PASS（泄漏扫描 0）**；⚠️ **但「错误行落盘」这一验收项实测未达成（2026-09-28 phase-84，F4）**：失败后诊断包的引擎日志段只有 `引擎启动/退出`，没有本次失败行（`_scratch/tb81/evidence2/T6_diagnostics_after_fail.txt` L8/L127）⇒ 口径待拍板（`ISSUE-073` 第一部分）；**手机侧 phase-83 同结论**：离线两次真实失败（聊天 + 自检）在诊断包内**无任何错误行**（8 类错误串 0 命中，日志末条仍是启动行），同包 key 脱敏 PASS（65 个长 token 全为 UUID）⇒ 与平板 F4 完全一致，口径同待拍板（`ISSUE-073` 第一部分） |
| ISSUE-035 | 应用名/自适应图标/闪屏/通知图标 | 无 ✅ **真机 PASS** |
| ISSUE-036 | edge-to-edge 底部 inset + 删死代码 + 收紧 lint | 033 ✅ **真机 PASS**；**2026-09-29 phase-85 手机侧接管复核再次 PASS**：横屏 `cur=3168x1440`、`mInputShown=true`/`mImeWindowVis=3`、IME `frame=[0,160][3168,1440]` ⇒ 不透明键盘顶边 **y=577**，EditText `[624,369][2928,529]`（底边 529 = 577−48，未被遮挡），无游离白/黑条（`_scratch/ph-takeover/REPORT.md` §5、`raw-windows-ime.txt`）。**附带现象另计**：横屏 rail 被 IME 覆盖 → `ISSUE-069`（待拍板） |

批次 C「功能缺口」（P1/P2）—— **已完成（phase-35，真机验证见 docs/progress.md）**：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-028 | 文件插入（＋/SAF/闸口/文本内联+图片 base64/PDF 拒绝） | 无 ✅ **真机端到端 PASS** |
| ISSUE-037 | 复制最后回复（菜单）+ 语义化 | 无 ✅ **真机 PASS** |
| ISSUE-038 | 长会话渲染优化（脏标记缓存 + ObjectKey） | 037 ✅ |
| ISSUE-039 | 一键连通性自检（花一次最小调用，用户已同意） | 无 ✅ **真机 PASS（0.9s 回复 OK）** |

剩余小项（二期 **已完成**，phase-36，真机验证见 docs/progress.md）：会话搜索（ISSUE-040 ✅）、
重启策略纯函数化（ISSUE-041 ✅，兜底 ISSUE-031）。已关闭：**图片附件的模型描述实测——平板 phase-78 关闭（PASS）、
手机 phase-82 PASS（含 phase-83 D5 附件 chip 旋转变体 PASS）**；另关闭：**手机工作区 `/sdcard/Documents`（phase-83 D1 PASS，
模型 bash `pwd` 实证）**。仍开放：SAF 单目录授权（ISSUE-029 阶段 3，已降级可选）、
无障碍全面覆盖。

手机适配（2026-09-22 用户报「OPPO 上按钮错位」，**已完成**，phase-42）：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-042 | 手机窄屏自适应：<700dp 底部 NavigationBar + 各页行改 Wrap（ui-spec §1 落地） | 无 ✅ **OPPO 360dp 四页真机 PASS** |
| ISSUE-043 | 聊天列表「拖不动」：自动跟随与拖动抢滚动（贴底判定 + `_selfScrolling` + 纯函数测试） | 无 ✅ **OPPO 真机 PASS（拖跟手/流式贴底）** |
| ISSUE-044 | 内置 bash 全废（`libiconv.so` 错命名）+ 工具卡实时输出从不上屏（两个 bug 互相掩盖） | 无 ✅ **OPPO 真机 E2E PASS（工具卡显示真实输出）** |
| ISSUE-045 | 平板验收发现：引擎运行中仍显示两处过期文案（WorkspaceCard 未订阅 status / _installMsg 常驻） | 无 ✅ **平板真机双向 PASS（启动翻文案/停止恢复）** |
| ISSUE-046 | 删除冗余测试文件（clipboard_key_test 与 key_parse 重复/widget_test 本机跑不起来） | 无 ✅ **用例收编后 22 断言全绿，runner 退出码 0** |
| ISSUE-047 | `pi install` 的 git 系列来源全灭（沙盒无 git，`spawn git EACCES`）+ UI 文案误导出路待定 | 无 ✅ **真机三次实测 + 事后 list 干净；收尾：B 落地 / archify 走 skill 路径装成（ISSUE-049）** |
| ISSUE-048 | 沙盒补 git（方案 A：jniLibs 二进制 + 依赖闭包 + env 接线）| 无 ❌ **NO-GO 全量回滚**（真二进制进不了 jniLibs 确切名；私有目录 wrapper 被 SELinux 拒 exec） |
| ISSUE-049 | archify skill 真机安装实测 PASS（skills 路径机制）+ 发现「bash 环境无 node」gap | 无 ✅ **真机加载 + 官方 showcase 9/9 校验** |

O3 长时间稳定性首轮实测（2026-09-23，**已完成**，phase-49）：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-050 | 后台保活加固（O3 实测抓到 ColorOS 切后台 26 秒 `o-stop` 杀进程，前台 Service 无效）：电池白名单卡 + `START_STICKY` + `engine_active` 自动恢复 | 无 ✅ **OPPO 真机：加白后后台存活 ≈30min（对照 26 秒被杀）；force-stop 后重开 App 自动恢复引擎 PASS**。分场景长测用户拍板跳过 |

设备端安卓开发（2026-09-23/24 用户拍板走 Termux 路线，**已实现并真机验证**，phase-50）：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-051 | PiPocket ↔ Termux 桥：AI 在设备上建/构建/安装 Java App（广播接收器替代 `am` CLI + FileProvider 安装桥 + Termux 构建脚本 + android-dev skill） | 无 ✅ **端到端真机 PASS**（AI 写的 App 构建→安装→运行，`Hello AI from PiPocket`）；限制：仅 Java+框架 API、无 Gradle/Kotlin、Termux 需保持运行 |
| ISSUE-052 | 设备端 Kotlin 支持（档 1）：kotlinc 安装 + API36 android.jar + core-lambda-stubs + 构建脚本/skill/模板升级 | 无 ✅ **真机 PASS（Kotlin/Java 双回归 + 装机运行）**；桥路径（PiPocket 触发）待用户验收 |
| ISSUE-053 | 设备端 Gradle/AGP 探针（档 3）：gradle 9.7.1 + 伪 SDK（API36 jar + Termux build-tools + aapt2 override）+ AGP 9.1.0 + androidx + 内置 Kotlin | 无 ✅ **探针全链路 PASS（构建 + 装机运行）**；未做 Compose/NDK/多模块 |
| ISSUE-054 | 设备端 Gradle 产品化：`setup-gradle-sdk.sh` 一键组装伪 SDK + `gradle-build.sh`（/sdcard 暂存构建 + 回环自检 exit 4）+ `template-gradle` + skill/文档 | 无 ✅ **真机 PASS（setup --force 重建 + 模板工程 BUILD SUCCESSFUL 22s + 桥路径 GradleDemo 装机运行）**；Gradle 需 VPN 放行回环 |
| ISSUE-055 | 设备端 Jetpack Compose 探针：AGP 内置 Kotlin 2.2.10 + compose 插件 2.2.10 + Compose UI 1.11.4 + material3 1.4.0 | 无 ✅ **探针全链路 PASS（构建 1m1s + 装机渲染）**；产品化（template-compose）待拍板 |

引擎版本与扩展能力（2026-09-24 核查桌面 pi 0.87.1 vs 内嵌 0.85.1 后新增）：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-056 | 扩展钩子上屏：RPC `extension_ui` 桥 + 扩展加载可见性 + `/` 命令转发（协议 0.85.1 就有，App 侧零实现；扩展发现默认开着） | 无硬阻塞（前置的引擎资产 0.85.1→0.87.1 已随 phase-56 落地）✅ **phase-59/61/62 主体 + phase-79 尾项补验**：对话框链/加载可见性/命令转发/信任弹窗/禁用开关全通；phase-79 用新夹具 `fixtures/uidemo2.ts` 补验 notify 三色、set_editor_text、**取消路径**、**跨 Tab 可达（确定性）**、停引擎清空落点，并**修掉 v2 重写丢失的 `setTitle/setStatus/setWidget` 上屏回显**（v1.1.0~v1.1.2 实际不上屏，issue 正文曾误记「上屏成立」；文件见 `ISSUE-065.md`）。余项：「未答完时停引擎」相关的真机不可达（单测兜底）。（**「值导入包别名 shim」已于 2026-09-28 更正为已完成**——随 phase-61 assetVersion 5 进资产，见 `ISSUE-056.md:213-216` 与 commit `cbfe9d8`。）**三钩子真机触发已于 2026-09-28 phase-84 补齐 PASS**：真实 assistant 回合（1 次调用，`OK` 8.4s）后诊断包原文 `hooksdemo: 注册=OK（三个钩子全部注册成功） \| 已触发=[context_with_system, turn_end, agent_before_settle]` ⇒ **`context_with_system` / `turn_end` / `agent_before_settle` 三者全部真机命中**（对照 21:45 零 token 那轮为 `已触发=[（无）]`）。详见 `ISSUE-056.md`、`_scratch/tb81/evidence3/TASK12_REPORT.md` |
| ISSUE-057 | 聊天复制补全：用户气泡 `Text`→`SelectableText`、fork 长按迁尾部图标、复制全文对齐助手侧 ISSUE-037 | 无 ✅ 改动仅 `chat_page.dart` 用户气泡段；建议与引擎资产升级同轮 APK 验收 |
| ISSUE-058 | phase-61 尾巴三件：信任弹窗错过一次（挂载补查）/ 运行态资产过期提示条 / mindmap 超宽自动 fit-content（布局拆成纯 Dart 可单测） | 无 ✅ **平板真机 PASS**（v1.0.2：/vi-check + 六连 + 发现开关 + mindmap 自适应 + D15 干净环境弹窗）；修 2 待下次资产升级露出；补查分支无 UI 可观测差异（根因假设已修正，见 issue 真机结果）。⚠️ **修 2（运行态资产过期提示条）的历史构造记录：phase-84 debug 验证包构造未复现**（后续：**已修**，phase-86 / v1.1.10；判定：**已修 PASS（代码级 + 契约测试）**——release 无法构造故判据降级为 `asset_staleness_test` 21 断言）：引擎运行中改 marker 后回前台对账不出条（hits=0），根因 = `assetsNeedsUpdate` 只在初始化算一次 + 冷启动过期时引擎起不来 ⇒ `ISSUE-073` 第二部分 |
| ISSUE-059 | phase-63（渲染层）尾巴：mindmap 纵向被裁 + 适配后仍可拖出边界 + 引擎卡模型文案硬编码 + 扩展卡状态回显跨重启残留 | 无 ✅ **4 条全闭环，平板 v1.0.4/v1.0.5 真机 PASS**（phase-63/65） |
| ISSUE-060 | compact 效果不可观测：回执缺 tokens 差值 + 上下文占比不降 + "上下文 X%"整段消失 | 无 ✅ **phase-74 收益实证**：健康 provider 下 21.6k 会话 compact 成功（~15s），上下文 **8%→1%**（≈ −87%）且会话可继续；回执/占位/超时修复真机生效。此前"无效"结论系 provider stall + `keepRecentTokens` 默认 20k 叠加的假象。详见 `ISSUE-060.md` |
| ISSUE-061 | compact 大会话 >10 分钟无响应：**provider 侧摘要请求 stall**（pi 流程本地 mock 697ms 无挂点；每次尝试等 `httpIdleTimeoutMs=300s`、重试 3 次 → 最坏 ≈20min 才报错）；App 已修 `success` 判定 | 无 ✅ **2026-09-29 phase-86：Phase-4 诊断面已实现 + 真机 PASS；stall 定性不变（仍「不可判定」）**：用户批准并实现 compact 请求/响应帧 + pi 侧 `compaction*` 帧（**默认关**；`engine_log.dart:127-138`、`engine_service.dart:268/448/535-547/557-562/596-601`），诊断版只在私有副本 `tb86-diag` 强制开、同 versionCode 122 覆盖装平板（**改动不进仓库**，事后装回正式版）→ 1% 小会话一次真实 compact 落盘 4 行（`[diag →] type=compact` / `← compaction_start` / `← compaction_end` / `← response elapsedMs=10`）⇒ 出帧/入帧可区分且带端到端时间差；**⚠️ 但 >20k tokens 大会话的 stall 复现未做 ⇒ stall / 跨供应商对照仍「不可判定」，不得写成「已解决」**（`ISSUE-061.md` 末节）。**历史（保留）** ⚠️ **结论有反复（以最新为准）**：phase-74 平板复测「未复现」（opencode-go 三模型 compact 全通 8–15s）→ 但 **phase-77 在 v1.1.2 平板上复现**（11 条 / 5% 小会话，`压缩中…` 正常且已计费 $0.03→$0.04，**结果回执 6 分钟未到**）→ 故不再判为「provider 当时性异常」。Phase 4 诊断版仍不需要（stall 无法按需复制）。跨供应商（deepseek 官方）仍缺 key；**手机侧 compact 已实测（phase-83 D3）**：`opencode-go/deepseek-v4.1-flash` **12m46s 无回执**（`$0.11→$0.14`），且 B9 跨供应商对照 **`deepseek 官方 · deepseek-v4-pro` 6m50s 无回执**（`$0.11→$0.28`）⇒ **两个供应商都 stall 且都先扣费**（平板 phase-84 同类对照因 App 主动短路**不可判定**，手机侧这条**有效**）⇒ **否证「stall 在 provider/网关侧」的单因定性**，指向 App/引擎侧 compact 链路；⚠️ 只证「6–13 分钟内**无回执**」，未证最终是否完成/失败。**phase-84 平板侧**：deepseek 官方通道对照（超时临时降 30s）因 App **主动短路**（`会话太小，无需压缩（未调用模型）`）**未构成有效对照 ⇒ 不可判定**，超时已还原；**task-16 / task-20 两轮大会话重测**：压缩在 **3–5 秒内被客户端中止（abort）共 3 次**（hero `已中止` / `原始错误：Request was aborted` 或 `terminated`），**既非 stall 也非成功**；`logcat` 602 行与诊断包 152 行**均无该次 abort 的痕迹** ⇒ **跨供应商对照维持「不可判定」**（**不得**写成「stall 已解决」）；进一步定性需 Phase-4 诊断版 APK（phase-74 已撤销）**未获批准，挂起**（**2026-10-10 补（A3）：已批准并拿到端到端时间差** —— 30.6k 会话两次真实压缩 7.2s / 4.5s、未复现 stall；v1.2.36 补了压缩期间停止键；**stall 触发条件仍判定：不可判定**）。详见 `ISSUE-061.md`、`ISSUE-071` 附节、`_scratch/tb81/evidence5/TASK16_REPORT.md`、`K3_RETRY_AND_BC_REPORT.md`、`_scratch/ph3_report.md` §①D3/B9 |
| ISSUE-062 | 设置页数值行保存不生效（`_editInt` → `setNested`；真机 4 次复现未写盘，下拉框 `setValue` 对照正常） | 无 ✅ **phase-71 离线定位+加固 → phase-73 真机复验 PASS**：keepRecentTokens/reserveTokens 两行改值→行刷新→诊断包 settings.json 写入→重启引擎键值保留（PiPoC v1.1.0）。详见 `ISSUE-062.md` |
| ISSUE-063 | 手机端 v2 五连修：顶栏长模型名挤压（用户报）/ 统计条自检未按规格隐藏 / 设置值行标签值碰撞 / **流式 steer 入口丢失（功能性回归）** / 设置页跨 Tab 偏好陈旧 | 无 ✅ **phase-76 手机真机 PASS**（PiPoC/PiPoG v1.1.1：竖/横屏无重叠 + steer 弹窗投递 + 附件/长按菜单 E2E 补齐）。**平板四栏已在 phase-77 连机抽查 PASS**（见 ISSUE-064）。**phase-81 手机复验**：顶栏 M1 再用 43 字符模型名 PASS。⚠️ **遗留 D8 已更正**：原记「`kimi-k2.6` 不在 `get_available_models`、无法从 picker 切回」**是可见性假象**（phase-81 真机：32 项全 `opencode-go/*`，kimi-k2.6 第 13 行，picker 单屏 7 行；本轮已实际选中切回）。详见 `ISSUE-063.md` |
| ISSUE-064 | 平板/宽屏（四栏 ≥1101dp）专有缺陷：rail 版本号陈旧 / 聊天「更多」菜单按整窗定位压住引擎面板 / 旋转丢 ChatPage 状态 / 面板按钮长回执 overflow / 自检失败仍记「上次自检 ✓」/ 面板长路径静默裁切 / 装包对话框仍列已死的 `npm:` | 无 ✅ **phase-77 全部修复并真机复验**（Xiaomi 25053RP5CC v1.1.2 双 flavor：四栏 + 竖屏逐页无裁切，旋转保状态、菜单贴按钮、rail `v1.1.2`）。**phase-81 手机 360dp 复验**：可命中的 T2 菜单锚点 / T5 旋转保留输入 / T1 按钮 overflow（+C1 文案）逐条 PASS，不可命中的 wide 专有项不经手机验证；同族新缺陷 **ISSUE-067**（旋转丢引擎页回执，手机档稳定复现，v1.1.5 已修）。未修留档：T6 重复 ViewModel、T4/T9 规格偏差（<48dp 触控目标）。详见 `ISSUE-064.md` |
| ISSUE-065 | 扩展 `setTitle/setStatus/setWidget` 上屏丢失（phase-72~74 的 v2 重写回归，v1.1.0~v1.1.2 实际不上屏而文档记「上屏成立」） | 无 ✅ **phase-79 修复（v1.1.3 平板）/ phase-81 手机复验 PASS（手机实拍为横屏 792dp）**（`/uidemo2` 零 token：引擎卡四行逐行命中 + `set_editor_text` + notify 三色）。**未验证**：**竖屏 360dp 同卡未单独实拍**（省略号字面触发，夹具文案太短）、手机侧清除语义与停引擎清空落点（只有平板证据）。文件此前缺失（代码有 4 处注释引用），phase-81 补记。详见 `ISSUE-065.md` |
| ISSUE-066 | 装包后 `packages` 计数不刷新（A4）+ 装包目标不回显（O10） | 无 ✅ **phase-80 修复（v1.1.4 平板）/ phase-81 手机 360dp 复验 PASS**：目标 `./probe/pipocket-pkg-probe`，确认后 ≤2s 行变 1 项且全程不离开设置页；`pi remove` 回 0 项；确认框 target 与输入逐字符相等、可取消。**未验证**：手机侧未做「helper 无 `npm:@foo/bar`」逐字断言。注：`pi remove <裸包名>` 报 `No matching package` 属 pi 路径键语义，非 App 缺陷（移除框 hint 口径不一致已记残余）。文件此前缺失（代码有 3 处注释引用），phase-81 补记。详见 `ISSUE-066.md` |
| ISSUE-067 | 手机端旋转后引擎页「上次自检」回执丢失且转回不恢复（`ValueNotifier` 同值不通知 + 新 VM 未同步） | 无 ✅ **phase-81 手机真机复现并修复（v1.1.5/117）**：4 行最小改动补 `_onReceipt()`，竖→横→竖三档复验 `回执可见=True`。属 ISSUE-064「跨密度重建丢状态」同族。**phase-84 平板侧已复验 + 判别面重定位**：平板 `tablet`↔`wide` 是同构 `Row`（`main.dart:157-172`）⇒ `_EnginePageState` **不重建**，故「三档回执都在」属**平凡通过**；平板旋转里唯一新建的引擎 VM 是 wide 右列 `EnginePane`（`ui/engine_page.dart:980-981`），其回执在（`_scratch/tb81/evidence/r6_chat_wide_v115.xml` 面板区 x≥2498）⇒ 补丁在平板确实生效（代码级证明 `_scratch/tb81/static/static-issue067.md`）。**未验证**：手机侧失败态覆盖路径未复测（读侧反向覆盖另立 `ISSUE-070`）。详见 `ISSUE-067.md` |
| ISSUE-068 | 默认模型 `opencode-go/kimi-k2.6` 被 **opencode-go 网关**下架 → 手机空会话首条消息 410 失败（内置默认值过期；替代模型在 picker 第 3 屏；同 id 在 moonshotai-cn 正常） | 无（发现类）✅ **已修 PASS（根因随 ISSUE-079 换代消除；2026-10-10 v1.2.7 / 196 真机收尾）** —— 原「🆕 **未修**」为历史：phase-82 真机原文 `410: {"type":"ModelDeprecated","message":"Model kimi-k2.6 has been deprecated. Use kimi-k2.7-code instead."}`（$0.00 不计费）。**最终归因**：`kimi-k2.6` 在 opencode-go 网关 410、**同 id 在 `moonshotai-cn` 正常回 `OK`**（phase-83 B10，无 401/410）⇒ **网关侧下架，不是模型被弃用**；真因 = 随包资产（assetVersion 5 / pi 0.87.1）内置默认表过期（`dist/core/model-resolver.js:10,40`），而资产目录 30 项**含 `kimi-k2.7-code`**（手机 picker 第 3 屏可见可选 ⇒ 零 token 自救）。候选处置见 `ISSUE-068.md` §7 |
| ISSUE-069 | 手机横屏键盘弹起时左 rail 下半部（会话/聊天/设置）被 IME 覆盖 | 无 ✅ **用户拍板「算缺陷、要修」→ 已修 + 真机 PASS（2026-09-29 phase-86，手机观测版本 v1.1.9/121）**：`PiRail` 消费 `MediaQuery.viewInsetsOf(context).bottom` 切「紧凑轨道」（`ui/nav.dart:101`，均分未被键盘覆盖的高度 `:124-150`，纯判据 `piRailCompactForIme` `:71-76`）；键盘态（IME 顶边 577px）四项 bounds 引擎 `[232,164][312,260]` / 会话 `[232,268][312,365]` / 聊天 `[232,373][312,469]` / 设置 `[232,477][312,573]` ⇒ **四项 ∩ IME 全为 0px** 且与实现者预测**逐像素一致**；**点击穿透 PASS**（键盘态点「设置」`(272,525)` 真的切页）；无键盘横屏四项 bounds 与修复前基线**逐字相同**；竖屏走 `PiBottomNav` 无 rail ⇒ 无回归；`logcat -d` **11,332 行**，overflow/RenderFlex/FlutterError **0 命中**；`main.dart:187` `resizeToAvoidBottomInset:false` **未动**（净改动为零）。代价（如实）：IME 态单击目标 ≈**24dp×20dp**（正常态 44dp×20dp），**低于 Material 48dp 建议值**（**C2 已拍板：接受并关闭，2026-10-10**）；无动效、键盘开合布局跳变。`[未验证]` widget 级渲染/命中测试、不同 IME 高度（极矮带时项槽 <24dp）、平板/自由窗口。**历史（保留）** ~~待拍板是否算缺陷、未定性、未修~~ ⇒ **已拍板为缺陷并修复（见本格前部：已修 + 真机 PASS）**：phase-82 横屏 792dp 实测 IME 顶边 y=577，rail 三项落其下（`引擎 [232,388][312,564]` 仍在键盘上方）；像素级复核确认覆盖。键盘态主路径是输入框，是否需可达 rail 属产品判断；phase-83 另有竖屏底部 Tab 被覆盖的顺手观察（未按判据取证）。**2026-09-29 补充（§3.1 取证要求 + §3.2 量化结果已到）**：三项量化取证已写入 `ISSUE-069.md` §3.1，`ph-runner` 的量化结果已落 `ISSUE-069.md` §3.2 / `_scratch/ph-takeover/ISSUE-069-evidence.md`（取证基线手机 v1.1.6/118）：rail 可视区 **y=160..576 = 417px/104dp**；会话/聊天/设置各重叠 **176px=44dp**、合计 **528px=132dp = 导航栈 68.0%**；键盘前后 rail bounds 不变。**仍不下结论、不给修法**。详见 `ISSUE-069.md` |
| ISSUE-070 | 失败自检被 SP 旧成功回执覆盖（F1）+ 自检回执丢弃 `原始错误：<raw>`（F2a） | 无 ✅ **平板真机复现（v1.1.5）→ 已修 → v1.1.6/118 三档复验 PASS**：断网失败 hero `自检失败：请求失败。（原始错误：Connection error.）` 竖/横/转回逐字一致，旧 `2.8s ✓` 未复现；成功态三档 `1.9s ✓`。属 ISSUE-064 T10「假 ✓」家族的**读侧镜像**（`_loadReceipt()` 无条件覆盖 + 失败不落盘）。**未验证**：手机侧失败态路径未复测；第一轮两次自检失败根因仍未知（历史 raw 永久丢失）。详见 `ISSUE-070.md` |
| ISSUE-071 | 错误映射三缺口：缺 key 大小写敏感（F2b）/ 410 下架落兜底（F2c）/ 网络类 hero 与气泡文案不一致（F2d） | 无 ✅ **代码已修 + 19/19 单测**；**真机分项**：F2d **PASS**（task-15：含 F2d 的包断网自检 hero = `网络不可达或超时 → …（原始错误：Connection error.）`，气泡未回归）；F2b **不可验证**（3 家凭证齐全，构造缺 key 需删凭证）；F2c **未命中该分支**；F2d-2 `unknown model` **真机无对应场景**（task-10 实测不报错）。附节登记 ISSUE-061 跨供应商对照**不可判定**。详见 `ISSUE-071.md` |
| ISSUE-072 | 聊天页统计条是独立 SP 读方：失败显旧 `✓`、成功后也不刷新（F3） | ✅ **已修 + 真机 PASS（phase-85，v1.1.8/120；订阅共享 `engineSelfTestReceipt` + 32 字符截断，七条判据全 PASS），v1.1.10/122 不回归** —— 原「⚠️ **未修**（登记类）」为历史段：`chat_page.dart:592-600` 只在 `initState` 读一次、不订阅共享 notifier；仅平板/宽屏可见（`:1290` 手机隐藏）。**文件 `chat_page.dart` 归手机侧会话 ⇒ 需协调写盘**。**未验证**：手机横屏是否显示、四栏下刷新时机。详见 `ISSUE-072.md` |
| ISSUE-073 | ISSUE-034「错误行落盘」实测未达成（F4）+ ISSUE-058 修 2 运行态资产过期提示条不可达（D-C） | ✅ **两项均已处置（2026-09-29 phase-86）**：**F4** —— 用户拍板**改验收口径、不改代码**（ISSUE-034 验收限定为「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」；「prompt 级错误行落盘」**另立新项并如实标注「实测未达成」**）；**D-C** —— **已修**：新增 `refreshAssetsStaleness()` **只刷** `assetsNeedsUpdate` + marker 实际版本（`engine_service.dart:95-130`），`reconcile()` 首行调用（`:412-420`）⇒ 回前台对账**重算**；不改 `assetsReady`/不写 status/不碰 `_proc`（否则引擎页 `actions()` 会把「停止引擎」整行换成「重装引擎资产」，提示条那句「停止引擎后重装」就无从执行）⇒ **「引擎运行中 + 资产过期」可共存**；提示条文案 `ui/engine_page.dart:425-432` 改为并列 marker 实际值与内嵌期望值，真机原文 `引擎资产已过期：设备已装 assetVersion 5、内嵌 assetVersion 6，停止引擎后点「重装引擎资产」，下次启动生效。`；⚠️ release 上**无法构造**「运行中 marker 变旧」（无 `run-as`）⇒ 重算为**代码级 + 源码契约测试**（`app/test/logic/asset_staleness_test.dart` **21 断言**，变异验证：删 `reconcile()` 里的调用会 FAIL）。**历史（保留）** ⚠️ **两项均未修**。F4：失败后诊断包引擎日志段只有启动/退出行（口径待拍板：改验收口径 or 扩展日志）；D-C：debug 包实测**未复现**提示条，根因 = `assetsNeedsUpdate` 只在初始化算一次 + 冷启动过期时引擎起不来 ⇒ 二者无法共存。详见 `ISSUE-073.md` |
| ISSUE-074 | 出厂默认模型 `deepseek/deepseek-v4-flash` 在官方 deepseek 目录中不存在（F5） | ✅ **已定性：无功能影响（2026-09-28 task-10 平板真机）**：设置行仍是出厂值，但新建会话 chip = `deepseek · deepseek-v4-pro`、发消息正常回复 `OK`（8.5s，无错误卡）⇒ 只剩「设置显示值 ≠ 实际生效模型」的**观感不一致**；建议改出厂 `settings.json` 默认值或设置页解析后回显，**未修** → ✅ **已修（2026-10-06 代码级，提交 `d01afaa`；真机随下一版）**：用户拍板「不设默认模型，留空」——出厂 `settings.json` 删 `defaultProvider`/`defaultModel`；老设备旧出厂对（逐字 `deepseek`/`deepseek-v4-flash`）由 `isLegacyFactoryDefault()` 一次性迁移清除（用户改过不动）；设置页空态文案「未设置 · 由引擎按可用凭证自动选择」+ 手输示例换 `deepseek-v4-pro`；`dart analyze` 0 / 逻辑测试 25/25。**未验证**：解析发生在 App 侧还是 pi 侧；「全新安装」对照。**真机已收尾（A1，v1.2.7/196）：空会话首条实跑 `A1CHECKOK`、无 410。与 ISSUE-068（`kimi-k2.6` 被供应商 410 下架）不是同一件事。** 详见 `ISSUE-074.md` |
| ISSUE-075 | 引擎运行中单击会话行**无反应且无任何提示**（静默 no-op）（F6） | ✅ **已修 + 真机 PASS（2026-09-29 phase-86，平板 Xiaomi Pad 7S Pro；**版本归属两口径**：代码注释 `sessions_page.dart:378` 写 **v1.1.9**、交付口径 **v1.1.10/122**，与 ISSUE-069 的「观测版 v1.1.9/121 / 交付版 v1.1.10/122」同型）并更正原归因**：`session_manager.dart:20-36` 新增 `_rpcSucceeded`/`_ensureRpcOk`，`:144-150` `switchSession`（同步会话文件**之前**校验 `r['success'] != true` 即抛 `RpcException`）、`:153-159` `newSession` 同口径；`sessions_page.dart:366-380` 同会话守卫改 `_toast('已是当前会话')`、成功路径补 `_toast('已切换到：<title>')`（`:381`，**刻意不跳页**）；真机：同会话点击出 toast，草稿会话下点历史会话行**真的切换成功**（切到聊天页显示 `13 条 · $0.04`）。**⚠️ 归因更正（必须读）**：原判据「点击前后 dump 字节数完全相同 ⇒ 静默 no-op」**测不到「当前会话」高亮是否移动** —— 该标记是**纯颜色高亮 + 左侧 accent 边**（`sessions_page.dart:256-283` 的 `active`），**uiautomator 的 dump 看不到颜色变化** ⇒ 原「确认缺陷」的**归因不成立**（现象为真、判据不成立），真实缺口 = **成功后既无文字反馈、也不跳转聊天页**。行为改变（失败可见化）：`renameSession` 内部 `switchSession` 失败会抛 → toast「重命名失败」（原先静默改错会话却提示成功）；`enterWorkspace` 机制 1 能感知 `success:false` → 落回机制 2 重启引擎（与 `session_manager.dart:244` 注释「机制 1 不可用时→机制 2」的既有意图一致，属修正非回归）。**同族已修（A5，v1.2.7/196）**：`forkFrom`/`cloneSession`/`exportHtml`/`set_session_name`/`renameCurrent`（+`forkPoints`）已统一走 `_ensureRpcOk`（**先校验后副作用**）；真机（停引擎）克隆/导出报「引擎未运行」（原为假成功）。原「未修同族」为历史： 仍不校验 `success`。**历史（保留）** ⚠️ **未修**（v1.1.6/118 与 v1.1.7/119 均复现）：引擎运行（`pidof pi=16866`）+ 草稿会话为当前时点历史会话行，+1/+2/+3s 三次 dump **逐字节相同**、仍停在列表、**无 snackbar**（第一轮「引擎没运行」归因已作废）。代码线索：`sessions_page.dart:368` 同会话静默 `return`；`switchSession`（`session_manager.dart:123-128`）**不校验 `r['success']`**，`rpc`（`engine_service.dart:438-440/476-488`）对 `success:false` **不抛异常** ⇒ 失败即静默 no-op。**未验证**：具体静默分支、与草稿会话的相关性、长按「继续此会话」是否同样静默。详见 `ISSUE-075.md` |
| ISSUE-076 | 手机侧：引擎页向下滚动后**无法滚回顶部**（切页签不复位，仅 force-stop 恢复） | ❌ **已证伪（2026-09-29 二轮真机定位，v1.1.8/120）**：**「回不了顶」不成立** —— 正常手势可一路回顶，回顶后 uiautomator 指纹与启动态顶部**逐字节相同**（均 9357 B，`_scratch/iss076/TT.xml`）。真实机制 = **起手点落在日志卡内部时，拖动被其内层 `SingleChildScrollView` 吃掉**（同轴嵌套滚动；`engine_page.dart:420` 页面 `ListView` + `:810-816` 内层滚动区），叠加原记录 10 次尝试中 **9 次方向就是错的**（`input swipe` 的 y 递减 = 手指上滑 = 继续下翻，页面当时已到底 ⇒ 无变化属预期）；唯一方向正确的 U4（`720,700→2500`）起点实测落在内层滚动区 `[148,596]–[1292,1044]` **之内**（原记"在日志面板之上"有误）。A/B 对照（同方向只改起点）：A 起点在内层 ⇒ 外层**零位移**且**内层日志行改变**；B 起点在工作区卡 ⇒ 页面**上滚 1513px**，再两次上滑到顶。切页签"不复位"＝ `IndexedStack` 保活（`TAB1` ≡ `TAB2`，均 12233 B），**设计如此非缺陷**。**本 issue 不需要代码修复**（`Change Necessity: no-change`）；按原结论去改（加 `ScrollController`/改 `physics`/`ensureVisible`）属改错地方。**残余 UX 摩擦已按用户拍板归档、不单独立项**：底部态日志卡占视口 `848/2712px ≈ 31%`，起手点落在其上时只能滚日志（与 ISSUE-043 同族）。**展开态（400dp）覆盖率已实测**（手机 1520/2712px = 56.0%）；**平板同型性已设备级量化（2026-09-29 phase-86，v1.1.10/122）**：平板竖屏死区 **9.0%**（内层/视口；整卡口径 17.8%）、横屏 `wide` 引擎页 **13.6%**、展开态 **30.5%**，且**页面可正常回顶**（到顶 dump 与启动态 sha256 相同）；`wide` 右列 `EnginePane` 无嵌套滚动面（代码级：`_EnginePaneState` 内仅 `ListView`）。**已补测（A10，v1.2.13/202）**：横屏展开态死区两口径（可见 21.1% / 内容 47.2%）；「内层滚动」同帧证据见 v1.2.36 补证（`_scratch/a10-landscape-2026-10-10/pw10-inner-scroll.md`）。详见 `ISSUE-076.md`（二轮定位节 + 「平板设备级量化」）、`_scratch/iss076/REPORT.md`、`_scratch/tb86/probe076/ISSUE-076-tablet-quant.md` |
| ISSUE-077 | 手机侧：App 重启后**引擎未自动拉起** → **已定性：非缺陷（预期行为）** | ✅ **非缺陷**（2026-09-29 task-30 D2 对照实验更正 task-28 的说法）：**自动拉起跟随 force-stop 之前的引擎状态** —— **Case A（kill 前运行中）2/2 自动拉起**（02:53:28 `pidof pi=24882` → 冷启动后 02:54:01 `25499`；02:54:05 `25499` → 02:54:38 `25765`）；**Case B（先点「停止引擎」再 force-stop）2/2 保持停止**。task-28 那次 force-stop 前引擎本来就是停止的（02:03 基线 `pidof pi` 空）⇒ 属 Case B、符合预期，**与 phase-81 手机 2/2 成功不矛盾**。**次要发现（文案，未修、未单立 issue）**：`engine_active 标记 存在 · 重开自动拉起` 是**静态文案**，引擎已停止时也照写（`D2-B1-stopped.xml`）⇒ **不能当拉起判据**。✅ **已设备级取证（B5/B6，2026-10-10 v1.2.23；debug+release 签名试验包 + `run-as`）**：marker 启动写 / 用户停止删 / 重启重写；`kill -9` ⇒ +8s 自愈 pid、卡面自愈计数 0→1、marker 保留。详见 `ISSUE-077.md` |
| ISSUE-078 | O8 / 内置 npm 接入：`npm:` 来源从 `spawn npm ENOENT` 到真机可用（新建，2026-09-29 phase-86） | 无 ✅ **已实现 + 真机端到端 PASS（2026-09-29 phase-86，v1.1.10/122 平板 Xiaomi Pad 7S Pro）**：资产 `app/assets/engine/npm.tgz` **3,389,735 B** sha256 `D596315B33430B6DE56243F4F19AC3C8DD4C285C508B465A16A49ACAA303BC1E`（来源 `D:\Programs\nodejs\node_modules\npm` = **npm 11.19.0** 整棵目录含自带 `node_modules`，**全程离线未触网**；解压实测 **1,948 文件 / 13,208,036 B**，tgz 顶层唯一目录 `npm/`，入口 `npm/bin/npm-cli.js`）⇒ `engine_manifest.json` **`assetVersion` 5 → 6**（`piVersion` 保持 0.87.1；`pubspec.yaml:63` 已目录通配**未改**）；设备内嵌 `jniLibs/arm64-v8a/libnode.so` = **v26.4.0** 满足 npm `engines.node = ^20.17.0 \|\| >=22.9.0`。代码：`engine_setup.dart:51`（`_npmTgzAsset`）/`:77-78`（`npmCli()`）/`:208-227`（`extractNpm`：目标 `<support>/npm/`、幂等判据 `bin/npm-cli.js`、同款 `rel.skip(1)`）/`:164`+`:190-198`（挂进 `extractPi` 两分支）；`engine_service.dart:491-517`（`_injectNpmCommand`，**只在入口存在时才写** `npmCommand = [<nativeLibraryDir>/libnode.so, <support>/npm/bin/npm-cli.js]`、尊重用户自定义值）/`:263`（与 `_injectShellPath` 同一时机）。真机：诊断包 `settings.json` 逐字出现该 `npmCommand`（该注入只在入口存在时发生 ⇒ **同时证明 `extractNpm` 真机成功**）；`pi install npm:is-number` → packages **0 → 1 项**、`pi list` 原文有 `npm:is-number` + 落盘路径（退出码 0）；`pi remove npm:is-number` → `removed 1 package, and audited 4 packages in 495ms` / `found 0 vulnerabilities` → packages 回 **0 项**（退出码 0，耗时 1s；audit 真跑 = npm 完整可用）；反例 `pi remove is-number`（裸包名）→ `[stderr] No matching package found for is-number`（退出码 1）。**降级**：npm 解压失败**不得连累 pi 安装**（降级做在 **`extractNpm` 方法体内**、所有调用点自动继承，`engine_setup.dart:216`；2026-09-29 phase-86 修正）⇒ 不注入 ⇒ 退回 **`spawn npm ENOENT`**（即 O8 之前行为）；`**已修正**：首版只包全量分支、marker 命中分支 `:164` 曾漏包 ⇒ 已移入方法体（结构性修复）。⚠️ **修正发生在 v1.1.10 构建之后** ⇒ 交付的 v1.1.10 APK 内仍是旧写法（该路径在包内 `npm.tgz` 存在时**不可达**），**已随 v1.1.11+ 交付**（`engine_setup.dart:211-242`；F-020 已兑现，见 `releases/RECON-v1.1.10.md`）。**体积**：APK 70,357,349 B（v1.1.8）→ **73,747,214 B**（v1.1.10，**+3,389,865 B**），设备落盘 **+13.21 MB**（可选瘦身删 npm 包内 `docs/`+`man/` 省 **548,388 B / -16.2%**，**未实施**）。`[未验证]` npm 落盘后权限/可写性、修正后的降级路径（需「漏打 npm.tgz 的包」才能构造）、`git:`/`https:`/`ssh:` 仍不可用（ISSUE-047/048 不变）、手机档未复测。口径：`docs/acceptance.md` §6 的 **O8 行**已由该文件 owner 于同日更新为「✅ 已实现并真机 PASS（2026-09-29 phase-86，v1.1.10/122），见 `ISSUE-078`」（现位于 `docs/acceptance.md:211`；**本轮非由本次写盘改动**） |
| ISSUE-079 | 阶段 1：**pi 引擎资产换代 0.87.1 → 1.0.4**（assetVersion 6 → 7）（新建，2026-10-06 用户拍板「阶段 1 立项，直接上 1.0.4」） | ✅ **已落地 + 真机验证（v1.1.12/124，assetVersion 6→7）** —— 原「🆕 已立项，未开工」为历史。目标 = 1.0.4（2026-10-05 changelog 最新；本机 1.0.3 功能书为对照物）。研究依据 = 根 `RESEARCH.md` §6 R11~R16：① 两版 RPC 命令集**逐名相同 33=33**（`chunk-OJP47DM6.js` vs `chunk-BFNE7BHG.js` 实测）⇒ 不改命令名，只适配 `disposition` 等字段语义；② 0.99.0 起增量 = codemode / tool_search / MCP / 工具暴露五级 / 虚拟模型 / 分类器 / 图像生成（详见 R13）；③ `quickjs-wasi` 为纯 WASM（无 `node:wasi` 依赖）⇒ **推断**无新增原生编译门槛（U9 待探针）；④ 必留新依赖清单见 R14。执行 = 取 1.0.4 全依赖树 → 沿用 ISSUE-018 裁剪 → `pi.tgz`（顶层 `pi-apk/`） → `engine_manifest.json` bump 7 → 本地探针（含 codemode） → 双机真机闸门（对话/工具/图片/compact/七项会话操作回归） → 重打双 flavor APK 覆盖 `releases/`。**无外部阻塞**（前提：联网取 1.0.4 + 双机在线）。**前置链**：本项是 ISSUE-080 及阶段 2 全部项的**硬前置** |
| ISSUE-080 | 阶段 2 第 1 项：**MCP 管理 UI**（服务器 CRUD + 启停 + 暴露 + 登录）（新建，2026-10-06 用户拍板「MCP UI 排第一」） | ✅ **已落地（v1.1.12 首版；v1.2.1 暴露面；v1.2.8 进程级启停；v1.2.36 stdio/OAuth UI 补验）** —— 原「🆕 已立项，未开工」为历史。**硬前置：ISSUE-079**（MCP 是 0.99.0+ 内置 `builtin:mcp`；内嵌 0.87.1 无 `mcp.json`，本项在换代前不可能开工）。范围 = `mcp.json` 读写**归口 SettingsManager**（架构纪律 §5.1）+ 设置页服务器管理分区（stdio/http 表单、enabled 启停、exposure/toolExposure 编辑）+ OAuth 登录 URL 透出（复制/拉浏览器）+ `mcp__<server>__<tool>` 工具卡衔接核查。**关键约束（实测）**：33 个 RPC 命令**无任何 MCP 命令** ⇒ 管理面只能走「写 `mcp.json`（配置面）+ `runCli('pi mcp …')`（命令面，无需会话）」两条通道；配置变更**重启引擎生效**（UI 须明示）。待拍板子项：OAuth 首版范围 / 项目级覆盖是否首版做 / `pi mcp` CLI 是否作兜底通道 |

| ISSUE-081 | F1：**codemode / tool_search 启用**（pi 1.0.4 内置扩展落地）（新建，2026-10-09 用户选定，根 TODO §7 F1） | 🟢 **已立项；U9 探针 PASS**（后续：✅ 已落地 + 真机验证 —— v1.2.0 内置工具开关、v1.2.17 批次 C 端到端 `CODEOK`）（真机 `libnode` v26.4.0：wasm 编译 41ms / 沙箱 VM 317ms / 工具桥 139ms；证据 `_scratch/u9-probe-2026-10-09/`）。范围 = 工具开关从硬编码 8 项扩到含 `codemode`（`settings_manager.dart:184-210` 会整体重写 `defaultTools`，需改）+ 设置页开关（明示「重启引擎生效」）+ 工具卡脚本/输出渲染 + 失败态可见 + 逻辑测试。**关键约束（回源实测）**：激活开关 = `settings.json` 的 `defaultTools` 加 `"codemode"`（`dist/extensions/codemode/index.js:5-7`；未传 `--tools` 时 `initialActiveToolNames = getDefaultTools() ?? DEFAULT_TOOL_NAMES`）；资产已含 `quickjs-wasi` 与 `@earendil-works/pi-codemode`，bundled-node 的 worker = `dist/bundle/chunks/codemode-worker.js`（在包内）。**待拍板**：codemode 声明占 prompt token（`inlineBudget` 默认约 3000）vs D12「零额外 token」。**未证**：端到端（模型→工具→脚本）、设备级 A/B 激活回执 |

| ISSUE-082 | F2：**MCP 工具暴露管理**（4 级 `exposure` + 服务器级/工具级 `toolExposure`，直读写 `<pihome>/mcp.json`）（新建，2026-10-09 用户选定，根 TODO §7 F2） | ✅ **已落地 + 真机验证（2026-10-09，v1.2.1/190，HEAD `4f5290d`）**。范围 = 原「工具暴露五级 UI」**修正为 4 级 + `toolExposure`**（第五级 `model-only` 真机 `EXIT=1` 拒绝，证据 `_scratch/mcp-exposure-probe-2026-10-09/`）。落点 = `mcp_config.dart` 纯函数（`mcpFileEntries`/`setMcpExposureIn`/`setMcpToolExposureIn`）+ `SettingsManager` 归口（`readMcpText`/`mcpEntries`/`setMcpExposure`/`setMcpToolExposure`）+ `ui/mcp_page.dart` 暴露策略抽屉（服务器级 4 级 + 工具级覆盖增改删）+ 卡片按配置文件显示。**关键约束（回源实测）**：`pi mcp` **无** `--tool-exposure`（`extensions/mcp/cli.js:212-225`）且 `mcp add` 同名**整体替换**条目（`extensions/mcp/config.js:152-162`）⇒ 改 exposure **必须直写文件**（否则丢 url/env 等）；`pi mcp list --json` 的 `toolExposure` 是从**已连接工具反推**的（`cli.js:369-376`）⇒ 读配置只能读文件；写回语义照抄 `updateMcpServerConfig`（`codemode` 写非覆盖项 ⇒ 删键）。**与 D19 冲突** ⇒ 新增 **D23** 修订。**真机**：抽屉改 `deferred` + 覆盖 `special_tool=hidden` ⇒ 卡片 `deferred · 工具级覆盖 ×1`；`pi mcp list --json` 回显 `"exposure":"deferred"` + `"errors":[]`（独立判据）；重启后持久；探针服务器已删（设备还原）。**未验证**：`toolExposure` 的**生效**暴露（需可连接 MCP 端点）、通配式真机匹配、手机侧装机。证据 `_scratch/f2-verify-2026-10-09/` |

| ISSUE-083 | F3：**会话命令面补齐**（本地命令 `/import`、`/tree`）（新建，2026-10-09 用户「继续下一项」，根 TODO §7 F3） | ✅ **已落地 + 真机验证（2026-10-09，v1.2.2/191，HEAD `dbee316`）**。回源结论：RPC 有 `get_tree`/`fork`/`switch_session`，但 **`navigateTree` 只给扩展**（`modes/rpc/rpc-mode.js:240-248`）⇒ `/tree` 只能「只读概览 + fork 新建分支」，已如实登记 ISSUE-083 §4。落点 = `session_files.dart` 纯函数（头行校验 / 落位 `slug(cwd)` + 重名 `-2` / 树汇总）+ `session_manager.dart`（`importSessionFile`：校验→落位→`switch_session`→工作区链路同步；`treeOverview`）+ `local_commands.dart`/`chat_page.dart`（零 token 本地命令）。**真机**：`/tree` 空会话 `2/1/0/2`、含分叉 fixture `4/2/1/3/1`；`/import` 成功（标题=首条消息、`3 条`、`$0.00`、回执含落位路径）、失败可读回执、跨工作区导入 ⇒ 工作区同步；会话列表可见；探针会话与 fixture 已清理。**未验证**：重名 `-2` 真机分支、相对路径分支、超大会话 `/tree` 耗时、手机侧装机。证据 `_scratch/f3-verify-2026-10-09/` |

| ISSUE-084 | F4：**资源管理 UI**（Skills / Prompt Templates / Themes，只读）（新建，2026-10-09 用户「继续」，根 TODO §7 F4） | ✅ **已落地 + 真机验证（2026-10-09，v1.2.4/193，HEAD `dbf2e19`）**。回源：技能 = `<pihome>/skills/**/SKILL.md`（name `^[a-z0-9-]+$`、description 必填，`core/skills.js:58-88,316-382`）；提示模板 = `<pihome>/prompts/*.md` 非递归（名称=文件名，`core/prompt-templates.js:92-128,168-184`）；主题 = `<pihome>/themes` + `settings.themes`，**消费方是 TUI ⇒ 对 RPC 宿主是否生效 UNKNOWN**（页面如实标注）。**清单直接取 pi 的 `get_commands`**（不在 App 重做扫描/校验，避免 D19 类漂移）。落点 = `resource_catalog.dart` 纯函数 + `ui/resources_page.dart`（三节清单 + 原文抽屉 + 空态给目录规则）+ 设置页「扩展与技能」组入口。**只读 v1 定案**（写入 = 重做 pi 扫描/校验、写后需重启引擎、App 无文件选择器；用户等价通道 = `skills`/`prompts`/`themes` 路径列表指向 `/sdcard`）。**真机**：经路径列表注入 `/sdcard` 样例 ⇒ 资源页 1/1/1 逐条对应、原文可读、空态正确；**另修一缺陷**：v1.2.3 主题跨目录回落假路径 ⇒ 按实际目录填路径（v1.2.3 作废为中间构建、产物删除）。**未验证**：themes 生效性、`enableSkillCommands` 门控、项目级目录、写入能力（F4b 候选）、手机侧装机。证据 `_scratch/f4-verify-2026-10-09/` |

| ISSUE-085 | F5：**图像生成 / 虚拟模型 / 分类器** → App 侧落地面 = **输出侧图片渲染**（新建，2026-10-09 用户「继续」，根 TODO §7 F5） | ✅ **已落地 + 真机 A/B 验证（2026-10-09，v1.2.5/194，HEAD `a4bd3b8`）**。回源定范围：**分类器** = codemode 内 `models.classify()`（功能书 §6.1:589，不进 `/model`）；**图像** = codemode 内 `models.generateImages()`（§6.1:590）；**虚拟模型** = 扩展 API `pi.registerVirtualModel()`（§6.1:591；`core/virtual-models.js:3-105`）⇒ 三者 App 侧**均不可直接做**，App 只**消费结果** ⇒ 真缺口 = **图片块渲染**（输入侧 `prompt.images` 早已具备）。图片形状（回源）：`{type:"image",data,mimeType,note?}`（`tools/…/read.js:27,38,105`；用户附图规范化 `core/agent-session.js:1499`）。落点 = `chat_reducer.dart`（`PiImagePart`+`ChatBlock.images`；content `case 'image'`；**两条工具结果路径**都带图；`contentText` **刻意不加占位**以免破坏回显去重）+ `ui/chat.dart`（`PiImageStrip`：限高/失败可见/超 8MB 只说明/点图放大；工具卡折叠态也显示）+ `chat_page.dart`（块分派 + 用户气泡附图）。**零真实调用取证**：假 key + 设备本地 mock 让 pi **真调 `read` 读 PNG** ⇒ 真实 image 块会话 ⇒ 用 F3 的 `/import` 导入做 A/B：v1.2.4 无图 / v1.2.5 有图 + caption + 放大（`$0.00`）。**未验证**：codemode 内生成/分类端到端（需真实图像模型凭证 ⇒ 计费）、大图解码性能、虚拟模型条目显示、手机侧装机、实时路径真机。证据 `_scratch/f5-verify-2026-10-09/` |

| ISSUE-086 | F6：**Pi Packages 选型 + 安全评估**（含安装确认框安全提示）（新建，2026-10-09 用户「继续」，根 TODO §7 F6） | ✅ **已落地 + 真机验证（2026-10-09，v1.2.6/195，HEAD `a2d2a26`）**。**安全评估（回源 pi 1.0.4）**：用户级安装落点 = `<agentDir>/npm`（与 `auth.json` **同处 App 私有目录**，`package-manager.js:1730-1741`）；npm 参数 `install … --prefix … --legacy-peer-deps` **无 `--ignore-scripts`** ⇒ 依赖包安装脚本**会在安装时执行**（`:1525`）；扩展**在 pi 进程内加载**（`:1506-1509` 注释原文）⇒ 与引擎同权限（文件含凭证/网络/工具）；包类型 extensions/skills/prompts/themes（前两者可执行，后两者是数据）；沙盒无 git/外部 CLI/LSP ⇒ 依赖它们的包装不了。**选型结论（本批不预装任何第三方包）**：`pi-mcp-adapter`/`pi-mcp-extension`（与内置 MCP 重复且会接管内置实现）、`billion-context`（pi 已内置 compaction）、`pi-subagents`/`pi-background-tasks`（D16 ③）、`@langfuse/…`（prompt 发第三方 ⇒ D8）、`pi-lens`（无 LSP）、`pi-claude-bridge`（无外部 CLI）、`pi-powerline-footer`（TUI 专有）**均不装**；`pi-web-access`/`rpiv-ask-user-question`/`rpiv-todo` **待评不预装**；skill（数据包）为样板。**代码（唯一改动）**：安装确认框加四行安全提示 + 按钮「我已了解，安装」。**真机**：确认框逐字显示提示；**点取消退出、未执行安装**（`packages` 仍 0 项、无残留 node 进程）。**未验证**：待评三项可用性（RESEARCH U14）、未做真实安装/卸载演练、手机侧装机。证据 `_scratch/f6-verify-2026-10-09/` |

| ISSUE-087 | 工具卡把**失败回执**渲染成绿色「执行成功」（渲染层假成功）（新建，2026-10-10，A12/B11 MCP 探针顺带挖出） | ✅ **已修复 + 真机 A/B（2026-10-10，v1.2.8/197）**。**缺陷**：`ChatReducer` 一直正确记录 `ChatBlock.isError`（`chat_reducer.dart:87,260,477`），但 **UI 从不读它** —— `ui/chat.dart` 的 `_badge()` 只有 aborted/running/硬编码成功三分支，`chat_page.dart` 也没把 `isError` 传给 `PiToolCallCard` ⇒ MCP `not found`、bash 非零退出等失败回执全顶着绿色「执行成功 · 0.0s ✓」（**输出写错误、徽标说成功**，与 A5 同源但发生在渲染层）。**修复**：`PiToolCallCard` 增 `isError`，失败分支在成功分支**之前**渲染 `执行失败 · <secs> ✗`（`t.errText`/`t.errBg`）；页面传 `isError: b.isError`；新增 `tool_error_badge_test.dart`（11 条契约断言，逻辑测试 **30 → 31 文件**）。**真机 A/B**（同一份 hidden 会话）：v1.2.7 显示「执行成功 ✓」⇒ v1.2.8 显示「**执行失败 ✗**」；direct 会话仍「执行成功 ✓」（无回归）。闸门：analyze 0 / 31-31 / 单包构建 / 产物双次哈希 + zip 校验 / 装机 1.2.8。**未验证**：其它失败形态（bash 非零退出等）未逐一取样本；折叠摘要行未加错误色（未拍板）。证据 `_scratch/a12-mcp-probe-2026-10-10/` |

| ISSUE-088 | 带附图的消息在聊天页出现**两条气泡**（回显去重失配）（新建，2026-10-10，付费轮 B12 真机发现） | ✅ **已修复 + 真机 A/B（2026-10-10，v1.2.9/198）**。**根因**：回显去重是**精确文本比对**（`chat_reducer.dart` `pendingUserEcho.indexWhere((r) => r['text'] == txt)`），而带附件时 pi 会在用户消息文本后追加图片归一化注记 `[Image: original 2136x3200, displayed at 1335x2000 …]` ⇒ 本地文本与引擎回显不再逐字相等 ⇒ 失配 ⇒ 引擎那条被当新消息吸收 ⇒ **同一条消息两条气泡**。**修复**：新增 `_matchPendingEcho()`（先精确；不中时**仅当**追加段以 `[Image: …]` 开头才认作同一条，避免误吞「hi」后真发的「hi there」）+7 条断言（含 2 条负例）；逻辑测试 31/31。**A/B**：v1.2.8 双气泡 ⇒ v1.2.9 单气泡。**未验证**：回复正文字号偏小是否为块类型误判（未判定）；其它引擎追加注记路径未排查。证据 `_scratch/paid-round-2026-10-10/` |

| ISSUE-089 | 诊断包脱敏漏口：provider 回显的 `ak-`/`org-`/`wrk_` 标识未被打码（新建，2026-10-10，A3 跨供应商对照时实测发现） | ✅ **已修复 + 真机验证（2026-10-10，v1.2.11/200）**。旧脱敏只认 `sk-`/`Bearer`/JSON 凭据字段 ⇒ Moonshot 429 的 `org-038d…` `<ak-fcqugx…>`、opencode-go 429 的 `wrk_01M2…` 会原样进**引擎日志与导出的诊断包**（违反 AGENTS §5.4）。修复 = token 前缀族扩至 `sk|ak|pk|rk|api|key|tok|token`、新增平台标识符规则（`org|wrk|acct|account|team|project|workspace|tenant|user|uid` + `-`/`_` + ≥8 位，只留前缀）、`<id>`⇒`<***>`；`compact_diag_frame_test` +11 断言（含 3 条负例）⇒ 逻辑测试 32/32。**真机**：导出诊断包 36,574 字节，三处真实标识 **0 泄露**、打码形态齐备。**未验证**：`AKIA…`/`AIza…` 等无分隔符形态未覆盖。 |
| ISSUE-090 | 聊天页底栏「会话统计」状态条 + 统计面板（新建，2026-10-10，**用户需求**，附三张截图） | ✅ **已交付 + 真机验证（2026-10-10，v1.2.12/201）**。需求：输入框底部与「Enter 发送…」**同一行**放状态条，点开显示统计面板。**口径回源** pi TUI（`footer.js`）：用量按 `usage` 累加、缓存命中 = `cacheRead/(input+cacheRead+cacheWrite)`；时延类只能**实时观测**（pi 不落时长）⇒ 历史/导入会话显 `—`（不猜）。需求截图自带算术已独立复核：`1,296,748+401,350,400+688,483=403,335,631`、`401,350,400/402,647,148=99.7%`。**实现**：新纯模块 `usage_metrics.dart`（36 断言）+ `chat_reducer` 用量/计时（**新增 `tool_execution_start` 处理**）+ `PiComposer.statsBar`（与 hintLine 同行）+ `chat_page._statsBar()/_openStatsPanel()`。**真机**：历史会话 `4 轮 · 52 步 · —`/`1.6M tok · 缓存命中 95.2%`（面板 1,621,621 tok 自洽）；实时会话（1 次真实调用）`1 轮 · 1 步 · 4 tok/s`、模型用时 1 秒、TTFT 802 毫秒、TPS 4 tok/s；空会话全 0/—。**未验证**：「步」口径细节、`tool_execution_start` 配对率、手机窄屏截图。 |
| ISSUE-091 | **「prompt 级失败不落引擎日志」正式立项**（「实测未达成」登记）（新建，2026-10-10，TODO A6；来源 ISSUE-073 第一部分） | 🟡 **已立项 + 取证（本次会话实测）；代码不改**（沿用用户 2026-09-29 拍板：ISSUE-034 验收口径限定为「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」，错误行落盘另立新项）。**FACT（三类真实样本）**：① provider 429（Kimi 余额不足 / opencode-go 月度上限）在**诊断面关闭**时，完整 400 行引擎日志**零** compact/error 行；② 同一失败在**诊断面开启**时**只**以 Phase-4 诊断帧出现（`compaction_end … errorMessage=…` / `response … error=…`）；③ App 侧 RPC 失败（引擎未运行）本就不该落盘（App 抛异常上屏）。**新边界（重要）**：诊断面 `_diagFrameTypes` **只覆盖 `compact`/`abort`** ⇒ **普通对话的 provider 失败即使开了诊断面也没有落盘路径** ⇒ 用户导出诊断包拿不到任何提示（离开页面即失）。**候选处置（未拍板）**：A 扩诊断帧类型到对话级失败（推荐先议；小、稳，需门控+脱敏）、B 引擎日志记 prompt 级失败（与既有口径混流）、C 保持现状但把口径写进用户文档。**阻塞 = 需要用户拍板**（代码侧无技术阻塞）。**UNKNOWN**：工具级失败是否落盘（未做日志对照）、流式中断未取样、扩类型后的日志量未评估。 |
**明确不做**：Flutter 层抠包体（收益 <1MB，引擎资产占 90%）、为 Play 上架改 SAF（当前侧载分发）、
多会话并行（pi 单 runtime 不支持）。
**口径变更（2026-09-24 用户拍板）**：引入第三方包已放开——前提是不违反 PRD §0 总原则
（任何功能零额外 token 消耗）且符合 AGENTS.md；平台通道类仍优先自写 MethodChannel。

| ISSUE-092 | 引擎栏「工作区」卡跨工作区操作后**不刷新**（+ 切换会话是否应同步工作区的 UNKNOWN）（新建，2026-10-10，平板端交付闭环功能回归时发现） | ✅ **已修复 + 真机 A/B（2026-10-10，v1.2.15/204；用户拍板「切换会话应同步工作区」）**。**A（显示陈旧，FACT）**：`/import` 跨工作区同步后，聊天页头（`chat_page.dart:1891-1895` = `_svc.cwdOverride`）立即变 `…/0/Download`，而**同一屏**引擎栏「工作区」卡（`engine_page.dart:161-171` = `_ws.currentPath()`）仍显示 `pi agent/default`；**重启 App 后**卡片显示 `Download` ⇒ 持久值正确、卡片未在变更后重取（INFERENCE）。**B（口径 UNKNOWN）**：会话列表 `_continue → SessionManager.switchSession` 只发 RPC、**不同步** `WorkspaceManager/cwdOverride`，而 pi `switch_session` 采用**目标文件头行 cwd** ⇒ 选别的分组的会话后「页头 workspace」与「引擎实际 cwd」可能不一致；引擎实际 cwd 本身**缺零成本回读手段**（UNKNOWN）。选项：A=(a) 引擎页订阅变更后 `refresh()` / (b) 改文案或数据源；B=(a) 切换会话一并 `enterWorkspace` / (b) 明确口径写进文档。**已落地**：`session_manager.switchSession` 末尾（成功位校验后、`sessionChanged++` 前）调 `_syncWorkspaceForSession`（纯函数 `workspaceToSync` 判据 → 写 `setCurrentPath`+`cwdOverride`+`_enteredPath`）；`engine_page` 订阅 `sessionChanged` 并新增 `refreshWorkspace()`；`importSessionFile` 回执判据改用切换前的值。**真机 A/B**：`/cd` default / `/cd` Download / **工作区=Download 时切到 default 组会话 ⇒ 两处同变 default** / 还原 —— 四阶段 PASS（`op18`）。闸门：analyze 0 / 逻辑测试 **34/34**（+`session_workspace_sync_test`）/ 单包构建 / 装机 1.2.15。残余：引擎进程实际 cwd 无零成本回读、renameSession 跨工作区双切样本、手机侧装机。证据 `_scratch/tablet-closeout-2026-10-10/README.md` §7.2/§7.3 + `shots/ws1_hi.png`/`op3_02_import_mcp.png` |
| ISSUE-093 | ✅ **已修复 + 真机验证（2026-10-10，v1.2.16/205，用户拍板方案 A）** —— 附图时按模型 `input` 能力提示 + 一键切视觉模型；`attach.dart` 新增纯函数 `modelSupportsImages`/`findModel`/`visionModels`，`composePrompt` 文案如实；`chat_page._guardImageCapability` 三选一（切换/仍然添加/取消）。真机：弹窗 ✓、取消不添加 ✓、一键切换后模型键变 `deepseek-flash` 且附件保留 ✓、发送后回复图内唯一串 `PA3VISIONOK` ✓。逻辑测试 35/35。残余：目录取不到时不提示（未构造）。 原始条目：当前模型**不支持图像输入**时 App 仍允许附图发送（静默降级，仅由模型口头兜底）（新建，2026-10-10，批次 A 真实 API 验证时实测） | 🟡 **已定性、未修（需拍板）**。**FACT**：模型 = `deepseek-v4-pro`（目录 `input:["text"]`）时，`+` 附图 → 芯片与气泡正常（单条，ISSUE-088 不回归）但**图片未进模型可见输入**，模型只能回「I can't read the image…」；切 `deepseek-flash`（`input:["text","image"]`）后同一附件回复图内唯一串 `PA3VISIONOK` ⇒ 视觉贯通。**缺口**：App 已知每个模型的 `input` 能力（`get_available_models`），却附图不校验、发送不提示，气泡还写「已作为视觉输入」。候选：A 附图时按能力提示 + 一键切到视觉模型（推荐）／B 发送前确认框／C 只改文案／D 只写文档。**阻塞 = 需拍板**；证据 `_scratch/paid-batch-a-2026-10-10/README.md` §3 + `shots/pa3b_02_reply.png`、`shots/pa4_01_reply.png` |
| ISSUE-094 | 冷启动后引擎栏「导出 HTML」报 `Bad state: 当前没有会话文件`（会话列表也无「当前会话」高亮）（新建，2026-10-10 批次 D 取证） | ✅ **已修复 + 真机验证（v1.2.18 / 207）**。根因：`currentSessionFile` 只有 `switchSession`/`newSession` 会写，冷启动后无人写。修复：`syncSessionFile()` + `applyState(data)`（用已有 `get_state` 回执、非空才写）；`chat_page._refreshState` 调用（零额外 RPC）+ `engine_page.refresh` 调用。真机：冷启动直点导出从 App 侧 `Bad state:` 变为引擎侧 `Nothing to export yet…`；**有消息时不切会话导出成功**（`已导出 …html`）。残余：列表高亮像素级确认未做。证据 `_scratch/paid-batch-a-2026-10-10/README.md` §10.1 |
| ISSUE-095 | **重命名会话在 UI 上完全不可见**（`set_session_name` 生效但两处标题都不读名字）（新建，2026-10-10 批次 D 取证） | ✅ **已修复 + 真机验证（v1.2.19 / 208）**。根因：`listSessions()` 与聊天页 `_sessionTitle` **只取首条用户消息**；而 pi 真的落盘（`session_info.name`，`getSessionName()` 取最后一条）且 `get_state` 本就回 `sessionName`。修复：纯函数 `sessionNameFromLines`/`sessionNameFromTail` + `title` 名字优先（头部 60 行扫不到则只读尾部 16KB）+ `_sessionName` 顶栏显示 + 改名后立刻回读。真机：旧版改的名字 `PD-RENAMED3` 在新版**列表与聊天页顶栏**均可见 ⇒ 反证 rename RPC 一直成功。残余：⋮ 菜单改名当场回读、搜索口径取舍、克隆/分叉结果未证实。证据 §10.2 |
| ISSUE-096 | npm 入口缺失时留下**指向不存在文件的陈旧 `npmCommand`**（B14 取证时发现） | ✅ **已修复 + 真机验证（v1.2.23 / 212）**。现象：删 `<support>/npm` 后 `npm-cli.js` 不存在但 `settings.json` 的 `npmCommand` 仍指向它，且「删目录 + 重启」前后 sha256 逐字节相同（没清理）。根因：`_injectNpmCommand()` 入口缺失时**直接 return**。修法：只清「本 App 写过的那条」（末项 `npm-cli.js`），用户自定义不动。真机：路径 → None、引擎照常启动（pid 8829）。测试 `npm_degrade_test` 12 条。证据 §16 |
| ISSUE-097 | **`<support>/npm` 丢失后不会自愈**（引擎照跑、npm 能力静默消失、UI 无提示） | ✅ **已修复 + 真机验证（v1.2.24 / 213）**。根因：`extractNpm()` 只在 `extractPi()`（用户点「安装引擎资产」）里跑，`start()` 只调 `_injectNpmCommand()`。修法：`start()` 在注入前补一次**幂等** `extractNpm()`（健康时仅一次 `existsSync`）。真机：设备上 npm 目录缺失状态下装 1.2.24 并重开 ⇒ `npm 命令（npmCommand）` 由「默认」恢复为 `…/npm/bin/npm-cli.js` 路径。残余：自愈解压对冷启动耗时未实测。证据 §16 |
| ISSUE-098 | **pi 1.0.4 资产缺 `jiti` ⇒ 任何扩展（.ts/.js）加载失败并让引擎崩溃循环**（assetVersion 7 回归；手机侧 B8 复测时发现，2026-10-11 立项） | ✅ **已修 PASS（v1.2.37 / 226，2026-10-11）**。根因：`pi-apk/package.json` 声明 `jiti@2.7.0` 但 `pi.tgz` 未打包（loader 从 pi 包自身目录 `require("jiti")`）。修法：按上游布局补 `pi-apk/node_modules/jiti@2.7.0` + assetVersion **7→8**。真机（平板）：扩展可登记、**引擎运行中无崩溃**、`扩展命令 ×3`、`/uidemo2` 成功（零 token）。交付 `releases/VERSIONS-v1.2.37.md`；证据 `_scratch/pi-subagents-stage0-2026-10-11/`（修复前证据 `_scratch/phone-closeout-2026-10-10/`）。残余：手机侧待接入补装；依赖对账脚本未落地 |
| ISSUE-099 | **裁剪版 pi 资产缺运行期依赖闭包漏项（`chalk` 等 17 包）⇒ 扩展的子代理/CLI 路径加载失败**（v1.2.37 修 jiti 后暴露的第二层；2026-10-11 立项） | ✅ **已修 PASS（v1.2.38 / 227，assetVersion 9）**。根因：资产 `node_modules` 是裁剪闭包（58 包/31.3MB），dist 未打包代码仍 `import` 裸模块（`chalk`/`highlight.js` 等）。修法：静态求引用集+传递闭包，补 17 个可运行包（跳过类型/可选原生），tgz 9.21→11.48MB。真机（平板）：重装资产后**前台 scout 委派成功**（工具卡 `执行成功` + 子会话 `subagent-scout-…-1` + 三标记命中，$0.01/7.4k tok）。证据 `_scratch/pi-subagents-stage1-2026-10-11/`；交付 `releases/VERSIONS-v1.2.38.md` |
| ISSUE-100 | **启动准备在停止预算内完成时，stop 应自动收敛 stopped**（R10；2026-11-20 立项） | ✅ 本地+设备 PASS。主机 39/39；设备三档 canStart=true、cleanupError=null。正式 release 未构建。详见 `ISSUE-100.md` |
| ISSUE-101 | **停止清理预算从 lane 实际执行时起算，marker/FGS 使用独立预算**（R9；2026-11-20 立项） | ✅ 本地+设备 PASS。主机 39/39（含 marker 门控+restart/forceReset 补测）；设备正常启停 PASS。正式 release 未构建。详见 `ISSUE-101.md` |
| ISSUE-102 | **input 弹窗 controller 应与弹窗路由同寿命**（R12；2026-11-20 立项） | ✅ 本地+设备 PASS。主机 2/2（含取消）；设备四类弹窗全正确返回、editor 实际改写验证。timeout/multiSelect custom/release 仍 UNKNOWN。详见 `ISSUE-102.md` |
