/// 附件进对话的纯逻辑（ISSUE-028）——无 flutter 依赖，可被纯 dart 测试覆盖。
///
/// 能力边界（ISSUE-026 实测，别凭记忆改）：
/// - 图片（jpg/png/gif/webp/bmp）→ `prompt.images`（base64），模型当**视觉输入**；
/// - 纯文本/代码 → 读出内容内联进 `prompt.message`（``` 代码块 + 文件名标注）；
/// - **大文本（>64KB）不内联**（消息体爆炸），提示改走工作目录 + agent 的 read 工具；
/// - **PDF/Office/压缩包明确拒绝**（pi 无解析器，假装支持比不支持更糟）；
/// - `@file` 在 RPC 模式被 pi 显式拒绝，禁用。
library;

/// 一条待发送附件。文本内容/图片 base64 在**选取时**读取好放在这里，
/// 发送时只做组装（纯函数，见 [composePrompt]）。
class PendingAttachment {
  PendingAttachment({
    required this.name,
    required this.path,
    required this.mime,
    required this.size,
    this.textContent,
    this.base64,
  });

  final String name; // 显示用（已做文件名安全替换）
  final String path; // 已复制到私有 uploads 的路径（agent 的 read 工具可读）
  final String mime;
  final int size;
  final String? textContent; // 文本文件的内容
  final String? base64; // 图片的 base64（不含 data: 前缀）

  bool get isImage => base64 != null;

  String get sizeLabel {
    if (size >= 1024 * 1024) return '${(size / 1024 / 1024).toStringAsFixed(1)}MB';
    if (size >= 1024) return '${(size / 1024).toStringAsFixed(0)}KB';
    return '$size B';
  }
}

/// 附件体积闸口。
const maxInlineTextBytes = 64 * 1024; // 64KB：read 工具本身 50KB 截断，别塞更长的
const maxImageBytes = 6 * 1024 * 1024; // 6MB：base64 后 ~8MB，保护消息体

/// 是否按"文本内联"处理的文件类型。
bool isTextLike(String mime, String name) {
  final m = mime.toLowerCase();
  if (m.startsWith('text/')) return true;
  if (m.contains('json') || m.contains('xml') || m.contains('yaml') ||
      m.contains('javascript') || m.contains('csv')) {
    return true;
  }
  const exts = [
    '.md', '.txt', '.json', '.csv', '.log', '.yaml', '.yml', '.xml', '.html',
    '.css', '.js', '.mjs', '.ts', '.tsx', '.jsx', '.py', '.dart', '.go', '.rs',
    '.java', '.kt', '.c', '.h', '.cpp', '.hpp', '.sh', '.bat', '.ps1', '.sql',
    '.toml', '.ini', '.conf', '.env',
  ];
  final lower = name.toLowerCase();
  return exts.any(lower.endsWith);
}

/// 能否作为附件发送。返回 null = 通过；否则给出**可执行**的拒绝原因。
String? validateAttachment(String mime, String name, int size) {
  if (isTextLike(mime, name)) {
    if (size > maxInlineTextBytes) {
      return '「$name」超过 64KB，不适合整段塞进对话。'
          '请把它放进工作区目录，然后在消息里让 agent 用 read 工具读。';
    }
    return null;
  }
  if (mime.startsWith('image/') ||
      RegExp(r'\.(jpe?g|png|gif|webp|bmp)$', caseSensitive: false).hasMatch(name)) {
    if (size > maxImageBytes) {
      return '「$name」超过 6MB，base64 后消息体会过大。请先压缩或截图局部。';
    }
    return null;
  }
  final lower = name.toLowerCase();
  if (lower.endsWith('.pdf')) {
    return 'pi 无法解析 PDF（无解析器）。请转成文本/Markdown 再发。';
  }
  if (RegExp(r'\.(docx?|xlsx?|pptx?|zip|rar|7z|tar|gz)$', caseSensitive: false)
      .hasMatch(lower)) {
    return 'pi 无法解析 Office 文档与压缩包。请导出为文本/图片格式再发。';
  }
  return '暂不支持该类型（$mime）。支持：图片、纯文本/代码；PDF/Office 做不到。';
}

/// 模型（pi 模型目录条目）是否支持**图像输入**（ISSUE-093）。
///
/// 依据：`get_available_models` 每条含 `input` 列表（真机实测：`deepseek-v4-pro` = `["text"]`、
/// `deepseek-flash` = `["text","image"]`）。**缺字段或格式不符 ⇒ 保守判为不支持** ——
/// 宁可多提示一次，也不要让气泡声称「已作为视觉输入」而模型实际读不到图。
bool modelSupportsImages(Map<String, dynamic>? model) {
  final input = model?['input'];
  if (input is List) return input.map((e) => '$e').contains('image');
  return false;
}

/// 在模型目录里按 `provider` + `id` 找条目（两者都非空才匹配；找不到 ⇒ null）。
Map<String, dynamic>? findModel(
    List<Map<String, dynamic>> models, String? provider, String? id) {
  if (id == null || id.isEmpty) return null;
  for (final m in models) {
    if ('${m['id']}' != id) continue;
    if (provider != null && provider.isNotEmpty && '${m['provider']}' != provider) {
      continue;
    }
    return m;
  }
  return null;
}

/// 目录里**支持图像输入**的模型；[preferProvider] 非空时同供应商优先（一键切换更稳）。
List<Map<String, dynamic>> visionModels(
  List<Map<String, dynamic>> models, {
  String? preferProvider,
}) {
  final all = <Map<String, dynamic>>[];
  for (final m in models) {
    if (modelSupportsImages(m)) all.add(m);
  }
  if (preferProvider == null || preferProvider.isEmpty) return all;
  final same = <Map<String, dynamic>>[];
  for (final m in all) {
    if ('${m['provider']}' == preferProvider) same.add(m);
  }
  return same.isEmpty ? all : same;
}

/// 组装 prompt：返回发什么（message + images）。
/// 图片走 `images` 字段；文本包成 ``` 代码块放在用户文字**前面**。
///
/// [imagesSupported]（ISSUE-093，2026-10-10）：当前模型是否支持图像输入
/// （pi 目录 `input` 含 `image`）。**不支持时附图仍会发出，但模型看不到图**
/// （真机实测：模型只回「I can't read the image…」）⇒ 回显文案必须如实，不能再写「已作为视觉输入」。
({String message, List<Map<String, String>> images}) composePrompt(
    String text, List<PendingAttachment> files, {bool imagesSupported = true}) {
  final images = <Map<String, String>>[];
  final textParts = <String>[];
  for (final f in files) {
    if (f.isImage) {
      images.add({'type': 'image', 'data': f.base64!, 'mimeType': f.mime});
      textParts.add(imagesSupported
          ? '（附件：图片 ${f.name}，已作为视觉输入）'
          : '（附件：图片 ${f.name}——当前模型不支持图像输入，模型可能读不到这张图）');
    } else {
      textParts
          .add('文件 `${f.name}` 的内容：\n```\n${f.textContent ?? ''}\n```');
    }
  }
  final body = text.isEmpty
      ? textParts.join('\n\n')
      : textParts.isEmpty
          ? text
          : '${textParts.join('\n\n')}\n\n$text';
  return (message: body, images: images);
}
