/// 渲染层二期：LaTeX→Unicode 行内渲染。
///
/// 移植自桌面 pi 的 `@earendil-works/pi-tui/dist/latex.js`（0.87.1 资产内）：
/// 符号表 6 张为机械转换（_scratch/extract_latex2.py 生成），渲染器为行内模式简化移植 ——
/// 与桌面 `renderLatex` 同一设计：不支持的语法返回 null，调用方回退原文（宁可不渲染，不能渲染错）。
/// display 堆叠分式/多行布局未移植（聊天气泡里行内样式已覆盖绝大多数公式）。
/// 零 token：只重排引擎已产出的文本。
library;

const kLatexSymbols = <String, String>{
  'Delta': 'Δ',
  'Gamma': 'Γ',
  'Im': 'ℑ',
  'Join': '⋈',
  'Lambda': 'Λ',
  'Leftarrow': '⇐',
  'Leftrightarrow': '⇔',
  'Longleftarrow': '⇐',
  'Longleftrightarrow': '⇔',
  'Longrightarrow': '⇒',
  'Omega': 'Ω',
  'Phi': 'Φ',
  'Pi': 'Π',
  'Psi': 'Ψ',
  'Re': 'ℜ',
  'Rightarrow': '⇒',
  'Sigma': 'Σ',
  'Theta': 'Θ',
  'Upsilon': 'Υ',
  'Vdash': '⊩',
  'Vert': '‖',
  'Vvdash': '⊪',
  'Xi': 'Ξ',
  'aleph': 'ℵ',
  'alpha': 'α',
  'amalg': '⨿',
  'angle': '∠',
  'approx': '≈',
  'ast': '∗',
  'asymp': '≍',
  'backslash': '\\',
  'because': '∵',
  'beta': 'β',
  'beth': 'ℶ',
  'bigcap': '⋂',
  'bigcirc': '○',
  'bigcup': '⋃',
  'bigodot': '⨀',
  'bigoplus': '⨁',
  'bigotimes': '⨂',
  'bigsqcup': '⨆',
  'biguplus': '⨄',
  'bigvee': '⋁',
  'bigwedge': '⋀',
  'bot': '⊥',
  'bowtie': '⋈',
  'bullet': '•',
  'cap': '∩',
  'cdot': '·',
  'cdots': '⋯',
  'checkmark': '✓',
  'chi': 'χ',
  'circ': '∘',
  'colon': ':',
  'complement': '∁',
  'cong': '≅',
  'coprod': '∐',
  'cup': '∪',
  'dagger': '†',
  'daleth': 'ℸ',
  'dashv': '⊣',
  'ddagger': '‡',
  'ddots': '⋱',
  'delta': 'δ',
  'div': '÷',
  'doteq': '≐',
  'dots': '…',
  'downarrow': '↓',
  'ell': 'ℓ',
  'emptyset': '∅',
  'epsilon': 'ϵ',
  'equiv': '≡',
  'eta': 'η',
  'exists': '∃',
  'forall': '∀',
  'fullouterjoin': '⟗',
  'gamma': 'γ',
  'ge': '≥',
  'geq': '≥',
  'geqslant': '≥',
  'gets': '←',
  'gg': '≫',
  'gimel': 'ℷ',
  'hbar': 'ℏ',
  'hookleftarrow': '↩',
  'hookrightarrow': '↪',
  'iff': '⇔',
  'iiint': '∭',
  'iint': '∬',
  'implies': '⇒',
  'in': '∈',
  'infty': '∞',
  'int': '∫',
  'iota': 'ι',
  'kappa': 'κ',
  'lVert': '‖',
  'lambda': 'λ',
  'land': '∧',
  'langle': '⟨',
  'lbrace': '{',
  'lceil': '⌈',
  'ldots': '…',
  'le': '≤',
  'leadsto': '⇝',
  'leftarrow': '←',
  'leftharpoondown': '↽',
  'leftharpoonup': '↼',
  'leftouterjoin': '⟕',
  'leftrightarrow': '↔',
  'leftrightharpoons': '⇋',
  'leq': '≤',
  'leqslant': '≤',
  'lfloor': '⌊',
  'll': '≪',
  'longleftarrow': '←',
  'longleftrightarrow': '↔',
  'longmapsto': '↦',
  'longrightarrow': '→',
  'lor': '∨',
  'lozenge': '◊',
  'ltimes': '⋉',
  'lvert': '|',
  'mapsto': '↦',
  'mid': '∣',
  'models': '⊨',
  'mp': '∓',
  'mu': 'μ',
  'nabla': '∇',
  'ne': '≠',
  'nearrow': '↗',
  'neg': '¬',
  'neq': '≠',
  'nexists': '∄',
  'ni': '∋',
  'notin': '∉',
  'nu': 'ν',
  'nvDash': '⊭',
  'nvdash': '⊬',
  'nwarrow': '↖',
  'odot': '⊙',
  'oint': '∮',
  'omega': 'ω',
  'ominus': '⊖',
  'oplus': '⊕',
  'oslash': '⊘',
  'otimes': '⊗',
  'parallel': '∥',
  'partial': '∂',
  'perp': '⊥',
  'phi': 'ϕ',
  'pi': 'π',
  'pm': '±',
  'prec': '≺',
  'preceq': '≼',
  'prime': '′',
  'prod': '∏',
  'propto': '∝',
  'psi': 'ψ',
  'rVert': '‖',
  'rangle': '⟩',
  'rbrace': '}',
  'rceil': '⌉',
  'rfloor': '⌋',
  'rho': 'ρ',
  'rightarrow': '→',
  'rightharpoondown': '⇁',
  'rightharpoonup': '⇀',
  'rightleftharpoons': '⇌',
  'rightouterjoin': '⟖',
  'rightsquigarrow': '⇝',
  'rtimes': '⋊',
  'rvert': '|',
  'searrow': '↘',
  'setminus': '∖',
  'sigma': 'σ',
  'sim': '∼',
  'simeq': '≃',
  'sqcap': '⊓',
  'sqcup': '⊔',
  'sqsubset': '⊏',
  'sqsubseteq': '⊑',
  'sqsupset': '⊐',
  'sqsupseteq': '⊒',
  'square': '□',
  'star': '⋆',
  'subset': '⊂',
  'subseteq': '⊆',
  'succ': '≻',
  'succeq': '≽',
  'sum': '∑',
  'supset': '⊃',
  'supseteq': '⊇',
  'swarrow': '↙',
  'tau': 'τ',
  'therefore': '∴',
  'theta': 'θ',
  'times': '×',
  'to': '→',
  'top': '⊤',
  'triangle': '△',
  'triangleleft': '◁',
  'triangleright': '▷',
  'twoheadleftarrow': '↞',
  'twoheadrightarrow': '↠',
  'uparrow': '↑',
  'uplus': '⊎',
  'upsilon': 'υ',
  'varepsilon': 'ε',
  'varkappa': 'ϰ',
  'varnothing': '∅',
  'varphi': 'φ',
  'varpi': 'ϖ',
  'varrho': 'ϱ',
  'varsigma': 'ς',
  'vartheta': 'ϑ',
  'vdash': '⊢',
  'vdots': '⋮',
  'vee': '∨',
  'vert': '|',
  'wedge': '∧',
  'wp': '℘',
  'wr': '≀',
  'xi': 'ξ',
  'zeta': 'ζ',
};

const kLatexNegated = <String, String>{
  '<': '≮',
  '=': '≠',
  '>': '≯',
  '←': '↚',
  '→': '↛',
  '↔': '↮',
  '⇐': '⇍',
  '⇒': '⇏',
  '⇔': '⇎',
  '∈': '∉',
  '∋': '∌',
  '∣': '∤',
  '∥': '∦',
  '∼': '≁',
  '≃': '≄',
  '≅': '≇',
  '≈': '≉',
  '≡': '≢',
  '≤': '≰',
  '≥': '≱',
  '≺': '⊀',
  '≻': '⊁',
  '≼': '⋠',
  '≽': '⋡',
  '⊂': '⊄',
  '⊃': '⊅',
  '⊆': '⊈',
  '⊇': '⊉',
  '⊢': '⊬',
  '⊨': '⊭',
};

const kLatexBlackboard = <String, String>{
  'C': 'ℂ',
  'H': 'ℍ',
  'N': 'ℕ',
  'P': 'ℙ',
  'Q': 'ℚ',
  'R': 'ℝ',
  'Z': 'ℤ',
};

const kLatexSuperscripts = <String, String>{
  '(': '⁽',
  ')': '⁾',
  '+': '⁺',
  '-': '⁻',
  '0': '⁰',
  '1': '¹',
  '2': '²',
  '3': '³',
  '4': '⁴',
  '5': '⁵',
  '6': '⁶',
  '7': '⁷',
  '8': '⁸',
  '9': '⁹',
  '=': '⁼',
  'a': 'ᵃ',
  'b': 'ᵇ',
  'c': 'ᶜ',
  'd': 'ᵈ',
  'e': 'ᵉ',
  'f': 'ᶠ',
  'g': 'ᵍ',
  'h': 'ʰ',
  'i': 'ⁱ',
  'j': 'ʲ',
  'k': 'ᵏ',
  'l': 'ˡ',
  'm': 'ᵐ',
  'n': 'ⁿ',
  'o': 'ᵒ',
  'p': 'ᵖ',
  'r': 'ʳ',
  's': 'ˢ',
  't': 'ᵗ',
  'u': 'ᵘ',
  'v': 'ᵛ',
  'w': 'ʷ',
  'x': 'ˣ',
  'y': 'ʸ',
  'z': 'ᶻ',
};

const kLatexSubscripts = <String, String>{
  '(': '₍',
  ')': '₎',
  '+': '₊',
  '-': '₋',
  '0': '₀',
  '1': '₁',
  '2': '₂',
  '3': '₃',
  '4': '₄',
  '5': '₅',
  '6': '₆',
  '7': '₇',
  '8': '₈',
  '9': '₉',
  '=': '₌',
  'a': 'ₐ',
  'e': 'ₑ',
  'h': 'ₕ',
  'i': 'ᵢ',
  'j': 'ⱼ',
  'k': 'ₖ',
  'l': 'ₗ',
  'm': 'ₘ',
  'n': 'ₙ',
  'o': 'ₒ',
  'p': 'ₚ',
  'r': 'ᵣ',
  's': 'ₛ',
  't': 'ₜ',
  'u': 'ᵤ',
  'v': 'ᵥ',
  'x': 'ₓ',
};

const kLatexAccents = <String, String>{
  'acute': '\u0301',
  'bar': '\u0305',
  'breve': '\u0306',
  'check': '\u030c',
  'ddot': '\u0308',
  'dot': '\u0307',
  'grave': '\u0300',
  'hat': '\u0302',
  'mathring': '\u030a',
  'overleftarrow': '\u20d6',
  'overleftrightarrow': '\u20e1',
  'overline': '\u0305',
  'overrightarrow': '\u20d7',
  'tilde': '\u0303',
  'underline': '\u0332',
  'vec': '\u20d7',
  'widehat': '\u0302',
  'widetilde': '\u0303',
};
// ── 渲染器（行内模式移植）────────────────────────────────────────────

/// 上标/下标：任一字符映射不到 → null（整个表达式回退原文）。
String? _script(String value, Map<String, String> map) {
  final b = StringBuffer();
  for (final ru in value.runes) {
    final m = map[String.fromCharCode(ru)];
    if (m == null) return null;
    b.write(m);
  }
  return b.toString();
}

/// 解析一个操作数：{...} 组 / \命令 / 单字符。i[0] 为游标。
String? _operand(String s, List<int> i) {
  if (i[0] >= s.length) return null;
  final c = s[i[0]];
  if (c == '{') {
    final start = ++i[0];
    var depth = 0;
    while (i[0] < s.length) {
      if (s[i[0]] == '{') {
        depth++;
      } else if (s[i[0]] == '}') {
        if (depth == 0) break;
        depth--;
      }
      i[0]++;
    }
    if (i[0] >= s.length) return null; // 未闭合
    final inner = s.substring(start, i[0]);
    i[0]++;
    return renderLatex(inner);
  }
  if (c == r'\') {
    final save = i[0];
    final tok = _command(s, i);
    if (tok == null) {
      i[0] = save;
      return null;
    }
    return tok;
  }
  return s[i[0]++];
}

/// i[0] 指向反斜杠；返回替换串（空串=吞掉），未知命令 → null。
String? _command(String s, List<int> i) {
  var j = i[0] + 1;
  if (j >= s.length) return null;
  if (!_asciiLetter.hasMatch(s[j])) {
    // 单字符命令：\, \; \! \{ \} \% \_ 等
    final c = s[j];
    i[0] = j + 1;
    switch (c) {
      case ',':
        return ' '; // thin space
      case ';':
      case ':':
        return ' '; // thin space (medival)
      case '!':
        return '';
      case ' ':
        return ' ';
      case '{':
        return '{';
      case '}':
        return '}';
      case '%':
      case '&':
      case '#':
      case '_':
      case r'$':
        return c;
      default:
        return null;
    }
  }
  final start = j;
  while (j < s.length && _asciiLetter.hasMatch(s[j])) {
    j++;
  }
  final cmd = s.substring(start, j);
  i[0] = j;
  while (i[0] < s.length && s[i[0]] == ' ') {
    i[0]++; // 命令后的可选空格是分隔符
  }
  switch (cmd) {
    case 'frac':
    case 'dfrac':
    case 'tfrac':
      final a = _operand(s, i);
      final b = _operand(s, i);
      if (a == null || b == null) return null;
      String wrap(String x) =>
          x.length > 1 && _compound.hasMatch(x) ? '($x)' : x;
      return '${wrap(a)}⁄${wrap(b)}'; // fraction slash
    case 'sqrt':
      final g = _operand(s, i);
      if (g == null) return null;
      return '√($g)';
    case 'hat':
    case 'widehat':
    case 'tilde':
    case 'widetilde':
    case 'bar':
    case 'overline':
    case 'vec':
    case 'dot':
    case 'ddot':
    case 'acute':
    case 'grave':
      final acc = kLatexAccents[cmd];
      final g = _operand(s, i);
      if (acc == null || g == null || g.isEmpty) return null;
      return g + acc;
    case 'mathbb':
      final g = _operand(s, i);
      if (g == null) return null;
      final b = StringBuffer();
      for (final ru in g.runes) {
        final ch = String.fromCharCode(ru);
        b.write(kLatexBlackboard[ch] ?? ch);
      }
      return b.toString();
    case 'text':
    case 'mathrm':
    case 'mathbf':
    case 'mathit':
    case 'operatorname':
      return _operand(s, i);
    case 'left':
    case 'right':
    case 'big':
    case 'Big':
    case 'bigg':
    case 'Bigg':
    case 'displaystyle':
    case 'limits':
      return '';
    default:
      return kLatexSymbols[cmd] ?? kLatexNegated[cmd];
  }
}

final _asciiLetter = RegExp('[A-Za-z]');
final _compound = RegExp(r'[+\-<>=]');

/// 把 LaTeX 数学式渲染为 Unicode 文本；不支持的语法返回 null（调用方回退原文）。
/// 与桌面 pi-tui renderLatex 同一设计哲学：宁可不渲染，不能渲染错。
String? renderLatex(String src) {
  final s = src.trim();
  if (s.isEmpty) return null;
  final i = [0];
  final out = StringBuffer();
  while (i[0] < s.length) {
    final c = s[i[0]];
    if (c == r'\') {
      final tok = _command(s, i);
      if (tok == null) return null;
      out.write(tok);
    } else if (c == '^' || c == '_') {
      i[0]++;
      final g = _operand(s, i);
      if (g == null) return null;
      final m = _script(g, c == '^' ? kLatexSuperscripts : kLatexSubscripts);
      if (m == null) return null;
      out.write(m);
    } else if (c == '{') {
      final g = _operand(s, i);
      if (g == null) return null;
      out.write(g);
    } else if (c == '}') {
      return null; // 未配对的右括号
    } else {
      out.write(c);
      i[0]++;
    }
  }
  final r = out.toString();
  return r.isEmpty ? null : r;
}
