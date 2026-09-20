/// ISSUE-022 剪贴板 key 解析单测。
///
/// 为什么值得测：这里出过一个真实 bug —— 无条件 `split('=').last` 会把
/// base64 风格含 `=` 的 key 从第一个等号处截断成残废（`sk-a=b` → `b`），
/// 服务端只回 401，排查成本极高。解析必须**保守优先**。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/provider_card.dart';

void main() {
  group('parsePastedKey 保守性（回归：不许改坏含等号的 key）', () {
    test('含单个等号的 key 原样保留，不被截断', () {
      expect(parsePastedKey('sk-abc123=def456'), 'sk-abc123=def456');
    });

    test('含多个等号的 key 原样保留', () {
      expect(parsePastedKey('sk-a=b=c'), 'sk-a=b=c');
    });

    test('base64 风格尾部等号原样保留', () {
      expect(parsePastedKey('abc+/123xyz='), 'abc+/123xyz=');
    });

    test('纯 key 原样返回', () {
      expect(parsePastedKey('sk-abc123def456'), 'sk-abc123def456');
    });
  });

  group('parsePastedKey 剥壳（仅在明确是赋值语句时）', () {
    test('export KEY=value 取右侧', () {
      expect(parsePastedKey('export KIMI_API_KEY=sk-abc123'), 'sk-abc123');
    });

    test('KEY=value 取右侧', () {
      expect(parsePastedKey('KIMI_API_KEY=sk-abc123'), 'sk-abc123');
    });

    test('等号两侧有空格也能剥', () {
      expect(parsePastedKey('KIMI_API_KEY = sk-abc123'), 'sk-abc123');
    });

    test('赋值右侧本身含等号时完整保留', () {
      expect(parsePastedKey('KIMI_API_KEY=sk-a=b'), 'sk-a=b');
    });

    test('小写赋值名不剥（可能是 key 的一部分）', () {
      expect(parsePastedKey('foo=bar'), 'foo=bar');
    });

    test('未全大写的名字不剥', () {
      expect(parsePastedKey('Kimi=abc'), 'Kimi=abc');
    });
  });

  group('parsePastedKey 引号处理', () {
    test('剥成对双引号', () {
      expect(parsePastedKey('"sk-abc123"'), 'sk-abc123');
    });

    test('剥成对单引号', () {
      expect(parsePastedKey("'sk-abc123'"), 'sk-abc123');
    });

    test('export + 引号组合', () {
      expect(parsePastedKey('export K="sk-abc123"'), 'sk-abc123');
    });

    test('单边引号不剥（不是成对包装）', () {
      expect(parsePastedKey('"sk-abc123'), '"sk-abc123');
    });
  });

  group('parsePastedKey 拒绝无效输入', () {
    test('空串与纯空白返回 null', () {
      expect(parsePastedKey(''), isNull);
      expect(parsePastedKey('   '), isNull);
    });

    test('多行内容返回 null', () {
      expect(parsePastedKey('sk-abc\nsk-def'), isNull);
    });

    test('赋值右侧为空返回 null', () {
      expect(parsePastedKey('KIMI_API_KEY='), isNull);
    });
  });

  group('parsePastedKey 空白处理', () {
    test('两侧空白被裁掉', () {
      expect(parsePastedKey('  sk-abc123  '), 'sk-abc123');
    });
  });
}
