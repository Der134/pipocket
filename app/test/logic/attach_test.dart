// ISSUE-028 正式逻辑测试：附件闸口与 prompt 组装（composePrompt / validateAttachment 真实现）。
//
// 运行：dart run app/test/logic/attach_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/attach.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

void main() {
  // ── validateAttachment 闸口 ─────────────────────────────────────────
  check(validateAttachment('image/png', 'a.png', 100) == null, '小图片放行');
  check(validateAttachment('', 'a.jpg', 100) == null, '无 mime 按扩展名识别图片');
  check(validateAttachment('text/plain', 'a.txt', 100) == null, '文本放行');
  check(validateAttachment('application/json', 'a.json', 100) == null, 'json mime 放行');
  check(validateAttachment('', 'a.dart', 100) == null, '代码扩展名放行');

  final bigText = validateAttachment('text/plain', 'big.log', 65 * 1024);
  check(bigText != null && bigText.contains('64KB') && bigText.contains('read'),
      '大文本拒绝并指路 read 工具', bigText ?? '');
  final bigImg = validateAttachment('image/png', 'big.png', 7 * 1024 * 1024);
  check(bigImg != null && bigImg.contains('6MB'), '大图片拒绝', bigImg ?? '');
  final pdf = validateAttachment('application/pdf', 'a.pdf', 100);
  check(pdf != null && pdf.contains('PDF'), 'PDF 明确拒绝（不假装支持）', pdf ?? '');
  check(validateAttachment('', 'a.docx', 100) != null, 'docx 拒绝');
  check(validateAttachment('', 'a.zip', 100) != null, '压缩包拒绝');
  check(validateAttachment('application/octet-stream', 'a.bin', 100) != null,
      '未知类型拒绝');

  // ── composePrompt 组装 ─────────────────────────────────────────────
  {
    final files = [
      PendingAttachment(name: 'img.png', path: '/u/img.png', mime: 'image/png',
          size: 10, base64: 'aGk='),
      PendingAttachment(name: 'a.md', path: '/u/a.md', mime: 'text/markdown',
          size: 10, textContent: '# 标题'),
    ];
    final c = composePrompt('帮我看看', files);
    check(c.images.length == 1 &&
        c.images[0]['type'] == 'image' &&
        c.images[0]['data'] == 'aGk=' &&
        c.images[0]['mimeType'] == 'image/png', '图片进 images 字段');
    check(c.message.contains('文件 `a.md` 的内容：\n```\n# 标题\n```'), '文本包成代码块');
    check(c.message.indexOf('附件：图片') < c.message.indexOf('文件 `a.md`'),
        '各附件按加入顺序拼接');
    check(c.message.endsWith('帮我看看'), '用户文字在附件内容之后');
    check(c.message.contains('img.png'), '图片在 message 里有占位标注');
  }
  {
    // 只有附件、无文字
    final c = composePrompt('', [
      PendingAttachment(name: 'a.txt', path: '/u/a.txt', mime: 'text/plain',
          size: 5, textContent: 'hello'),
    ]);
    check(c.images.isEmpty && c.message.contains('hello'), '仅附件也可发送');
    // 只有文字、无附件
    final c2 = composePrompt('纯文字', const []);
    check(c2.message == '纯文字' && c2.images.isEmpty, '无附件时原样透传');
  }

  // ── ISSUE-093：模型图像能力 + 如实文案 + 一键切换候选 ────────────────
  {
    // 目录条目形状取自真机 `get_available_models`（v1.2.9 取回 35 个模型）
    final v4pro = <String, dynamic>{'provider': 'deepseek', 'id': 'deepseek-v4-pro', 'input': ['text']};
    final flash = <String, dynamic>{'provider': 'deepseek', 'id': 'deepseek-flash', 'input': ['text', 'image']};
    final kimi = <String, dynamic>{'provider': 'moonshotai-cn', 'id': 'kimi-k3', 'input': ['text', 'image']};
    final noInput = <String, dynamic>{'provider': 'x', 'id': 'y'};
    final badInput = <String, dynamic>{'provider': 'x', 'id': 'z', 'input': 'text'};

    check(!modelSupportsImages(v4pro), 'input=["text"] ⇒ 不支持图像');
    check(modelSupportsImages(flash), 'input 含 image ⇒ 支持图像');
    check(!modelSupportsImages(noInput), '缺 input ⇒ 保守判为不支持');
    check(!modelSupportsImages(badInput), 'input 非列表 ⇒ 保守判为不支持');
    check(!modelSupportsImages(null), '空条目 ⇒ 不支持');

    final models = [v4pro, flash, kimi];
    check(findModel(models, 'deepseek', 'deepseek-flash') == flash, 'findModel 按 provider+id 命中');
    check(findModel(models, 'deepseek', 'kimi-k3') == null, '同 id 异 provider ⇒ 不误命中');
    check(findModel(models, null, 'kimi-k3') == kimi, 'provider 缺省时按 id 命中');
    check(findModel(models, 'deepseek', '') == null, '空 id ⇒ null');
    check(findModel(models, 'deepseek', 'nope') == null, '无此模型 ⇒ null');

    final v1 = visionModels(models, preferProvider: 'deepseek');
    check(v1.length == 1 && v1[0]['id'] == 'deepseek-flash', '同 provider 优先返回本家视觉模型');
    final v2 = visionModels(models, preferProvider: 'opencode-go');
    check(v2.length == 2, '本家没有视觉模型 ⇒ 回落全局候选', '${v2.length}');
    check(visionModels(const [], preferProvider: 'x').isEmpty, '空目录 ⇒ 空候选');
  }
  {
    final img = PendingAttachment(name: 'img.png', path: '/u/img.png', mime: 'image/png',
        size: 10, base64: 'aGk=');
    final ok = composePrompt('看图', [img]);
    check(ok.message.contains('已作为视觉输入'), '模型支持图像时文案不变（不回归）');
    final bad = composePrompt('看图', [img], imagesSupported: false);
    check(!bad.message.contains('已作为视觉输入'), '模型不支持时不谎称「已作为视觉输入」');
    check(bad.message.contains('不支持图像输入'), '不支持时文案如实说明', bad.message);
    check(bad.images.length == 1 && bad.images[0]['data'] == 'aGk=',
        '不支持时图片**仍按原样组装**（是否强发由用户点选决定）');
  }

  if (failures > 0) {
    print('\nattach_test: $failures 项失败');
    exit(1);
  }
  print('\nattach_test: 全部通过');
}
