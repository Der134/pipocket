# ISSUE-080 阶段 2 第 1 项：MCP 管理 UI（服务器 CRUD + 启停 + 暴露 + 登录）

> **状态**：🟡 **首版已落地（2026-10-08，v1.1.12 / 124；平板）**——设置页 MCP 管理页 + 一次性 CLI 通道 +
> 新增/删除真机 PASS；HTTP/OAuth/进程级启停与手机侧为残余（见 §7，登记 TODO B11）。
> **阻塞**：**ISSUE-079**（MCP 客户端是 pi 0.99.0 起的内置扩展 `builtin:mcp`）——**已于 2026-10-08 解除**
> （引擎换代 1.0.4 / assetVersion 7 落地并真机 PASS）。
> **定位**：pi 1.0.4 最大增量（0.99.0 MCP + codemode）在 App 侧的第一个落地界面。

---

## 1. 背景（能力与边界，全部来自 1.0.3/1.0.4 实证）

- pi 内置 MCP：**stdio**（`command`/`args`/`env`/`cwd`）与 **streamable HTTP**（`url`/`headers`/`oauth`）；**不支持旧 SSE**。
- 配置：用户级 `~/.pi/agent/mcp.json`（App 沙盒里 = `<pihome>/mcp.json`）；项目级 `.pi/mcp.json`（需项目信任；
  **只能覆盖 `enabled`/`exposure`/`toolExposure`**，1.0.1 起）。
- 管理通道（1.0.4 实证）：CLI `pi mcp add|remove|list|login|logout`（**无需会话**，可走 `runCli` 一次性通道）；
  会话内 `/mcp`（检查连接/登录/重连/改暴露/启停）。
- **RPC 现状（关键约束）**：33 个 RPC 命令里**没有**任何 MCP 命令（0.87.1 与 1.0.4 两版均实测确认，
  RESEARCH R12）⇒ App 的管理面只能走两条通道：① **写/读 `mcp.json`**（配置面）；② **一次性 CLI**（`runCli`，命令面）。
- 工具命名：`mcp__<server>__<tool>`；暴露模式 `codemode`（默认）/`deferred`/`direct`/`hidden`，`toolExposure` 按工具名或 `*` 覆盖。
- OAuth：HTTP server 支持；`/mcp login` 给出 URL/设备流——**Android 沙盒无桌面浏览器**，第一版按「复制 URL 到系统浏览器」设计。

## 2. 【做什么】

1. **`mcp.json` 读写归口**：并入 `SettingsManager`（架构纪律 §5.1「配置写入必须走统一入口」）——
   用户级 `<pihome>/mcp.json` 全量 CRUD；项目级 `.pi/mcp.json` **只写** `enabled`/`exposure`/`toolExposure` 覆盖项（1.0.1 语义）。
2. **MCP 服务器管理 UI**（设置页新分区，与「packages / skills」区同级）：
   - 列表：服务器名 / 传输类型（stdio|http）/ enabled / exposure / 连接状态（`runCli('pi mcp list')` 回显或如实标注降级）
   - 新增/编辑：stdio（command/args/env/cwd）与 HTTP（url/headers/oauth）两套表单，前端校验
   - 删除、启停（enabled 写入后**重启引擎生效**——1.0.4 无 RPC 热改通道，文案如实说明）
   - 暴露配置：exposure 下拉 + `toolExposure` 高级编辑
3. **OAuth 登录入口**：`pi mcp login <server>` 的输出（URL/验证码）透出到 UI + 一键复制 + 尝试拉起系统浏览器；
   失败降级为纯复制路径。
4. **对话侧衔接核查**：`mcp__<server>__<tool>` 工具卡渲染（参数 key=value 缺省回显已由 1.0.x 提供；
   Flutter 工具卡确认不崩、名称可读）+ 首轮等待策略（direct 工具 server 最多等 10s，其余后台连接——UI 不得卡首条消息）。
5. **文案与安全**：远程 server 提示「工具在引擎沙盒内以 App 权限运行」；OAuth 凭证由 pi 存 `mcp-auth.json`（App 私有）。

## 3. 【验收标准】

- [ ] 设置页可新增 / 编辑 / 删除 MCP server；**stdio 与 http 各至少一家真机跑通**
- [ ] `mcp.json` 写入后重启引擎，`pi mcp list` 回显与 UI 列表逐项一致
- [ ] 连接成功的 server 工具在对话中可被模型调用（`direct` 暴露下 `mcp__<server>__<tool>` 命中，工具卡正常显示）
- [ ] 启停开关生效（enabled=false 后工具消失；重启引擎后仍保持）
- [ ] 失败路径可见：配置非法 / 连接失败 / 登录失败均有 UI 反馈（不许静默 no-op——ISSUE-075 教训）
- [ ] 项目级覆盖语义正确：只写 enabled/exposure/toolExposure，不破坏用户级条目
- [ ] OAuth 登录路径：URL 可复制、可跳浏览器；完成登录后工具出现（**若首版只做复制路径，如实标注**）
- [ ] `dart analyze` 零问题；逻辑测试新增 mcp.json 读写断言（并入 `run-logic-tests.ps1`）
- [ ] 双机（平板 + 手机）真机证据

## 4. 【被什么阻塞】

- **硬前置：ISSUE-079**（0.87.1 无 `mcp.json`，能力不存在）。
- **待拍板子项**（可开工前再定，不阻塞立项）：① OAuth 登录首版范围（完整流 vs 仅复制 URL）；
  ② 项目级覆盖是否首版就做；③ 是否把 `pi mcp add/remove` CLI 作为「写入失败时的兜底通道」暴露。

## 5. 已知风险与对策

| 风险 | 等级 | 对策 |
|---|---|---|
| 无 RPC 通道 ⇒ 每次配置变更都要重启引擎 | 中 | UI 显式提示「保存后需重启引擎生效」+ 一键重启按钮（引擎页已有停止/启动） |
| `pi mcp list` 输出为人类可读文本，非结构化 | 中 | 首版容忍文本回显；解析失败降级为原文展示（判成败看输出文本，见 MEMORY：pi 参数错误退出码仍 0） |
| OAuth 在沙盒内无法自动开浏览器 | 中 | 复制 URL + `Intent` 拉起系统浏览器；回调端口不可达时如实提示 |
| 第三方 server 工具副作用（写操作） | 低 | 文案提示 + annotations（`destructiveHint`）信息展示（如可读） |

## 6. 关联

- 研究依据：根 `RESEARCH.md` R13-A（MCP 增量）、R12（RPC 无 MCP 命令）、feature book §6.2
- 先例：ISSUE-078（设置页「packages」分区写法与对话框口径）、ISSUE-049（skills 路径机制的「手动填路径」现状态待本类 UI 收编）
- 后续（阶段 2 其余项排队）：codemode 工具卡 / 9 个未用 RPC 命令补齐（`get_tree` 优先）/ 包管理 GUI / skills·prompts UI

## 7. 落地记录（2026-10-08，v1.1.12 / 124，平板）

**已实现（代码）**

- `app/lib/mcp_config.dart`（纯 Dart）：`parseMcpList`（`pi mcp list --json` → 名称/作用域/源/enabled/exposure/
  transport/state/tools/error）、`buildMcpAddArgs`（stdio 与 HTTP、`--env`/`--header`/`--exposure`/`--description`）、
  `extractLoginUrl`、`mcpConfigNames`、`mcpExposures`。
- `app/lib/mcp_manager.dart`：`list/add/remove/login/logout/projectConfig`，全部走 **`EngineService.runCli`**
  一次性 CLI 通道；失败保留原始 stdout/stderr。
- `app/lib/ui/mcp_page.dart`：列表卡片 + 新增 stdio/HTTP 对话框（名称/命令或 URL/参数/暴露模式/描述）+ 删除确认 +
  登录（复制授权 URL）+ 退出登录 + **项目级 `.pi/mcp.json` 只读展示** + 最近一次 CLI 输出。
- 设置页新增「扩展与生态 → MCP 服务器」组与二级导航项（管理入口）。
- 逻辑测试：`app/test/logic/mcp_config_test.dart`（解析/参数/URL/容错/文案）⇒ 全量 27/27。

**真机 PASS（平板 `02888C1205441540`）**

- 设置组与页面渲染；`pi mcp list --json` 退出码 0；
- **UI 新增** stdio `demo-ui`（`/system/bin/sh`）→ 卡片如实显示 `codemode / 全局 / failed` + 原始错误
  （`MCP request timed out after 60000ms`）；**UI 删除** → 空列表（设备无残留）。

**口径调整（与 §2 的差异，如实）**

1. §2.1 要求「`mcp.json` 读写归口并入 `SettingsManager`」——**未按此实现**：改为经 `pi mcp` CLI 读写
   （pi 是字段语义的权威，直写文件会在升级时漂移；决策见根 `DECISIONS.md` D19）。
2. §2.2 的「编辑」= 同名 `pi mcp add` 覆盖（对话框已注明「同名即替换」）；`toolExposure` 高级编辑**未做**。
3. §2.3 OAuth 首版 = 复制 URL（由 pi 自身尝试拉起浏览器）；**未做完整设备流**（用户 2026-10-08 拍板）。
4. 项目级 **只读**（用户拍板），未实现 §2.1 的 `enabled/exposure/toolExposure` 覆盖写入。
5. 「启停」首版以 `exposure=hidden`（不暴露）表达；进程级 enable/disable 未接 pi 的 `/mcp` 通道。

**未验证（登记 TODO B11）**

- HTTP 新增与 OAuth 登录复制（离线无可用 MCP/OAuth 端点）；
- 连接成功后的 `mcp__<server>__<tool>` 工具卡与 `direct` 暴露等待策略（需真实 server）；
- 手机侧（OPPO PMA110）与「双机真机证据」验收项。


---

## A12 残余收尾进展（2026-10-10，v1.2.8 / 197）

**已验（FACT，设备本地 stdio MCP 服务器 + 假 key mock，零成本；证据 `_scratch/a12-mcp-probe-2026-10-10/`）**：

- **进程级「启停」的语义已坐实**（原 B11 问题）：App 的暴露开关即服务器条目的 `exposure`，pi 侧语义实测为
  - `direct`：`initialize → notifications/initialized → tools/list → tools/call`（工具真的被调用，回执 `MCPMOCK:A12PROBE`）；
  - `hidden`：`initialize` 后**不再 `tools/list` / `tools/call`**，模型调用得到 `Tool … not found` + `isError:true`。
  ⇒ 「hidden = 从模型可见面移除」成立；**不是**杀进程（服务器仍被拉起一次）。
- **MCP 工具有可读名 + 入参条**：真实工具名 `mcp__mcpmock__echo_text` 在 App 里渲染为
  `⚡ [MCP] mcpmock · echo_text` + `入参: { "text": "A12PROBE" }`（A13 交付的能力在真实 MCP 调用下工作正常）。

**仍未验（如实）**：

- **HTTP（Streamable HTTP）新增**：仍**无活的 HTTP 端点** ⇒ 未做（本轮只覆盖 stdio）。
- **OAuth 登录复制**：同上，无端点未验。
- App 侧本轮只回放了**会话文件**（F3 `/import`）；「App 实时发起 MCP 调用」的完整链路未取真机证据（渲染组件同一）。


---

## A12 残余补验（二）：**HTTP 通道 + OAuth 登录**（2026-10-10，v1.2.13 同批，**零成本**）

> 上轮（v1.2.8）只验了 stdio；本轮把「HTTP 新增」与「OAuth 登录」两项 `[未验证]` 补上。
> **方法（可复用）**：host 侧起一个最小 **Streamable HTTP MCP 服务器**（`_scratch/a12-http-2026-10-10/mcp_http_server.mjs`）
> + **`adb reverse tcp:8899 tcp:8899`**（把设备 `127.0.0.1:8899` 接到 host）⇒ 设备侧得到**真实可用的 HTTP MCP 端点**，
> 全程**不碰用户 MCP 配置**（只写临时 agent 目录 `/data/local/tmp/u9probe/agentH/`），模型调用由**假 key + mock provider** 驱动。

### 1. 配置形状（FACT，由设备上的 pi 自己写出）

`pi mcp add mcphttp --url http://127.0.0.1:8899/mcp --exposure direct` 落盘为：

```json
{ "mcpServers": { "mcphttp": { "url": "http://127.0.0.1:8899/mcp", "exposure": "direct" } } }
```

⇒ **HTTP 服务器无 `type` 字段，靠 `url` 判别**（与 stdio 的 `command`/`args` 互斥）。

### 2. 链路自检（FACT）

设备侧 node 脚本直连 `http://127.0.0.1:8899/mcp`（走 adb reverse）：
`initialize → tools/list → tools/call` 全 200/SSE，回执 `MCPHTTP:DEVLINK` ✓。

### 3. pi 的真实 HTTP MCP 流程（FACT，host 侧服务器日志逐条）

`exposure: direct`（`clientInfo: {"name":"pi","version":"1.0.4"}`）：

```
POST /mcp  initialize(protocolVersion=2025-11-25, capabilities={roots:{}})   → SSE
POST /mcp  notifications/initialized (mcp-session-id: probe-session-1)      → 202（无响应体）
GET  /mcp  (accept: text/event-stream, 长连通道)                            → 405（本探针不支持）
POST /mcp  tools/list                                                        → SSE
POST /mcp  tools/call {name:echo_text, arguments:{text:"A12PROBE"}, _meta:{progressToken:3}} → MCPHTTP:A12PROBE
DELETE /mcp （会话拆除）
```

- 会话文件侧佐证：`MCPHTTP:A12PROBE` + `"isError":false` ✓
- **FACT**：pi 会额外尝试 `GET /mcp` 打开 SSE 长连；本探针 405 拒绝后 **pi 照常完成全部流程** ⇒ 该流**非必需**（可作客户端兼容性参考）。
- **FACT**：pi 用 `protocolVersion=2025-11-25` 发起（比常见 `2025-06-18` 新），并把 `_meta.progressToken` 带进 `tools/call`。

`exposure: hidden`（同一 URL，只改 exposure）：

```
POST /mcp  initialize → SSE
DELETE /mcp
```
⇒ **没有 `notifications/initialized`、没有 `tools/list`、没有 `tools/call`**；会话文件侧为 `not found` + `"isError":true`
⇒ **HTTP 下的启停语义与 stdio 完全一致**：`hidden` = 从模型可见面移除（服务器仍被 initialize 探到）。

### 4. OAuth 登录路径（FACT，engine 级）

服务器在 `/mcp-auth` 返 `401 + WWW-Authenticate: Bearer resource_metadata="…"`，然后 `pi mcp login mcpauth` 的实际请求序列：

```
POST /mcp-auth                              → 401（带 resource_metadata）
GET  /.well-known/oauth-protected-resource  → 200（RFC 9728）
GET  /.well-known/oauth-authorization-server→ 200（RFC 8414）
POST /oauth/register                        → 201（DCR / RFC 7591）
→ pi 打印授权 URL（PKCE S256 + loopback redirect + state + resource）：
  http://127.0.0.1:8899/oauth/authorize?response_type=code&client_id=probe-client
    &code_challenge=mYIvBxRy0ogbSX1Ijo_IBt62nLxr17D9oonkneI4nAo&code_challenge_method=S256
    &redirect_uri=http%3A%2F%2F127.0.0.1%3A32869%2Fcallback
    &state=89728f3fcd30fcf830f165b90d60c6430d26b4d1560054289560bbb76f76cba0
    &resource=http%3A%2F%2F127.0.0.1%3A8899%2Fmcp-auth
→ 探针端无浏览器回调 ⇒ `Sign-in to MCP server "mcpauth" failed: OAuth callback timed out`
```

**FACT（对 App 设计的影响）**：`mcp login` 会**阻塞等待回调超时**；App 侧对应实现是
`mcp_manager.dart:82` = `['mcp','login',name,'--timeout','90']`（Dart 侧 120s 上限）+ 注释「App 负责把输出里的 URL 复制给用户兜底」
+ `openInBrowser`（ACTION_VIEW，失败降级「已复制链接」）⇒ **设计匹配 pi 行为**。

### 5. 未验证（如实，不计 PASS）

- **App UI 点击链路未跑**：要让 App 的「登录」按钮指向本探针，必须把 `mcpauth` 写进**用户的** `mcp.json`
  ⇒ 按纪律**不碰用户 MCP 配置**，故只做到 engine 级 + 代码级印证（`mcp_manager.dart:82`）。
- **OAuth 成功态（拿到 token 后真正调用工具）未验**：探针未实现回调注入；`/oauth/token` 已就绪但未被走到。
- 「App 发起 → 引擎执行 MCP 工具」的**实时链路**仍未取真机证据（本轮同前，仍是会话文件 + 引擎级驱动）。
