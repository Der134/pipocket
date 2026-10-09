# ISSUE-085 F5：图像生成 / 虚拟模型 / 分类器 —— App 侧落地面 = **输出侧图片渲染**

> **状态**：✅ **已落地 + 真机 A/B 验证（2026-10-09，v1.2.5 / 194；代码 HEAD `a4bd3b8`）**。
> 闸门：`dart analyze` 0 / 逻辑测试 **30/30 文件**（`chat_reducer_test` +16 断言）/ 单包构建 / 平板覆盖安装（数据保留）/
> 截图非白 0.8383–0.9985。**A/B（同一份 pi 真实产出会话，用 F3 的 `/import` 导入）**：
> v1.2.4 只见 `Read image file [image/png]` 文本、**无图**；v1.2.5 **图片渲染** + caption `图片 · image/png · 约 1.6 KB（点图放大）`，
> 点图可放大（`InteractiveViewer`）。**零真实调用**（假 key + 设备本地 mock 让 pi 真调 `read` 读 PNG ⇒ 真实 image 块，`$0.00`）。
> 证据 `_scratch/f5-verify-2026-10-09/README.md`；交付记录 `releases/VERSIONS-v1.2.5.md`。
> **定位**：功能书 §6.1:588-592。候选名里的三件事在 pi 侧各有归属（见 §1），**App 侧真正缺失且可做的是「图片块渲染」**
> —— 输入侧早已具备（`attach.dart` → `prompt.images`），输出侧**完全没有**（`chat_reducer.dart` 只认 `text/thinking/toolCall`）。
> **硬约束**：D12 零额外 token（渲染是本地解码；验证走 L4 假 key + 本地 mock ⇒ 零真实调用）；D21 UI 冻结（**新增**渲染分支，不动既有块结构）。
> **来源**：用户 2026-10-09 选定（根 `TODO.md` §7 F5）；本机解包回源 `_scratch/pi-dist-inspect-2026-10-09/`。

---

## 1. 背景：三件事在 pi 侧的真实归属（全部回源）

| 功能书条目 | 事实 | 出处 | App 侧应做什么 |
|---|---|---|---|
| **分类器模型**（§6.1:589） | 「不出现在 `/model`，经 **codemode** `models.classify()` 使用」 | 功能书 §6.1:589；`dist/tools/…/execute.js`（`models.generateImages()`/classify 在 codemode 沙箱内） | **不可直接做**：必须在 codemode 沙箱里跑（依赖 ISSUE-081 的 `codemode` 开关 + 扩展注册的模型）；App 只**消费其结果**（图片渲染） |
| **图像模型**（§6.1:590） | `models.generateImages()` 生成、`image()` 展示 | 功能书 §6.1:590 | 同上：生成在沙箱内，**结果是图片块** ⇒ App 侧缺口 = 渲染 |
| **虚拟模型**（§6.1:591） | `pi.registerVirtualModel()` 由**扩展**注册；`route(request, ctx)` 按请求选物理模型 | 功能书 §6.1:591；`core/virtual-models.js:3-105`（`VIRTUAL_MODEL_API = "pi-virtual"`、`createVirtualModel`、`VIRTUAL_MODEL_STATE_ENTRY`） | **不可做**：App 不是扩展宿主、无法 `registerVirtualModel` ⇒ 如实登记为「上游扩展能力，本项不做」 |

### 1.2 图片块的规范形状（FACT，回源）

`{ type: "image", data: <base64>, mimeType: "image/png" }`（`read` 工具会多带 `note`）：

- `dist/tools/.../read.js:27` — `Type.Object({ type: Type.Literal("image"), data, mimeType, note })`；
  `:38` 图片文件 ⇒ `{ type:"image", data, mimeType, note: text }`；`:105` `{ type:"image", data, mimeType }`。
- `dist/core/agent-session.js:1499` — 用户附图被**规范化进 content**：`{ type:"image", data, mimeType }`。
- `dist/…/execute.js`（codemode）— `models.generateImages()` 的结果同样是该形状。
- RPC 里图片随 **message content 数组**与 **`tool_execution_end.result.content`** 到达（`modes/rpc/rpc-mode.js`）。

### 1.3 App 侧现状（缺口，FACT）

- **输入侧已具备**：`attach.dart:88-108` 组装 `prompt.images`；设置页有 `images.autoResize` / `images.blockImages`。
- **输出侧完全缺失**：`chat_reducer.dart:234-244` 的 content switch 只有 `text` / `thinking` / `toolCall`；
  `contentText()`（`:290-298`）对 List 只取 `c['text']` ⇒ **工具结果里的图片被静默丢成空字符串**
  （属「静默 no-op」家族，ISSUE-075 同族）。
- 两条路径都受影响：历史路径 `absorbMessage`（`:212-228`）与实时路径 `tool_execution_end`（`:~370`）。

## 2. 【做什么】

1. **纯层（`chat_reducer.dart`，无 Flutter 依赖 ⇒ 可直接单测）**：
   - 新增图片载体 `PiImagePart {data, mime, note}` 与 `ChatBlock.images`；
   - content 数组解析新增 `case 'image'`（独立成 `ChatBlock('image')`）；
   - 工具结果两条路径都提取图片并挂到**同一张工具卡**（`_fillToolResult(..., images:)`）；
   - **不改** `contentText()` 的文本语义（它参与用户消息回显去重，改它会制造重复气泡）——改为**在卡片渲染层**判断
     「无文本但有图片」时显示图片、不显示「无输出」。
2. **UI（`ui/chat.dart`）**：渲染图片块与工具卡图片 —— `Image.memory`（限高、圆角）、
   **解码失败/超限可见**（不静默）、点击放大（`InteractiveViewer` 对话框）；caption 显示 MIME 与字节数。
   尺寸护栏：base64 解码前估算，超 **8 MB** 只显示说明不渲染（防 OOM，与 `attach.dart` 的 6 MB 上限同族）。
3. **如实登记不可做面**（写入本 issue + MEMORY）：分类器/图像生成 = codemode 沙箱内能力；虚拟模型 = 扩展 API。
4. **验证（零真实调用，复用 L4 方法）**：设备本地 OpenAI 兼容 mock 让 pi **调 `read` 工具读一张 PNG** ⇒
   会话文件里出现**真实** image 块 ⇒ 用 F3 的 `/import` 导入 App。
   **A/B**：v1.2.4（旧）看不到图 / v1.2.5（新）渲染出图 —— 同一 fixture、同一路径。
5. 逻辑测试（`chat_reducer_test.dart` 扩断言）+ 闸门 + 真机 + 文档。

## 3. 【验收标准】

- [x] 纯层：content 数组里的 `{type:'image'}` 生成图片块（data/mime/note 逐字段）；工具结果里的图片挂到同一张卡
- [x] 纯层：**不改** `contentText()` 文本语义（用户回显去重不受影响）——断言既有行为不回归
- [x] 真机 A/B：同一份含图片的会话，**v1.2.4 不显示图片**、**v1.2.5 显示图片**（截图对照）
- [x] 真机：图片可见且带 MIME/字节 caption；点击可放大
- [x] 失败可见：坏 base64 / 超限图片 ⇒ 卡片上有明确说明（不静默空白；渲染层 errorBuilder + tooLarge 分支）
- [x] `dart analyze` 0；逻辑测试全绿；单包构建 + 覆盖 `releases/` + 平板装机 + 截图非白 > 0
- [x] 分类器 / 虚拟模型的「不可做」结论写进本文档与 MEMORY（不得写成已实现）

> 未勾选项：无。**未验证项**见 §4（codemode 内图像生成/分类器端到端、大图解码性能、虚拟模型条目显示、手机侧装机、
> 实时路径真机）——**不计入 PASS**。

## 4. 未知 / 残余

- [ ] **codemode 内 `models.generateImages()` 端到端未验证**：需要 codemode 开启 + 一个真实的图像模型凭证
      （会产生计费）⇒ 本项只验证「图片块到达 App 后能被渲染」这一环。
- [ ] 大图（>1 MB）解码性能与内存未量化；本项用 8 MB 硬门槛兜底。
- [ ] 虚拟模型在会话里的 `model_change`/`pi.virtual-model-state` 条目的 App 显示未做（无法注册即无法产生真样本）。

## 5. 证据

- 形状与归属：`dist/tools/.../read.js:27,38,105`、`dist/core/agent-session.js:1499`、
  `dist/core/virtual-models.js:3-105`、`dist/…/execute.js`；功能书 §6.1:588-592。
- App 侧缺口：`app/lib/chat_reducer.dart:212-228,234-244,290-298`（+实时路径 `tool_execution_end`）、
  `app/lib/attach.dart:88-108`（输入侧已具备）。
- 方法脚手架：`_scratch/codemode-activation-probe-2026-10-09/mock_openai.mjs`（L4：假 key + 本地 mock）。
