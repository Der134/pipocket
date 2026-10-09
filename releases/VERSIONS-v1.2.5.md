# PiPocket 交付版本清单 — v1.2.5 (194)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 23:4x。
> 本批 = **F5 输出侧图片渲染**（ISSUE-085）：`read` 读图片文件 / 工具结果里的 image 块 / 消息内容里的 image 块
> ⇒ 工具卡与消息流**渲染出图**（此前被静默丢弃）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.5 / 194** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.5-arm64-release.apk` |
| 体积 | **72,280,826 B** |
| sha256 | `70440E1ECF9D3A0FE2C371A31BEFA862EC3E3BC29A7849C7579F1C04AE5D9F5F` |
| 上一版（交付） | v1.2.4 72,248,402 B sha256 `6536A7FF…73FCC4` ⇒ **不同**（+32,424 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.5/194，**数据保留**）；**手机 PMA110 本轮未接入** |
| 代码基线 | HEAD **`a4bd3b8`**（`feat(chat): F5 输出侧图片渲染…`）——构建先行、提交紧随，`app/lib` 逐字节一致 |

## 2. 变更（ISSUE-085 F5）

### 2.1 功能书三件事的真实归属（回源定范围）

| 条目 | 事实 | App 侧处置 |
|---|---|---|
| 分类器模型（§6.1:589） | 「不出现在 `/model`，经 **codemode** `models.classify()` 使用」 | **不做**：在 codemode 沙箱内（依赖 ISSUE-081 的开关 + 扩展注册的模型） |
| 图像模型（§6.1:590） | `models.generateImages()` 生成、`image()` 展示 | **只消费结果**：生成在沙箱内，落到 App 的就是 image 块 |
| 虚拟模型（§6.1:591） | `pi.registerVirtualModel()` 由**扩展**注册；`route()` 按请求选物理模型 | **不做**：App 不是扩展宿主（`core/virtual-models.js:3-105`） |

⇒ **App 侧真正的缺口 = 输出侧图片渲染**（输入侧 `prompt.images` 早已具备）。

### 2.2 代码

- **`app/lib/chat_reducer.dart`**（纯 Dart，可直接单测）：
  - 新增 `PiImagePart {data, mime, note}` + `approxBytes` / `tooLarge`（8 MB 护栏）与 `ChatBlock.images`；
  - content 数组解析新增 `case 'image'`（独立成块）；**工具结果两条路径**（历史 `absorbMessage` + 实时
    `tool_execution_end`）都提取图片并挂到**同一张工具卡**；
  - `contentText()` **刻意不改**：它参与用户消息**回显去重**，加 `[图片]` 占位会导致带图消息重复气泡（单测已锁）。
- **`app/lib/ui/chat.dart`**：新增 `PiImageStrip`（`Image.memory` 限高、圆角、**失败/超限可见**、
  点图放大 `InteractiveViewer`、caption 显 MIME 与字节数）；`PiToolCallCard` 增 `images`（**折叠态也显示**）。
- **`app/lib/chat_page.dart`**：块分派新增 `'image'`；工具卡传 `images`；用户气泡补渲染附图
  （pi 会把附图规范化进 content：`core/agent-session.js:1499`）。
- **`app/test/logic/chat_reducer_test.dart`**：+16 断言。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 30/30 文件全绿（chat_reducer_test 扩 16 断言）    ✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2 新规）
装机                → 平板 Success；versionName=1.2.5 / versionCode=194 ✅
真机验页            → 非白比 0.8383–0.9985（3 张）                     ✅
A/B（同一会话）     → v1.2.4 只见 `Read image file [image/png]` 文本、**无图**；v1.2.5 **图片渲染** + caption + 放大 ✅
设备还原            → 探针会话删除（用户会话逐条仍在）、`/sdcard` fixture 删除、工作区切回、mock kill ✅
```

## 4. 本轮确立的口径

- **零真实调用拿到「真实图片块」的方法（可复用）**：假 key + 设备本地 OpenAI 兼容 mock，**让 pi 真的调 `read` 工具读一张 PNG**
  ⇒ pi 落盘的会话文件里就有真实 image 块；再用 App 自己的能力（F3 的 `/import`）把它导进来做 **A/B**。
  全程 `$0.00`、不触网。脚手架 `_scratch/f5-verify-2026-10-09/mock_read_image.mjs`（复用 `codemode-activation-probe` 的 mock 基座）。
- **图片块规范形状**：`{ type:"image", data:<base64>, mimeType:"image/png", note? }`
  （`dist/tools/…/read.js:27,38,105`；用户附图规范化 `core/agent-session.js:1499`）。
- **渲染护栏**：>8 MB 不解码只说明（输入侧 `attach.dart` 上限 6 MB，同族）；坏 base64/解码失败给错误行 —— **不静默空白**。

## 5. 遗留（如实）

① **codemode 内 `models.generateImages()` / `models.classify()` 端到端未验证**（需 codemode 开启 + 真实图像模型凭证 ⇒ 计费）；
   本项只验证「image 块到达 App 后被正确渲染」这一环；
② 大图（>1 MB）解码性能/内存未量化（用 8 MB 硬门槛兜底）；
③ 虚拟模型相关的会话条目（`model_change` / `pi.virtual-model-state`）显示未做（无法注册 ⇒ 无真样本）；
④ 手机侧装机未验；
⑤ 本轮未做「实时路径」真机验证（A/B 走的是**导入历史**路径；实时路径由单测覆盖 —— 两条路径共用同一 `ChatBlock.images` 模型）。

## 6. 证据

- 真机：`_scratch/f5-verify-2026-10-09/README.md`（方法 6 步 + 会话 entry 一览 + A/B 对照 + 3 张截图非白比 + 设备还原 + 4 条发现）
  - `f5session.jsonl`（pi 真实产出，10,365 B）、`f5pic.png`（1,675 B）、`mock_read_image.mjs`（3,082 B）
- 源码回源：`dist/tools/…/read.js:27,38,105`、`dist/core/agent-session.js:1499`、`dist/core/virtual-models.js:3-105`；
  功能书 §6.1:588-592；`_scratch/pi-dist-inspect-2026-10-09/`
- App 侧：`app/lib/chat_reducer.dart`、`app/lib/ui/chat.dart`、`app/lib/chat_page.dart`、
  `app/test/logic/chat_reducer_test.dart`
