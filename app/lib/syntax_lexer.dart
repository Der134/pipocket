/// 轻量语法高亮词法器（零依赖、逐行、纯函数；无 Flutter 依赖，可 `dart run` 单测）。
///
/// 覆盖常见语言的关键字/字符串/数字/注释/函数/类型；不做跨行字符串与
/// 块注释续行（代码块场景下可接受，失败只影响着色不影响内容）。
library;

enum SynKind { plain, keyword, string, fn, cls, num, prop, comment, punctuation }

class SynSpan {
  const SynSpan(this.text, this.kind);
  final String text;
  final SynKind kind;
}

const _generic = <String>{
  'if', 'else', 'for', 'while', 'do', 'switch', 'case', 'default', 'break', 'continue',
  'return', 'function', 'class', 'interface', 'extends', 'implements', 'new', 'this',
  'super', 'try', 'catch', 'finally', 'throw', 'throws', 'import', 'export', 'from',
  'as', 'is', 'in', 'of', 'let', 'const', 'var', 'final', 'static', 'public', 'private',
  'protected', 'abstract', 'async', 'await', 'yield', 'void', 'null', 'true', 'false',
  'and', 'or', 'not', 'def', 'lambda', 'pass', 'with', 'raise', 'except', 'elif',
  'local', 'then', 'fi', 'done', 'esac', 'select', 'until',
};

const _jsonKeywords = {'true', 'false', 'null'};
const _bashBuiltins = {'echo', 'cd', 'export', 'set', 'unset', 'source', 'exit', 'sudo'};

/// 语言别名归一。
String normalizeLang(String info) {
  final s = info.trim().toLowerCase();
  if (s.isEmpty) return '';
  final first = s.split(RegExp(r'[\s{,]+')).first;
  switch (first) {
    case 'js':
    case 'jsx':
      return 'javascript';
    case 'ts':
    case 'tsx':
      return 'typescript';
    case 'sh':
    case 'shell':
    case 'zsh':
      return 'bash';
    case 'py':
      return 'python';
    case 'yml':
      return 'yaml';
    case 'kt':
    case 'kts':
      return 'kotlin';
    case 'text':
    case 'txt':
    case 'plain':
      return '';
    default:
      return first;
  }
}

final _identRe = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]*');

/// 单行着色。返回 span 序列（拼接后与原行完全一致）。
List<SynSpan> highlightLine(String line, String lang) {
  final out = <SynSpan>[];
  var i = 0;
  void push(String text, SynKind kind) {
    if (text.isEmpty) return;
    out.add(SynSpan(text, kind));
  }

  while (i < line.length) {
    final rest = line.substring(i);
    // 行注释
    final isHashComment =
        (lang == 'python' || lang == 'bash' || lang == 'yaml' || lang == 'sh') &&
            rest.startsWith('#');
    if (rest.startsWith('//') || isHashComment) {
      push(rest, SynKind.comment);
      break;
    }
    if (rest.startsWith('/*')) {
      final end = rest.indexOf('*/');
      if (end >= 0) {
        push(rest.substring(0, end + 2), SynKind.comment);
        i += end + 2;
      } else {
        push(rest, SynKind.comment);
        break;
      }
      continue;
    }
    // 字符串
    final ch = rest[0];
    if (ch == '"' || ch == "'" || ch == '`') {
      var j = 1;
      while (j < rest.length) {
        if (rest[j] == '\\') {
          j += 2;
          continue;
        }
        if (rest[j] == ch) {
          j++;
          break;
        }
        j++;
      }
      final str = rest.substring(0, j.clamp(0, rest.length));
      final after = i + str.length;
      final tail = line.substring(after).trimLeft();
      final isKey = (lang == 'json' || lang == 'yaml') && tail.startsWith(':');
      push(str, isKey ? SynKind.prop : SynKind.string);
      i = after;
      continue;
    }
    // 数字
    if (RegExp(r'[0-9]').hasMatch(ch)) {
      final m = RegExp(r'^[0-9][0-9a-fA-F_xX.]*').firstMatch(rest)!;
      push(m.group(0)!, SynKind.num);
      i += m.group(0)!.length;
      continue;
    }
    // 标识符 / 关键字
    final idm = _identRe.firstMatch(rest);
    if (idm != null && idm.start == 0) {
      final word = idm.group(0)!;
      final after = line.substring(i + word.length);
      final isCall = after.startsWith('(');
      final isMember = i > 0 && line[i - 1] == '.';
      SynKind kind;
      if (lang == 'json') {
        kind = _jsonKeywords.contains(word) ? SynKind.keyword : SynKind.plain;
      } else if (lang == 'bash' && _bashBuiltins.contains(word)) {
        kind = SynKind.fn;
      } else if (_generic.contains(word)) {
        kind = SynKind.keyword;
      } else if (RegExp(r'^[A-Z]').hasMatch(word) && word.length > 1 && !isMember) {
        kind = SynKind.cls;
      } else if (isCall) {
        kind = SynKind.fn;
      } else if (isMember) {
        kind = SynKind.prop;
      } else {
        kind = SynKind.plain;
      }
      push(word, kind);
      i += word.length;
      continue;
    }
    // 其余字符（含空白）合并；在 `/` `#` 引号前停下，留给注释/字符串分支识别
    final m = RegExp("^[^A-Za-z0-9_/#\"'\u0060]+").firstMatch(rest);
    final chunk = m?.group(0) ?? ch;
    push(chunk, SynKind.punctuation);
    i += chunk.length;
  }
  return out;
}

List<List<SynSpan>> highlightCode(String code, String lang) =>
    code.split('\n').map((l) => highlightLine(l, lang)).toList();
