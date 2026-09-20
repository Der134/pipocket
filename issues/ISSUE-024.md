# ISSUE-024 — Kimi / Moonshot 供应商录入缺项与 401 归因

**优先级**：P0（真实用户阻断，已复现）
**状态**：修复中（phase-21）
**来源**：用户实测报告「key 有效，kimi 的 IDE 通过测试，但还是 401」

---

## 【做什么】

### 1. 问题现象

用户在 `https://platform.kimi.com/console/api-keys`（**Kimi / Moonshot 开放平台中国站控制台**）
创建了 API key，在 App 里录到 **Kimi For Coding**（pi 的 `kimi-coding` 供应商）后：

- 每次对话都返回 401
- 用户在同一把 key 的「Kimi 官方 IDE」里测试**通过**
- 重启引擎后错误依旧

即：**同一把 key，官方工具能用，PiPocket 不能**。

### 2. 根因（已核实，不是本 App 的 bug）

**这不是 key 的问题，也不是 App 写凭证格式的问题，是「选了错误的供应商」。**

Kimi 有三条**相互独立、key 不通用**的产品线，且界面上名字极为相似：

| 产品 | 端点 | 计费 | key 来源 |
|---|---|---|---|
| **Kimi 开放平台（中国站）** | `https://api.moonshot.cn/v1` | 按量付费 | `platform.kimi.com` 控制台 |
| **Kimi 开放平台（国际站）** | `https://api.moonshot.ai/v1` | 按量付费 | `platform.kimi.ai` 控制台 |
| **Kimi Code（会员订阅）** | `https://api.kimi.com/coding` | 会员订阅 | Kimi Code 控制台，**只走 OAuth 设备码** |

依据（Kimi 官方文档原文）：

- 「Kimi API 开放平台、Kimi Code 和 Kimi 会员是相互独立的产品，付费方式、余额/权益和
  API Key 均不通用。」
- 「如果把其他产品的 Key 填到开放平台端点，会出现 401 或 404 报错。」
- 「中国站（platform.kimi.com）与国际站（platform.kimi.ai）的账户、余额和 Key 相互隔离。」

代码侧印证：

- `providers/kimi-coding.js` 把 `kimi-coding` 的 `baseUrl` 固定为 `https://api.kimi.com/coding`，
  API 层是 `anthropicMessagesApi()`。
- `auth/oauth/kimi-coding.js` 文件头注释明写：*"The access token authenticates requests to
  `https://api.kimi.com/coding` as an `Authorization: Bearer` header."* —— 该端点设计给
  **订阅 OAuth access token**（走 Bearer）。
- `api/anthropic-messages.js` 的 `isOAuthToken(apiKey)` 只认 `sk-ant-oat` 前缀走 Bearer，
  其余走 `x-api-key`。开发平台的 key 不满足该前缀 → 走 `x-api-key` → 该端点不认 → 401。

**根本诱因**：App 的供应商列表里**根本没有 `moonshotai` / `moonshotai-cn` 两个条目**，
而 `kimi-coding` 被显示为 "Kimi For Coding"、keyHint 写着 `sk-…`。用户唯一能选的 Kimi
选项就是错的，且没有任何线索提示需要换供应商。这是**产品设计缺陷**，App 必须负责。

### 3. 修复内容

**A. `lib/providers.dart` 补入两个正确供应商**

```dart
ProviderSpec('moonshotai-cn', 'Kimi 开放平台（Moonshot 中国站）', 'sk-…',
    note: '端点 https://api.moonshot.cn/v1，按量付费。'
        '对应 platform.kimi.com 控制台创建的 key（中国站账户、余额、key 与 .ai 国际站相互隔离）。'),
ProviderSpec('moonshotai', 'Kimi 开放平台（Moonshot 国际站）', 'sk-…',
    note: '端点 https://api.moonshot.ai/v1，按量付费。'
        '对应 platform.kimi.ai 控制台创建的 key。'),
```

**B. 给 `kimi-coding` 加显式警示，消除误选**

- 显示名改为 `Kimi For Coding（订阅专用）`
- keyHint 改为「订阅 OAuth 令牌，非开放平台 key」
- note 明写「不接受开放平台 API key，请改用下面两家 Kimi 开放平台」

**C. （已在此前 phase-19 完成，本次一并受益）** 错误不再静默丢弃 —— 401 现在会渲染成
红色错误卡并给出「重新录入 Key 并重启引擎」的可执行指引，而不是显示成"没反应"。

**D. 真机验证时新发现的连带缺陷：模型列表缓存不随引擎重启失效**

现象：在引擎页把供应商从 `kimi-coding` 换成 `moonshotai-cn`、保存并重启引擎后，
聊天页的模型列表**仍只有旧的 kimi-coding 四个模型**，新供应商的 10 个 kimi 模型
一个都不出现 —— 用户会以为"换了供应商也没用"。

根因（`chat_page.dart`）：`_models` 只在 `_pickModel()` 里当 `isEmpty` 时请求一次
并永久缓存，全代码没有一处清空它。而 `get_available_models` 返回的是「**当前已配
凭证的供应商**的模型」，凭证是引擎启动时读入的 —— 所以引擎一重启，这个列表就该作废。

修复：
- `_refreshState()` 内清空 `_models`（每次状态刷新都重取）
- `initState` 中监听 `EngineService.status`，引擎启停即清空并重取
  （`dispose` 里对应移除监听）

---

## 【验收标准】

- [x] `moonshotai-cn` / `moonshotai` 出现在供应商列表，且排在 `kimi-coding` 附近便于对比
- [x] 两家 `baseUrl` 与 pi 内置定义一致（实测 `get_state.model.baseUrl` 输出 `https://api.moonshot.cn/v1`）
- [x] 假 key 实测能跑通 `set_model`，且 401 报错来自 `api.moonshot.cn`（证明路由正确）
- [x] `kimi-coding` 条目带「不接受开放平台 key」显式警示
- [x] 真机确认两家新供应商出现在下拉列表，且「订阅专用」标注与端点提示正确显示
- [x] 换供应商并重启引擎后，模型列表会刷新（缓存失效修复）
- [x] `dart analyze lib test` 零问题
- [ ] 用户用真 key 走 `moonshotai-cn` + `kimi-k2.5` 实测对话成功（**待用户回归**）
- [ ] release APK 重打并覆盖 `releases/`

## 【被什么阻塞】

无。用户只需改选供应商即可，**不需要重新申请 key**。

---

## 实测记录

假 key 走 `moonshotai-cn` / `kimi-k2-0905-preview`：

```
[RESP] get_state success=true
       data: {... "baseUrl":"https://api.moonshot.cn/v1" ...}
[RESP] get_available_models success=true
[RESP] set_model success=true
[RESP] prompt success=true
[EVT agent_start]
[EVT message_end] {... "content":[], "errorMessage":"401: {\"message\":\"Invalid Authentication\",
                   \"type\":\"invalid_authentication_error\"}", "stopReason":"error"}
[EVT agent_end]
```

结论：请求正确抵达 `api.moonshot.cn` 并返回**规范 401**（假 key 的预期结果），
说明供应商路由与凭证写入格式均正确。真 key 即可通过。

---

## 给用户的操作指引

1. 到 **设置 → 供应商**，选 **「Kimi 开放平台（Moonshot 中国站）」**（不要选 Kimi For Coding）
2. Key 填你在 `platform.kimi.com` 创建的那把（原 key 可直接复用）
3. 保存 → 到引擎页「停止」再「启动引擎」
4. 模型选 `kimi-k2.5`（支持图片）或 `kimi-k3`（1M 上下文，最强）

⚠️ 开放平台是**按量付费**，需确认账户有余额，否则会返回 `exceeded_current_quota_error`。
⚠️ 若你的 key 其实来自 `platform.kimi.ai`（国际站），请选「国际站」那条，两边 key 不通用。
⚠️ **设备上残留了一把验证用的假 key**（`moonshotai-cn` → `sk-fake-local-test-024`），
在「已配置」列表里点它的删除按钮即可移除，不影响其它凭证。
