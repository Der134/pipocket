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

  if (failures > 0) {
    print('\nattach_test: $failures 项失败');
    exit(1);
  }
  print('\nattach_test: 全部通过');
}
