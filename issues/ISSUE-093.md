# ISSUE-093 — 当前模型不支持图像输入时，App 仍允许附图发送（静默降级，仅由模型口头兜底）

> 立项：2026-10-10（批次 A 真实付费 API 验证时实测发现，平板 v1.2.15 / 204）。
> 状态：✅ **已修复 + 真机验证（2026-10-10，v1.2.16 / 205；用户拍板方案 A）** —— 附图时按模型 `input` 能力提示 + 一键切视觉模型。
> 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §3 + `shots/pa3b_02_reply.png`（失败）/ `shots/pa4_01_reply.png`（成功）。

## 0【结论（2026-10-10 修复，方案 A）】

| 项 | 处置 | 落点 |
|---|---|---|
| 能力判据 | 纯函数 `modelSupportsImages`（读目录 `input` 含 `image`；**缺字段 ⇒ 保守判不支持**）、`findModel`、`visionModels`（同 provider 优先） | `attach.dart` |
| 附图闸口 | **图片**附件在体积/类型校验后、入待发送列表前弹 `piSheet` 三选一：**切换到 <provider/id>（支持图像）** / 仍然添加 / 取消；切换走 `set_model` + 回读 `get_state` | `chat_page.dart` `_pickAndAttach` / `_guardImageCapability` |
| 文案如实 | `composePrompt(..., imagesSupported: …)`：不支持时写「（附件：图片 X——当前模型不支持图像输入，模型可能读不到这张图）」 | `attach.dart` / `chat_page.dart` |
| 测试 | `attach_test` +21 断言；新增 `vision_fallback_test` 20 条接线契约（逻辑测试 **35/35**） | `app/test/logic/` |

**真机验证（FACT，v1.2.16）**：① v4-pro + 附图 ⇒ 弹窗（标题「当前模型不支持图像输入」+ 正文 + 三选项）`shots/pb1_01_dialog.png`；
② 取消 ⇒ 不添加；③ 点「切换到 deepseek/deepseek-flash」⇒ 模型键已切且附件保留；④ 发送 ⇒ 回复**图内唯一串 `PA3VISIONOK`**（≈$0.001）。
**残余**：目录取不到（离线/无凭证）时按「支持图像」处理 ⇒ 不提示（未构造该场景）。

---

## 1【做什么】

**现象（FACT）**：当前会话模型为 `deepseek · deepseek-v4-pro`（目录 `input:["text"]`，**不支持图像**）时：
`+` 附图 → 附件芯片正常 → 发送 → 用户气泡显示 `（附件：图片 pa3pic.png，已作为视觉输入）`（**单条**气泡，ISSUE-088 不回归），
但**图片并未进入模型可见输入**，模型只能回「I'm sorry, but I can't read the image—the image wasn't actually included in a form I can access…」。
切到 `deepseek-flash`（`input:["text","image"]`）后同一图片重发即正常（回复图内唯一串 `PA3VISIONOK`）。

**缺口**：App **已经知道**每个模型的 `input` 能力（`get_available_models` 的 `input` 字段，模型选择器/目录页都读过），
但**附图时不校验**、**发送前不提示**、气泡文案还写「已作为视觉输入」——与事实不符。

候选处置（择一或组合）：

- **A（推荐）**：`+` 附图时按当前模型的 `input` 能力**提示并给出动作**——「当前模型 `X` 不支持图像输入，已附图可能导致模型看不到图」
  + 一个「切换到支持图像的模型」按钮（列出该 provider 下 `input` 含 `image` 的模型）。
- **B**：发送前拦截（确认框），仍允许强发。
- **C**：只改文案（气泡写「已附图（当前模型可能无法读取）」），不阻断不改流程。
- **D**：保持现状，写进 `TROUBLESHOOTING.md` 让用户自查。

## 2【验收标准】

- [ ] 选定方案后：在同一对话里（模型 = 文本模型）附图，**用户能在发送前得知**「此模型读不到图」，且能看到**一键切换到视觉模型**的入口（A）或明确确认（B）。
- [ ] **不回归**：模型支持图像时（如 `deepseek-flash`）附图发送仍一次成功（图内唯一串可被复述）；附件气泡仍**单条**（ISSUE-088）。
- [ ] 文案与事实一致：不再在文本模型下声称「已作为视觉输入」。
- [ ] 闸门：`dart analyze` 0 + 逻辑测试全绿（新增纯函数/契约断言：由模型 `input` 能力推导「是否支持图像」）+ 单包构建 + 装机 + 真机 A/B。
- [ ] 成本：仅需 1–2 次真实视觉调用（≈$0.005，用户已允许付费验证）。

## 3【被什么阻塞】

- **阻塞 = 需要用户拍板选处置方案**（A/B/C/D）；代码侧无技术阻塞。
- 依赖信息（已具备）：模型能力字段来自 pi `get_available_models`（`input: ["text","image"]`，v1.2.9 真机已取回 35 个模型的能力矩阵）；
  附件与气泡渲染在 `chat_page.dart`（`_pickAndAttach` / `PendingAttachment`）与 `PiChatTopBar`/气泡；模型选择在 `PiChatTopBar` 的模型键。
