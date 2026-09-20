# ISSUE-022 真实 key 在线回归（打破"无 key 不能验"僵局）

## 做什么

当前所有剩余验收项都被同一条阻塞卡住：设备上 App 数据是空白的，没有有效 API key，
引擎虽能起但拿不到模型 → fork / compact / steer / 设置页 RPC 全部无法回归。

本 issue 把「造出一次可靠的真实在线会话」当成独立工程来做，一次解决：

1. **key 注入通道**：在设置页凭证录入之外，补一个「从剪贴板导入」或
   `adb push auth.json` 的调试通道，避免在平板上手打 40 位 key。
2. **首次启动引导修复**：全新安装后直接点「启动引擎」静默不生效（需先点「安装引擎资产」）。
   在引擎页加状态机提示：未解压 → 按钮置灰并提示；已解压 → 可点。消灭这个静默失败。
3. **模型 chip "unknown" 修复**：`get_state` 在无有效凭证时返回 `model.id=unknown`。
   有 key 后若仍 unknown，需在 App 侧回退显示 `defaultProvider/defaultModel` 或「未配置模型」，
   不能把 unknown 直接甩给用户。
4. **一次性回归清单**（有 key 后跑）：
   - fork（长按用户消息）→ `get_state.sessionFile` 变化且历史正确
   - clone 非空会话 → 列表多一条同内容会话
   - compact → 返回 `tokensBefore` / `estimatedTokensAfter`
   - 流式中 steer / followUp → 插入生效且消息不重复
   - 设置页 steeringMode / followUpMode 引擎在线时 RPC 即时生效
   - 模型 chip 显示真实模型名

## 追加发现（2026-09-20 18:50）：错误被静默丢弃 —— 本 App 最严重的 bug

用户报「kimi 无法对话、deepseek 可以」。查下来**不是 kimi 的问题，也不是 key 的问题**。

### 根因

用假 key 在本地 pi（同一份 pi.tgz）跑 RPC，实测到失败时 pi 发的是：

```json
{"type":"message_end","message":{"role":"assistant","content":[],
 "stopReason":"error",
 "errorMessage":"401 {\"error\":{\"message\":\"The API Key appears to be invalid...\"}}"}}
```

**`content` 是空数组，错误在 `errorMessage` 里。** 而 `_absorbMessage` 收尾是
`if (msg.blocks.isNotEmpty) _msgs.add(msg)` —— content 空 → blocks 空 → **整条错误被丢弃**，
UI 上什么都不显示。用户看到的就是"发出去了、没反应"。

**这个 bug 与供应商无关**：任何供应商的 401/402/429/500/网络错误全都会被吞掉。
deepseek 能用只是因为它没出错；kimi 第一条也回了（"Hi! What can I help you with today?"），
第二条触发错误后被吞 → 表现成"无法对话"。

### 修复（phase-19）

- `message_end` 分支：检测 `errorMessage != null || stopReason == 'error'`，
  构造 `error` 块而不是走 `_absorbMessage`（后者会丢空 content）。
- `_friendlyError()`：把裸 HTTP 错误翻译成可执行的下一步（401→重录 Key 并重启引擎、
  402→充值、429→稍后重试、5xx→换供应商、超时→查网络/Base URL）；
  **原始错误文本一律附在末尾**，不吞掉。
- 新增 `_ErrorCard` 渲染错误块。

### 排除项（已实测，非问题）

- kimi 端点 `https://api.kimi.com/coding` **可达且正常**（curl 假 key 返回规范的错误 JSON）。
- pi 内置 `kimi-coding` 供应商定义完整（`models.generated.js` + `providers/kimi-coding.js`），
  凭证解析走 `envApiKeyAuth`（`credential.key` 存在即直接用，不强制 env 变量名），
  App 写的 `{"type":"api_key","key":"..."}` 格式**正确**。
- `forceAdaptiveThinking`（kimi 模型的 compat 标记）只在开启 reasoning 时才生效，
  与"思考档位 off"不冲突，不是原因。
- `assets/engine/models-store.json` 只有 deepseek 条目，但它是**缓存**不是白名单，
  pi 不从它过滤供应商（实测 `get_available_models` 能返回 kimi 模型）——不是原因。

## 验收标准

- [x] 设置页可从剪贴板粘贴 key 并保存（「剪贴板」按钮；兼容纯 key / `export K=` / 带引号 / 裁剪空白，多行或空值给明确提示）
- [x] 全新安装 → 引擎页有明确引导，不会出现"点了没反应"
      （状态显示「引擎未就绪」+ 黄色提示条 + 「启动引擎」置灰 + 「安装引擎资产」按钮提到主卡片；
      安装中显示「已解压 N 个文件…」，完成后自动恢复可启动）
- [x] 录入真实 key 并重启引擎 → 模型 chip 不再显示 unknown
      （unknown 时回退显示 `defaultProvider/defaultModel` + 「（未生效）」后缀；
      无配置则显示「未配置模型」；模型选择弹层说明根因并指引去引擎页录 key）
- [ ] 上述 6 项在线回归全部 PASS 并回填 ISSUE-012 / ISSUE-013（**仍需真实 key**）
- [x] dart analyze 零问题；真机回归（phase-18 release，Xiaomi Pad 7S Pro）

## 被什么阻塞

**外部输入：用户需提供一个可用的 API key**（或确认走哪家免费/试用端点）。

第 1~3 项已完成（phase-18 commit），第 4 项回归必须在 key 到位后执行。

