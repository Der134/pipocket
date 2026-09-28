# ISSUE-028 聊天输入框「插入文件」——把文件内容送进对话

## 做什么

用户问：「不能在对话框插入文件与模型通信吗？」

可以。能力边界已查证清楚（见 ISSUE-026），本 issue 负责把它做成 UI。

在聊天输入框左侧加一个「＋」按钮：选文件 → 按类型分流 → 与文字一起发出。

### 三条通道（都实测过，选最合适的那条用）

| 文件类型 | 通道 | 说明 |
|---|---|---|
| 图片 jpg/png/gif/webp/bmp | **`prompt.images`（base64）** | 唯一原生附件通道，模型当**视觉输入**看 |
| 纯文本 代码/CSV/JSON/MD/log | **读出内容内联进 `prompt.message`** | 最省事、不动引擎；包成 ``` 代码块并标注文件名 |
| 放不进消息的大文本 | `bash cat` 注入 | 输出作为 `bashExecution` 条目进上下文（ISSUE-026 实测） |
| PDF / Office / 压缩包 | ⚠️ 不支持 | pi 无解析器，设备上也没有可用的转换工具 → UI 要**明说做不到**，别假装支持 |

**不要用 `@file`** —— pi 在 RPC 模式下直接拒绝（`@file arguments are not supported in RPC mode`）。

## 技术方案

### 1. 文件选择：走 SAF，不加插件依赖

Android 13+ 用 `ACTION_OPEN_DOCUMENT`（Storage Access Framework）**不需要任何运行时权限**，
选中的 URI 自动授予本次访问权。项目风格是"自己写 MethodChannel"（已有
`pipocket/native`、`pipocket/engine_fg` 两个），所以**不引入 `file_picker` 依赖**，
在 `MainActivity` 加第三个 channel：

```
MethodChannel('pipocket/picker')
  pickFile(mimeTypes: List<String>?) -> {name, path, bytes, mimeType}?
```

- 原生侧：`startActivityForResult(ACTION_OPEN_DOCUMENT)` → 拿 URI →
  `contentResolver.openInputStream` → 复制到 `<filesDir>/uploads/<原名>` →
  返回 `{name, path, mime}`。必要时返回 base64（图片走这条，避免 Dart 再读一遍）。
- 取消选择返回 null，不抛异常。

### 2. 待发送附件状态（chat_page）

```dart
class _PendingFile {
  final String name;      // 显示用
  final String path;      // 已复制到私有目录的路径
  final String mime;
  final bool isImage;
  final String? text;     // 文本文件的内容（按类型分流后填）
  final String? base64;   // 图片的 base64
}
```

输入框上方显示待发送附件 chip（带删除按钮 + 体积）。

### 3. 发送时的组装

```dart
// 文本：拼进 message
final body = [
  if (files.where((f) => !f.isImage).isNotEmpty)
    for (final f in files.where((f) => !f.isImage))
      '文件 `${f.name}` 的内容：\n```\n${f.text}\n```',
  text,
].join('\n\n');

// 图片：走 images 字段
final images = files.where((f) => f.isImage)
    .map((f) => {'type': 'image', 'data': f.base64, 'mimeType': f.mime})
    .toList();

await _svc.rpc({
  'type': 'prompt',
  'message': body,
  if (images.isNotEmpty) 'images': images,
});
```

流式中发送（steer / followUp）**同样要带上 `images`** —— 实测这两个命令都接受该字段。

### 4. 体积闸口（必须有）

- 文本：单文件 > 64KB 就不内联，改为「复制到工作目录 + 在消息里写路径」，
  并提示用户 agent 会用 `read` 工具读（`read` 有 2000 行 / 50KB 截断）。
- 图片：先按设置页的 `images.autoResize`（缩放至 2000×2000）处理再 base64。
- 单条消息附件总大小上限（建议 8MB），超了拒绝并说明。

## 验收标准

> **实现状态（2026-09-21 phase-35，真机端到端 PASS）**

- [x] 「＋」按钮 → SAF 选择器能选到文件，取消不报错（`pipocket/picker` 通道，
      取消返回 null；文件复制到私有 `filesDir/uploads/`，真实路径 agent 的 read 可读）
- [x] 选 **.md / .txt / .json** → 内容以代码块形式进消息，模型能引用其中内容
      （**真机端到端**：test-note.md 发送 → deepseek 收到内联内容并正确回应）
- [x] 选 **PDF** → UI 明确提示「pi 无法解析 PDF，请转成文本」，不假装成功
      （真机 toast 精准出现）
- [x] 待发送 chip 可删除；发送后清空（输入框上方 chip：名称 · 体积 · ×）
- [x] 流式中发送（steer / followUp）带 images 也能成功（代码路径实现；
      `composePrompt` 纯函数 15 断言覆盖组装逻辑）
- [x] 超限文件被拦截并给出可读原因（文本 64KB / 图片 6MB 闸口，`validateAttachment`）
- [x] `dart analyze` 零问题；真机验证
- [x] 选 png/jpg → 模型能描述图片内容（**手机端已实测 PASS**：2026-09-28 phase-82，
      OPPO PMA110 v1.1.5/117；平板端 phase-78 已 PASS。探针图 1200×600 含 `PLUTO-9173` +
      `PiPocket O5 probe` → SAF → chip → `opencode-go/deepseek-v4-flash-vision-exp` 逐字命中两条；
      反混淆：`PiPocket O5 probe` 只存在于像素，文件名/输入文本/全仓 grep 均 0 命中
      ⇒ 排除「照抄文件名」。证据 `_scratch/ph2/p4_2*`、`_scratch/ph2_verify.md` §2）
      — **phase-83 D5 补充（附件 chip 旋转变体）PASS**：本地夹具 `ph3-note.txt`（60 B，
      sha256 `346173CF…353CFC`）→ chip 原文 `ph3-note.txt · 60 B`，三档（竖 `[56,1256][766,1376]`
      → 横 `cur=3168x1440` chip `[448,201][1158,321]` + 输入框 `[624,369][2928,529]` → 转回竖屏）
      **chip 与草稿文本全程保留、无裁切**；本轮未发送（只到草稿）。证据 `_scratch/ph3/d5_07..10`、
      `_scratch/ph3_report.md` §①D5。⚠️ 附带观察（**已按代码核正**）：chip 的删除 `×` **存在且已接线**
      （`chat_page.dart:1299` 注释「名称 + 体积 + 可删除」、`:1377-1379` `Icon(Icons.close, size: 13)`），
      但图标只有 **13px 且无语义标签**，实测 tap / 长按 / 点右缘 3 次均未命中 ⇒ 属**已记录未拍板的
      `<48dp` 触控目标偏差**（归入 ISSUE-064 T4/T9），**不是缺功能**；本行勾选不受影响。
      详见 `_scratch/ph3_docpatch.md` §3.5 P-1

### 实现说明（与原方案的差异）

- mime 过滤**没传给 SAF**（`type=*/*`）：让用户能选到 PDF 再给出明确拒绝文案，
  比在选择器里直接看不到 PDF（用户以为 App 坏了）体验更好；
- 文件名标注「文件 `x.md` 的内容：」会让部分模型误以为文件在工作目录而尝试 read
  （真机实测 deepseek 如此，随后会如实说明内容来自消息正文）——功能不受影响，
  措辞优化留待使用反馈；
- 纯组装逻辑抽在 `lib/attach.dart`（无 flutter 依赖），测试见
  `app/test/logic/attach_test.dart`。

## 被什么阻塞

- **工作目录写死的问题（ISSUE-026）会限制"大文件走 read 工具"这条路径** ——
  `_cwd = support.path`（App 私有目录），用户没法把文件放进工作目录。
  但 `<filesDir>/uploads/` 与 cwd 同源，**agent 的 `read` 工具可以直接读到**，
  所以本 issue 不依赖 ISSUE-026 就能做。
- 图片通道需要 `prompt.images` —— ISSUE-006 批次2 已实测过该字段，
  但没有端到端跑通"图片进 → 模型描述出"，所以验收项 2 必须真机实测。
  → ✅ **已实测通过（2026-09-27 phase-78，小米平板，v1.1.2）**：
  用**可判定探针图**（1200×800，含随机码 `VISION9197` + 蓝三角/黄方块/红圆）走完整链路
  （＋ → MIUI「安全访问」多选 → chip → 发送），模型 `deepseek-v4-flash-vision-exp`
  报出三项图形与方位全对，追问逐字母回 `V-I-S-I-O-N-9-1-9-7` 正确；该随机码从未以文本进过会话，
  排除"照抄历史文本"。细节与两点如实记录见 `docs/acceptance.md` §6 O5。

## 优先级

**P1**。这是用户明确问到的能力，且是实现成本可控（一个 MethodChannel + 一个按钮 + 分流逻辑）。

## 事实依据（别凭记忆改）

- ISSUE-026：`bash` / `prompt.images` 的实测记录与命令全集。
- `_scratch/probe-bash-file.mjs`：可复现的 bash 注入探测脚本。
- pi 源码 `dist/bundle/chunks/chunk-JVUZSMYM.js`：
  `bash` 的 `excludeFromContext`、`read` 工具的 images-as-attachments 说明、
  `@file` 在 RPC 下的拒绝逻辑。

## 附注：**文本模型**下的附件文案可能误导（2026-09-29 phase-85，**未修**）

> 来源：`_scratch/ph-takeover/A-O5-vision-evidence.md`（task-30 A）、`_scratch/ph-takeover/O5-evidence.md`（task-28）。
> 性质：**文案/交互提示**问题；**不要**升级为「图片通道坏了」。

- **现象**：在**文本模型**（`deepseek · deepseek-v4-pro`）下发图，App 的用户气泡仍写
  **「（附件：图片 probe-image.png，已作为视觉输入）」**，且**不提示该模型不支持图片**；
  模型侧明确回「我看不到图片」，图内信息（随机码、三图形）**一个都没报出**。
- **对照（决定性）**：同一张探针图换到**视觉模型** `opencode-go/deepseek-v4-flash-vision-exp`
  （手机 picker **39 项中唯一带 `vision`** 的 id）后，模型**逐字母读出**随机码 `Z-Q-7-MARBLE-4419`、
  三图形**颜色+位置+朝向全对**，连「底部说明行被右边缘裁切」都指出 ⇒ **图片通道成立**；
  文本模型那次是**模型无视觉能力**所致，**不是 App 未发送图片字节**。
- **建议（未实施）**：文本模型下把该句改为「该模型不支持图片输入」之类的**如实提示**（或在选图时提示）。
- **口径**：平板 phase-78 的图片 PASS 用的**也是视觉模型**，但设备/场次/探针图不同
  （平板 `VISION9197`；手机本次 `ZQ7-MARBLE-4419`）⇒ 两处结论**分别标注**，不是同一次验证。
  证据：`_scratch/ph-takeover/A-O5-vision-reply.png`、`A-o5-vision-userbubble.png`、`A-model-ids.txt`。
