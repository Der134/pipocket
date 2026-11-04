/// 引擎日志落盘 + 诊断导出（ISSUE-034）。纯 dart，无 flutter 依赖。
///
/// 为什么需要：此前引擎 stdout/stderr 只进内存 `stdoutBuf`，App 一重启就没了；
/// 排查「某供应商不能用」必须连 adb + 解 APK 里的 pi.tgz 本地复现（phase-19 方法论）。
/// 落盘后用户只需一键导出诊断包。
///
/// 脱敏边界：**日志原文落私有目录不脱敏**（自己排障用，保留全部信息）；
/// 脱敏只发生在「导出诊断包」时 —— 宁可误伤不可漏（key 流出 = 余额损失）。
library;

import 'dart:convert';
import 'dart:io';

String redactForUi(Object? value) => EngineLog.redactLine('$value');

/// `message_end` 帧是否表示**对话级失败**（B16，2026-10-10）。
///
/// 判据与 `chat_reducer.dart` 的 UI 口径**逐字一致**（那边也是这么读的，见其 `message_end` 分支）：
/// 失败信息在 `frame['message']['errorMessage']`（非空字符串）或
/// `frame['message']['stopReason'] == 'error'` —— **不是**顶层 `stopReason`。
/// 首轮实现按顶层读 ⇒ 真机取证时一条失败帧都没落（证据包 §15），本函数即该坑的固化。
bool messageEndFailed(Map<String, dynamic> frame) {
  final m = frame['message'];
  if (m is! Map) return false;
  if ('${m['stopReason']}' == 'error') return true;
  final em = m['errorMessage'];
  return em is String && em.isNotEmpty;
}

class EngineLog {
  EngineLog._();

  static const maxFileBytes = 2 * 1024 * 1024; // 单文件上限 2MB，超过截断重开
  static const keepDays = 3; // 只保留最近 3 天

  static Directory _dir(String supportPath) =>
      Directory('$supportPath/logs');

  static File _todayFile(String supportPath) {
    final d = _dir(supportPath);
    if (!d.existsSync()) d.createSync(recursive: true);
    final day = DateTime.now().toIso8601String().substring(0, 10);
    return File('${d.path}/engine-$day.log');
  }

  /// 追加一行（时间戳前缀）。**永不抛异常** —— 日志失败不能影响主流程。
  static void append(String supportPath, String line) {
    try {
      final f = _todayFile(supportPath);
      if (f.existsSync() && f.lengthSync() > maxFileBytes) {
        f.renameSync('${f.path}.1'); // 覆盖式轮转：最多留一个 .1
      }
      final ts = DateTime.now().toIso8601String().substring(11, 19);
      f.writeAsStringSync('$ts $line\n', mode: FileMode.append);
    } catch (_) {}
  }

  /// 引擎启动时的分隔行；顺带清理过期日志（每天最多做一次的时机点）。
  static void startSection(String supportPath, {String? cwd}) {
    try {
      _prune(supportPath);
      append(supportPath, '════ 引擎启动（cwd=$cwd）════');
    } catch (_) {}
  }

  /// 引擎退出行。
  static void endSection(String supportPath, String reason) {
    append(supportPath, '════ 引擎退出：$reason ════');
  }

  static void _prune(String supportPath) {
    final d = _dir(supportPath);
    if (!d.existsSync()) return;
    final cutoff = DateTime.now().subtract(const Duration(days: keepDays));
    for (final f in d.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      final m = RegExp(r'engine-(\d{4}-\d{2}-\d{2})').firstMatch(name);
      if (m == null) continue;
      final day = DateTime.tryParse(m.group(1)!);
      if (day != null && day.isBefore(cutoff)) {
        try { f.deleteSync(); } catch (_) {}
      }
    }
  }

  /// 最近 [lines] 行日志（各天文件合并，新→旧取最新）。
  static List<String> tail(String supportPath, int lines) {
    try {
      final d = _dir(supportPath);
      if (!d.existsSync()) return const [];
      final files = d
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.log'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path)); // 文件名含日期，倒序 = 新在前
      final out = <String>[];
      for (final f in files) {
        if (out.length >= lines) break;
        try {
          final content = f.readAsStringSync();
          final ls = content.split('\n')..removeLast(); // 去掉末尾空行
          out.insertAll(0, ls.length > lines ? ls.sublist(ls.length - lines) : ls);
        } catch (_) {}
      }
      return out.length > lines ? out.sublist(out.length - lines) : out;
    } catch (_) {
      return const [];
    }
  }

  // ── 脱敏（只在导出诊断包时使用）────────────────────────────────────

  /// 密钥前缀族（`sk-`/`ak-`/`pk-`/`rk-`/`api-`/`key-`/`tok_`…）：保留「前缀+4 位」便于辨认供应商，其余打码。
  ///
  /// ISSUE-089（2026-10-10 真机）：provider 的错误文本会原样回显**非 `sk-` 前缀**的密钥标识 ——
  /// 实测 Moonshot/Kimi 的 429 里带 `ak-fcqugx8chnc111cfmhd1` ⇒ 只认 `sk-` 会把它放进引擎日志与诊断包。
  static final _tokenRe = RegExp(
      r'\b((?:sk|ak|pk|rk|api|key|tok|token)[-_][A-Za-z0-9_\-]{4})[A-Za-z0-9_\-]{6,}');

  /// 平台侧标识符（账号/组织/工作区/租户）：`org-<hex>`、`wrk_<base32>`、`acct_…` 等。
  ///
  /// 同批真机实测：Moonshot 回 `org-038d9cf6df854204a9fef58f9e9bd55f`、opencode-go 回 `wrk_01M2MQTFGAC70S4F1DNB016XFA`
  /// ⇒ 诊断包里一旦带上就等于把账号/工作区标识交出去（AGENTS §5.4「宁可误伤不可漏」）。
  static final _platformIdRe = RegExp(
      r'\b(?:org|wrk|acct|account|team|project|workspace|tenant|user|uid)[-_][A-Za-z0-9]{8,}');

  /// `<...>` 包裹的 id（provider 常用 `<key-id>` 形态）。
  static final _angleIdRe = RegExp(r'<([A-Za-z0-9_\-]{8,})>');

  /// `Bearer <token>` / `Authorization` 头。
  static final _bearerRe = RegExp(r'(Bearer\s+)\S+', caseSensitive: false);

  /// JSON 里的凭证字段（"key": "..." / "apiKey" / "api_key"）。
  static final _jsonSecretRe =
      RegExp(r'("(?:key|apiKey|api_key|token|password)"\s*:\s*")([^"]*)(")');

  /// 单行脱敏。宁可误伤不可漏。
  static String redactLine(String s) {
    s = s.replaceAll(r'\"', '"').replaceAll(r'\/', '/');
    try {
      final decoded = jsonDecode(s);
      if (decoded is Map || decoded is List) return jsonEncode(_redactJson(decoded));
    } on FormatException { /* Not a JSON document: redact as text. */ }
    s = s.replaceAll(RegExp(r'\bAIza[A-Za-z0-9_-]{20,}'), '***');
    s = s.replaceAll(RegExp(r'\bgh[pousr]_[A-Za-z0-9_]{16,}'), '***');
    s = s.replaceAllMapped(RegExp(r'''https?://[^\s"'<>\\]+'''), (m) {
      final uri = Uri.tryParse(m[0]!);
      return uri == null ? '[已隐藏地址]' : uri.replace(userInfo: '', query: '', fragment: '').toString();
    });
    s = s.replaceAllMapped(
        RegExp(r'''\b(api[_-]?key|access[_-]?token|token|password|client_secret)\s*=\s*[^\s&"'<>]+''', caseSensitive: false),
        (m) => '${m[1]}=***');
    var r = s.replaceAllMapped(_jsonSecretRe, (m) => '${m.group(1)}***${m.group(3)}');
    r = r.replaceAllMapped(_tokenRe, (m) => '${m.group(1)}***');
    // 平台标识符：只留前缀（org-/wrk_…），其余打码。
    r = r.replaceAllMapped(_platformIdRe, (m) {
      final v = m.group(0)!;
      final i = v.indexOf(RegExp(r'[-_]'));
      return i > 0 ? '${v.substring(0, i)}-***' : '***';
    });
    // `<id>` 形态（放在 token/platform 之后：`<sk-…>` 已被前两条处理）
    r = r.replaceAllMapped(_angleIdRe, (m) => '<***>');
    r = r.replaceAllMapped(_bearerRe, (m) => '${m.group(1)}***');
    return r;
  }

  // ── ISSUE-061 Phase-4 诊断帧（默认关，见 EngineService._diagFrames）──────

  /// 诊断帧行格式化（纯函数，离线单测覆盖）。
  ///
  /// 用途：区分「请求已发出」与「收到响应帧」两类事实 —— phase-84 的教训是
  /// 诊断包里**一行 compact/abort 都没有**，客户端中止与 provider stall 因此
  /// 不可分辨。最小集：方向（→ 出 / ← 入）、ISO 时间戳、type、原始帧文本、
  /// 可选时间差（响应帧相对发出时刻的 elapsedMs）。
  ///
  /// 与引擎日志的常规策略（原文落盘、只在导出时脱敏）**刻意不同**：诊断帧
  /// 直接落脱敏后的文本，确保 compact 帧里万一夹带的凭证永远不进日志文件。
  static String diagFrameLine({
    required String dir,
    required DateTime at,
    required String type,
    String? frame,
    int? elapsedMs,
  }) {
    final b = StringBuffer('[diag $dir] t=${at.toIso8601String()} type=$type');
    if (elapsedMs != null) b.write(' elapsedMs=$elapsedMs');
    if (frame != null && frame.isNotEmpty) b.write(' frame=${redactLine(frame)}');
    return b.toString();
  }

  /// 组装并写出诊断包，返回文件绝对路径（失败抛异常，由调用方展示）。
  static Future<String> exportDiagnostics({
    required String supportPath,
    required String outDirPath,
    required Map<String, String?> info,
  }) async {
    final outDir = Directory(outDirPath);
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
    final ts = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final f = File('${outDir.path}/diagnostics-$ts.txt');

    final buf = StringBuffer();
    buf.writeln('PiPocket 诊断包');
    for (final e in info.entries) {
      buf.writeln('${redactLine(e.key)}: ${redactLine(e.value ?? '（无）')}');
    }
    buf.writeln('导出时间: ${DateTime.now().toIso8601String()}');
    buf.writeln();
    buf.writeln('════ 引擎日志（最近 400 行，已脱敏）════');
    for (final line in tail(supportPath, 400)) {
      buf.writeln(redactLine(line));
    }
    buf.writeln();
    buf.writeln('════ settings.json（已脱敏）════');
    buf.writeln(_redactedJsonFile('$supportPath/pihome/settings.json'));
    buf.writeln();
    buf.writeln('════ auth.json（只列供应商 id，凭证绝不入包）════');
    buf.writeln(_providerIds('$supportPath/pihome/auth.json'));
    buf.writeln();
    buf.writeln('════ models.json（只列供应商 id 与 baseUrl）════');
    buf.writeln(_modelRoutes('$supportPath/pihome/models.json'));
    buf.writeln();
    buf.writeln('════ engine_args.json（启动参数，已脱敏）════');
    buf.writeln(_redactedJsonFile('$supportPath/engine_args.json'));

    await f.writeAsString(buf.toString(), flush: true);
    return f.path;
  }

  static String _redactedJsonFile(String path) {
    try {
      final f = File(path);
      if (!f.existsSync()) return '（不存在）';
      // 解析后再逐字段脱敏，保证合法 JSON 输出
      final obj = jsonDecode(f.readAsStringSync());
      return const JsonEncoder.withIndent('  ').convert(_redactJson(obj));
    } catch (_) {
      return '（读取失败）';
    }
  }

  static dynamic _redactJson(dynamic o) {
    if (o is Map) {
      return o.map((k, v) {
        final key = k.toString().toLowerCase();
        if (v is String &&
            (key == 'key' || key == 'apikey' || key == 'api_key' ||
                key == 'token' || key == 'password')) {
          return MapEntry(k, '***');
        }
        return MapEntry(k, _redactJson(v));
      });
    }
    if (o is List) return o.map(_redactJson).toList();
    return o is String ? redactLine(o) : o;
  }

  static String _providerIds(String path) {
    try {
      final f = File(path);
      if (!f.existsSync()) return '（不存在）';
      final obj = jsonDecode(f.readAsStringSync());
      if (obj is Map) return '已配置供应商: ${obj.keys.join(', ')}';
      return '（格式异常）';
    } catch (_) {
      return '（读取失败）';
    }
  }

  static String _modelRoutes(String path) {
    try {
      final f = File(path);
      if (!f.existsSync()) return '（不存在）';
      final obj = jsonDecode(f.readAsStringSync());
      final provs = obj is Map ? obj['providers'] : null;
      if (provs is! Map || provs.isEmpty) return '（无自定义路由）';
      return provs.entries
          .map((e) => redactLine('${e.key}: ${e.value is Map ? (e.value['baseUrl'] ?? '（默认）') : '（格式异常）'}'))
          .join('\n');
    } catch (_) {
      return '（读取失败）';
    }
  }
}
