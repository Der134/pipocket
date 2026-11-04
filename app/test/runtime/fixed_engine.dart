import 'dart:convert';
import 'dart:io';

// Local transport fixture: no pi, provider, tool or network access.
Future<void> main() async {
  await for (final line in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final cmd = jsonDecode(line) as Map<String, dynamic>;
    if (cmd['type'] == 'prompt') throw StateError('MODEL CALL FORBIDDEN');
    if (cmd['id'] == null) continue;
    final response = jsonEncode({'type': 'response', 'id': cmd['id'],
      'success': true, 'data': {'commands': <dynamic>[], 'cwd': Directory.current.path}});
    if (cmd['type'] == 'finish') {
      stdout.write(response);
      await stdout.flush();
      exit(0);
    }
    stdout.writeln(response);
    await stdout.flush();
  }
}
