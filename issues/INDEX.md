# PiPocket 本地 Issue 列表（A3）

> 垂直切片、按依赖排序。批次 3 开工每条前，先把对应 `ISSUE-00N.md` 写全：
> 【做什么】【验收标准 checkbox】【被什么阻塞】三段齐全，完成一 issue 一 commit（`phase-XX: 描述`）。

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
| ISSUE-024 | Kimi / Moonshot 供应商录入缺项与 401 归因（补 `moonshotai` + `moonshotai-cn`） | 无 ✅ **代码已修，待用户真 key 回归** | **P0** |
| ISSUE-025 | 回答渲染改打字机 + 平滑跟随滚动（修「每行字快速上跳」） | 无 ✅ **真机 PASS（流式全流程）** | **P0** |
| ISSUE-026 | 工作区（工作目录）与文件导入对话：能力查证 + 落地 | 目录选择器需加依赖；图片附件依赖 ISSUE-010 余项 | P1 |
| ISSUE-027 | 返回到根页面会杀掉 pi 引擎进程（前台 Service 却仍常驻） | 无 | P1 |
| ISSUE-028 | 聊天输入框「插入文件」：图片走 `prompt.images`、文本内联、大文件走 `bash cat` | 无（SAF 不需要权限、不加插件） | P1 |
| ISSUE-029 | 聊天框 `/cd` 切换工作区（零模型调用）：种 session 文件 + `switch_session` | 待验证 trust.json / MANAGE_EXTERNAL_STORAGE | P1 |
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
不再待「moonshotai-cn 恢复对话」；ISSUE-024 自身的真 key 回归仍**状态不明**——设备当前凭证只有
`opencode-go`（已配置 1 家），历史上是否曾有 `moonshotai-cn` 无记录，见 `issues/INDEX.md:46`。）

未编号的收尾项（非阻塞）：`docs/install.md` 旧版与 `docs/install2.md` 占位清理**已完成**
（phase-17）。`releases/*.apk` 已随每个 phase 重打（最新 **v1.1.5 / 117**，phase-81 手机端交付）。

## 批次4 候选（2026-09-21 移动应用工程评审产出，**待用户拍板，尚未写规格**）

评审全文：`docs/app-improvement-plan-2026-09-21.md`（基线 git `78eec28`）。
原则：**先让 App 可信（不死），再让工程可测（能改），最后补功能与观感。**

批次 A「可信」（P0）—— **已完成（phase-29/30/31，真机验证见 docs/progress.md）**：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-030 | 引擎生命周期止血：返回键改 `moveTaskToBack` + 前台 Service 与引擎真实状态绑定（关掉 ISSUE-027） | 无 ✅ **真机 PASS** |
| ISSUE-031 | 引擎自愈与回前台对账：`WidgetsBindingObserver` + 崩溃指数退避重启 + `resumed` 时 `get_state` | 030 ✅ **大部分 PASS**（kill 模拟崩溃真机不可验，待回归） |
| ISSUE-032 | 引擎资产版本号机制：marker 写 JSON（assetVersion/piVersion）+ `needsUpdate` 状态 + 一键重装 | 无 ✅ **真机 PASS（含旧 marker 升级路径）** |

批次 B「底座 + 观感」（P1）—— **已完成（phase-32/33/34，真机验证见 docs/progress.md）**：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-033 | 纯逻辑抽出（ChatReducer/key_parse/workspace_paths）+ 收编 verify 脚本成正式测试 + 一键脚本 | 无 ✅ **75 断言全绿** |
| ISSUE-034 | 引擎日志落盘 + 诊断导出（key 脱敏） | 033 ✅ **真机 PASS（泄漏扫描 0）** |
| ISSUE-035 | 应用名/自适应图标/闪屏/通知图标 | 无 ✅ **真机 PASS** |
| ISSUE-036 | edge-to-edge 底部 inset + 删死代码 + 收紧 lint | 033 ✅ **真机 PASS** |

批次 C「功能缺口」（P1/P2）—— **已完成（phase-35，真机验证见 docs/progress.md）**：

| 编号 | 标题 | 被什么阻塞 |
|------|------|-----------|
| ISSUE-028 | 文件插入（＋/SAF/闸口/文本内联+图片 base64/PDF 拒绝） | 无 ✅ **真机端到端 PASS** |
| ISSUE-037 | 复制最后回复（菜单）+ 语义化 | 无 ✅ **真机 PASS** |
| ISSUE-038 | 长会话渲染优化（脏标记缓存 + ObjectKey） | 037 ✅ |
| ISSUE-039 | 一键连通性自检（花一次最小调用，用户已同意） | 无 ✅ **真机 PASS（0.9s 回复 OK）** |

剩余小项（二期 **已完成**，phase-36，真机验证见 docs/progress.md）：会话搜索（ISSUE-040 ✅）、
重启策略纯函数化（ISSUE-041 ✅，兜底 ISSUE-031）。仍开放：**图片附件的模型描述实测——平板已于
phase-78 关闭（PASS），手机侧仍待验**（phase-81 未做）、SAF 单目录授权（ISSUE-029 阶段 3，已降级可选）、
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
| ISSUE-056 | 扩展钩子上屏：RPC `extension_ui` 桥 + 扩展加载可见性 + `/` 命令转发（协议 0.85.1 就有，App 侧零实现；扩展发现默认开着） | 无硬阻塞（前置的引擎资产 0.85.1→0.87.1 已随 phase-56 落地）✅ **phase-59/61/62 主体 + phase-79 尾项补验**：对话框链/加载可见性/命令转发/信任弹窗/禁用开关全通；phase-79 用新夹具 `fixtures/uidemo2.ts` 补验 notify 三色、set_editor_text、**取消路径**、**跨 Tab 可达（确定性）**、停引擎清空落点，并**修掉 v2 重写丢失的 `setTitle/setStatus/setWidget` 上屏回显**（v1.1.0~v1.1.2 实际不上屏，issue 正文曾误记「上屏成立」；文件见 `ISSUE-065.md`）。余项：「未答完时停引擎」相关的真机不可达（单测兜底）。（**「值导入包别名 shim」已于 2026-09-28 更正为已完成**——随 phase-61 assetVersion 5 进资产，见 `ISSUE-056.md:213-216` 与 commit `cbfe9d8`。）详见 `ISSUE-056.md` |
| ISSUE-057 | 聊天复制补全：用户气泡 `Text`→`SelectableText`、fork 长按迁尾部图标、复制全文对齐助手侧 ISSUE-037 | 无 ✅ 改动仅 `chat_page.dart` 用户气泡段；建议与引擎资产升级同轮 APK 验收 |
| ISSUE-058 | phase-61 尾巴三件：信任弹窗错过一次（挂载补查）/ 运行态资产过期提示条 / mindmap 超宽自动 fit-content（布局拆成纯 Dart 可单测） | 无 ✅ **平板真机 PASS**（v1.0.2：/vi-check + 六连 + 发现开关 + mindmap 自适应 + D15 干净环境弹窗）；修 2 待下次资产升级露出；补查分支无 UI 可观测差异（根因假设已修正，见 issue 真机结果） |
| ISSUE-059 | phase-63（渲染层）尾巴：mindmap 纵向被裁 + 适配后仍可拖出边界 + 引擎卡模型文案硬编码 + 扩展卡状态回显跨重启残留 | 无 ✅ **4 条全闭环，平板 v1.0.4/v1.0.5 真机 PASS**（phase-63/65） |
| ISSUE-060 | compact 效果不可观测：回执缺 tokens 差值 + 上下文占比不降 + "上下文 X%"整段消失 | 无 ✅ **phase-74 收益实证**：健康 provider 下 21.6k 会话 compact 成功（~15s），上下文 **8%→1%**（≈ −87%）且会话可继续；回执/占位/超时修复真机生效。此前"无效"结论系 provider stall + `keepRecentTokens` 默认 20k 叠加的假象。详见 `ISSUE-060.md` |
| ISSUE-061 | compact 大会话 >10 分钟无响应：**provider 侧摘要请求 stall**（pi 流程本地 mock 697ms 无挂点；每次尝试等 `httpIdleTimeoutMs=300s`、重试 3 次 → 最坏 ≈20min 才报错）；App 已修 `success` 判定 | 无 ⚠️ **结论有反复（以最新为准）**：phase-74 平板复测「未复现」（opencode-go 三模型 compact 全通 8–15s）→ 但 **phase-77 在 v1.1.2 平板上复现**（11 条 / 5% 小会话，`压缩中…` 正常且已计费 $0.03→$0.04，**结果回执 6 分钟未到**）→ 故不再判为「provider 当时性异常」。Phase 4 诊断版仍不需要（stall 无法按需复制）。跨供应商（deepseek 官方）仍缺 key；**手机侧 compact 从未验证**（phase-81 未做）。详见 `ISSUE-061.md` |
| ISSUE-062 | 设置页数值行保存不生效（`_editInt` → `setNested`；真机 4 次复现未写盘，下拉框 `setValue` 对照正常） | 无 ✅ **phase-71 离线定位+加固 → phase-73 真机复验 PASS**：keepRecentTokens/reserveTokens 两行改值→行刷新→诊断包 settings.json 写入→重启引擎键值保留（PiPoC v1.1.0）。详见 `ISSUE-062.md` |
| ISSUE-063 | 手机端 v2 五连修：顶栏长模型名挤压（用户报）/ 统计条自检未按规格隐藏 / 设置值行标签值碰撞 / **流式 steer 入口丢失（功能性回归）** / 设置页跨 Tab 偏好陈旧 | 无 ✅ **phase-76 手机真机 PASS**（PiPoC/PiPoG v1.1.1：竖/横屏无重叠 + steer 弹窗投递 + 附件/长按菜单 E2E 补齐）。**平板四栏已在 phase-77 连机抽查 PASS**（见 ISSUE-064）。**phase-81 手机复验**：顶栏 M1 再用 43 字符模型名 PASS。⚠️ **遗留 D8 已更正**：原记「`kimi-k2.6` 不在 `get_available_models`、无法从 picker 切回」**是可见性假象**（phase-81 真机：32 项全 `opencode-go/*`，kimi-k2.6 第 13 行，picker 单屏 7 行；本轮已实际选中切回）。详见 `ISSUE-063.md` |
| ISSUE-064 | 平板/宽屏（四栏 ≥1101dp）专有缺陷：rail 版本号陈旧 / 聊天「更多」菜单按整窗定位压住引擎面板 / 旋转丢 ChatPage 状态 / 面板按钮长回执 overflow / 自检失败仍记「上次自检 ✓」/ 面板长路径静默裁切 / 装包对话框仍列已死的 `npm:` | 无 ✅ **phase-77 全部修复并真机复验**（Xiaomi 25053RP5CC v1.1.2 双 flavor：四栏 + 竖屏逐页无裁切，旋转保状态、菜单贴按钮、rail `v1.1.2`）。**phase-81 手机 360dp 复验**：可命中的 T2 菜单锚点 / T5 旋转保留输入 / T1 按钮 overflow（+C1 文案）逐条 PASS，不可命中的 wide 专有项不经手机验证；同族新缺陷 **ISSUE-067**（旋转丢引擎页回执，手机档稳定复现，v1.1.5 已修）。未修留档：T6 重复 ViewModel、T4/T9 规格偏差（<48dp 触控目标）。详见 `ISSUE-064.md` |
| ISSUE-065 | 扩展 `setTitle/setStatus/setWidget` 上屏丢失（phase-72~74 的 v2 重写回归，v1.1.0~v1.1.2 实际不上屏而文档记「上屏成立」） | 无 ✅ **phase-79 修复（v1.1.3 平板）/ phase-81 手机复验 PASS（手机实拍为横屏 792dp）**（`/uidemo2` 零 token：引擎卡四行逐行命中 + `set_editor_text` + notify 三色）。**未验证**：**竖屏 360dp 同卡未单独实拍**（省略号字面触发，夹具文案太短）、手机侧清除语义与停引擎清空落点（只有平板证据）。文件此前缺失（代码有 4 处注释引用），phase-81 补记。详见 `ISSUE-065.md` |
| ISSUE-066 | 装包后 `packages` 计数不刷新（A4）+ 装包目标不回显（O10） | 无 ✅ **phase-80 修复（v1.1.4 平板）/ phase-81 手机 360dp 复验 PASS**：目标 `./probe/pipocket-pkg-probe`，确认后 ≤2s 行变 1 项且全程不离开设置页；`pi remove` 回 0 项；确认框 target 与输入逐字符相等、可取消。**未验证**：手机侧未做「helper 无 `npm:@foo/bar`」逐字断言。注：`pi remove <裸包名>` 报 `No matching package` 属 pi 路径键语义，非 App 缺陷（移除框 hint 口径不一致已记残余）。文件此前缺失（代码有 3 处注释引用），phase-81 补记。详见 `ISSUE-066.md` |
| ISSUE-067 | 手机端旋转后引擎页「上次自检」回执丢失且转回不恢复（`ValueNotifier` 同值不通知 + 新 VM 未同步） | 无 ✅ **phase-81 手机真机复现并修复（v1.1.5/117）**：4 行最小改动补 `_onReceipt()`，竖→横→竖三档复验 `回执可见=True`。属 ISSUE-064「跨密度重建丢状态」同族。**未验证**：平板侧同路径未复验；失败路径（ISSUE-064 T10）未重测。详见 `ISSUE-067.md` |

**明确不做**：Flutter 层抠包体（收益 <1MB，引擎资产占 90%）、为 Play 上架改 SAF（当前侧载分发）、
多会话并行（pi 单 runtime 不支持）。
**口径变更（2026-09-24 用户拍板）**：引入第三方包已放开——前提是不违反 PRD §0 总原则
（任何功能零额外 token 消耗）且符合 AGENTS.md；平台通道类仍优先自写 MethodChannel。
