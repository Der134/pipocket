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

- [ ] 「＋」按钮 → SAF 选择器能选到文件，取消不报错
- [ ] 选 **png/jpg** → 发出去后 `prompt.images` 带 base64，模型能描述图片内容（**真机实测**）
- [ ] 选 **.md / .txt / .json** → 内容以代码块形式进消息，模型能引用其中内容（**真机实测**）
- [ ] 选 **PDF** → UI 明确提示「pi 无法解析 PDF，请转成文本」，不假装成功
- [ ] 待发送 chip 可删除；发送后清空
- [ ] 流式中发送（steer / followUp）带图片也能成功
- [ ] 超限文件被拦截并给出可读原因
- [ ] `dart analyze` 零问题；真机验证

## 被什么阻塞

- **工作目录写死的问题（ISSUE-026）会限制"大文件走 read 工具"这条路径** ——
  `_cwd = support.path`（App 私有目录），用户没法把文件放进工作目录。
  但 `<filesDir>/uploads/` 与 cwd 同源，**agent 的 `read` 工具可以直接读到**，
  所以本 issue 不依赖 ISSUE-026 就能做。
- 图片通道需要 `prompt.images` —— ISSUE-006 批次2 已实测过该字段，
  但没有端到端跑通"图片进 → 模型描述出"，所以验收项 2 必须真机实测。

## 优先级

**P1**。这是用户明确问到的能力，且是实现成本可控（一个 MethodChannel + 一个按钮 + 分流逻辑）。

## 事实依据（别凭记忆改）

- ISSUE-026：`bash` / `prompt.images` 的实测记录与命令全集。
- `_scratch/probe-bash-file.mjs`：可复现的 bash 注入探测脚本。
- pi 源码 `dist/bundle/chunks/chunk-JVUZSMYM.js`：
  `bash` 的 `excludeFromContext`、`read` 工具的 images-as-attachments 说明、
  `@file` 在 RPC 下的拒绝逻辑。
