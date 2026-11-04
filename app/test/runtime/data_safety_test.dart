import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pipocket/settings_manager.dart';
import 'package:pipocket/session_manager.dart';
import 'package:pipocket/session_files.dart';
import 'package:pipocket/workspace_manager.dart';
import 'package:pipocket/engine_log.dart';
import 'package:pipocket/config_store.dart';
import 'package:pipocket/safe_paths.dart';
import 'engine_lifecycle_test.dart' show Fixture, outcome;

class Paths extends PathProviderPlatform {
  Paths(this.path);
  final String path;
  @override Future<String?> getApplicationSupportPath() async => path;
}

class FailedWriteFile implements File {
  FailedWriteFile(this.inner);
  final File inner;
  @override String get path => inner.path;
  @override Future<File> create({bool recursive = false, bool exclusive = false}) => inner.create(recursive: recursive, exclusive: exclusive);
  @override Future<File> writeAsString(String text, {FileMode mode = FileMode.write, Encoding encoding = utf8, bool flush = false}) async {
    await inner.writeAsString('interrupted write');
    throw const FileSystemException('injected write failure');
  }
  @override bool existsSync() => inner.existsSync();
  @override Future<FileSystemEntity> delete({bool recursive = false}) => inner.delete(recursive: recursive);
  @override dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class EscapingWorkspace extends WorkspaceManager {
  EscapingWorkspace(this.root);
  final Directory root;
  @override Future<Directory> sessionsRoot() async => Directory('${root.path}/sessions');
  @override Future<Directory> sessionDirFor(String cwd) async => Directory('${root.path}/sessions/../escape');
}

class FailedRenameFile extends FailedWriteFile {
  FailedRenameFile(super.inner);
  @override Future<File> writeAsString(String text, {FileMode mode = FileMode.write, Encoding encoding = utf8, bool flush = false}) =>
      inner.writeAsString(text, mode: mode, encoding: encoding, flush: flush);
  @override Future<File> rename(String newPath) async => throw const FileSystemException('injected replace failure');
}

class FailedBackupFile extends FailedWriteFile {
  FailedBackupFile(super.inner);
  @override Future<Uint8List> readAsBytes() => inner.readAsBytes();
  @override File copySync(String newPath) => throw const FileSystemException('injected backup failure');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  late PathProviderPlatform original;
  late Directory home;
  setUp(() {
    f = Fixture(); original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = Paths(f.root.path);
    home = Directory('${f.root.path}/pihome')..createSync();
  });
  tearDown(() async { await f.dispose(); PathProviderPlatform.instance = original; });
  final settings = SettingsManager.instance;
  test('backup_failure_still_reports_corrupt_and_preserves_original', () async {
    final file = File('${home.path}/settings.json')..writeAsStringSync('{broken');
    final error = await outcome(ConfigStore.read(FailedBackupFile(file)));
    expect(error, isA<ConfigCorruptException>());
    expect('$error', contains('备份失败'));
    expect(file.readAsStringSync(), '{broken');
  });
  for (final name in ['settings', 'auth', 'models']) {
    test('corrupt_${name}_write_preserves_${name == 'settings' ? 'original' : name == 'auth' ? 'all_providers' : 'other_providers'}', () async {
      final file = File('${home.path}/$name.json')..writeAsStringSync('{"other":{"key":"synthetic-other"},"unfinished":');
      final bytes = file.readAsBytesSync();
      final error = await outcome(name == 'settings' ? settings.setValue('x', 1)
          : settings.saveProviderCredential('probe-provider', 'synthetic-key'));
      expect(error, isNotNull);
      expect(file.readAsBytesSync(), bytes);
      final backups = home.listSync().whereType<File>().where((p) => p.path.contains('.corrupt-')).toList();
      expect(backups, isNotEmpty);
      expect(backups.single.readAsBytesSync(), bytes);
    });
  }
  test('concurrent_set_value_does_not_lose_keys', () async {
    await Future.wait(List.generate(12, (i) => settings.setValue('key$i', i)));
    expect((jsonDecode(File('${home.path}/settings.json').readAsStringSync()) as Map).length, 12);
  });
  test('delete_session_rejects_sessions_other_sibling', () async {
    Directory('${home.path}/sessions').createSync();
    final dir = Directory('${home.path}/sessions-other')..createSync();
    final file = File('${dir.path}/probe.jsonl')..writeAsStringSync('keep');
    final sessions = SessionManager(service: f.service);
    expect(await outcome(sessions.deleteSession(file.path)), isNotNull);
    expect(file.readAsStringSync(), 'keep');
  });
  test('delete_session_rejects_symlink', () async {
    final dir = Directory('${home.path}/sessions')..createSync();
    final real = Directory('${dir.path}/real')..createSync();
    final file = File('${real.path}/probe.jsonl')..writeAsStringSync('keep');
    final link = Link('${dir.path}/link');
    if (Platform.isWindows) {
      final result = await Process.run('cmd', ['/c', 'mklink', '/J', link.path.replaceAll('/', r'\'), real.path.replaceAll('/', r'\')]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
    } else { await link.create(real.path); }
    expect(await outcome(SessionManager(service: f.service).deleteSession('${link.path}/probe.jsonl')), isNotNull);
    expect(link.existsSync(), isTrue);
    expect(file.readAsStringSync(), 'keep');
    await link.delete();
  });
  test('export_html_rejects_path_session_id', () async {
    await f.service.start();
    for (final id in ['', '.', '..', '../escape', r'a\b', 'a/b']) {
      expect(await outcome(SessionManager(service: f.service).exportHtml(id)), isNotNull);
    }
    expect(f.launcher.processes.single.commands.where((c) => c['type'] == 'export_html'), isEmpty);
  });
  test('import_target_rejects_parent_escape', () {
    expect(() => importTargetPath(sessionsRoot: '${home.path}/sessions', cwd: f.root.path,
        sourceName: '../../escape', exists: (_) => false), throwsArgumentError);
  });
  test('seed_session_rejects_separator', () async {
    expect(() => requireFileName('../seed.jsonl'), throwsArgumentError);
    expect(() => requireFileName(r'a\seed.jsonl'), throwsArgumentError);
    expect(await outcome(EscapingWorkspace(home).seedSession(f.root.path)), isNotNull);
    expect(Directory('${home.path}/escape').existsSync(), isFalse);
  });
  test('atomic_write_cleans_temp_on_failure', () async {
    final file = File('${home.path}/settings.json')..writeAsStringSync('{"keep":1}');
    final error = await IOOverrides.runZoned(() => outcome(settings.setValue('new', 2)),
      createFile: (path) {
        final real = Zone.root.run(() => File(path));
        return path.contains('.tmp-') ? FailedWriteFile(real) : real;
      });
    expect('$error', contains('injected write failure'));
    expect(file.readAsStringSync(), '{"keep":1}');
    expect(home.listSync().where((e) => e.path.contains('.tmp-')), isEmpty);
  });
  test('atomic_replace_failure_keeps_old_file_and_cleans_temp', () async {
    final file = File('${home.path}/settings.json')..writeAsStringSync('{"keep":1}');
    final error = await IOOverrides.runZoned(() => outcome(settings.setValue('new', 2)),
      createFile: (path) {
        final real = Zone.root.run(() => File(path));
        return path.contains('.tmp-') ? FailedRenameFile(real) : real;
      });
    expect('$error', contains('injected replace failure'));
    expect(file.readAsStringSync(), '{"keep":1}');
    expect(home.listSync().where((e) => e.path.contains('.tmp-')), isEmpty);
  });
  test('all_config_queues_preserve_concurrent_updates', () async {
    await Future.wait(List.generate(8, (i) => settings.setEngineEnv('probe$i', '$i')));
    expect(((await settings.engineArgs())['env'] as Map).length, 8);
    await Future.wait(List.generate(8, (i) => settings.saveProviderCredential('probe$i', 'synthetic-$i', baseUrl: 'https://example$i.test')));
    expect((await settings.authProviders()).length, 8);
    expect((await settings.configuredProviders()).length, 8);
    File('${home.path}/mcp.json').writeAsStringSync('{"mcpServers":{"probe":{"command":"local"}}}');
    await Future.wait([settings.setMcpToolExposure('probe', 'a', 'direct'), settings.setMcpToolExposure('probe', 'b', 'direct')]);
    final config = jsonDecode(File('${home.path}/mcp.json').readAsStringSync());
    expect((config['mcpServers']['probe']['toolExposure'] as Map).keys, containsAll(['a', 'b']));
  });
  for (final name in ['engine_args', 'mcp']) {
    test('corrupt_${name}_refuses_write_and_backs_up', () async {
      final file = File('${name == 'engine_args' ? f.root.path : home.path}/$name.json')..writeAsStringSync('[]');
      expect(await outcome(name == 'engine_args' ? settings.setEngineFlag('--offline', true)
          : settings.setMcpExposure('probe', 'codemode')), isA<ConfigCorruptException>());
      expect(file.readAsStringSync(), '[]');
      expect(file.parent.listSync().where((e) => e.path.contains('.corrupt-')), isNotEmpty);
    });
  }
  test('partial_auth_save_preserves_providers_and_retry', () async {
    final auth = File('${home.path}/auth.json')..writeAsStringSync('{"other":{"key":"synthetic-other"}}');
    final models = File('${home.path}/models.json')..writeAsStringSync('{broken');
    expect(await outcome(settings.saveProviderCredential('probe', 'synthetic-probe', baseUrl: 'https://example.test')), isA<CredentialPartialFailure>());
    expect((jsonDecode(auth.readAsStringSync()) as Map).keys, containsAll(['other', 'probe']));
    models.writeAsStringSync('{"providers":{"other":{"baseUrl":"https://other.test"}}}');
    await settings.saveProviderCredential('probe', 'synthetic-probe', baseUrl: 'https://example.test');
    expect((jsonDecode(models.readAsStringSync())['providers'] as Map).keys, containsAll(['other', 'probe']));
  });
  test('nested_settings_keep_unrelated_keys', () async {
    await settings.setValue('keep', 1);
    await Future.wait([settings.setNested('compaction', 'a', 2), settings.setNested('compaction', 'b', 3)]);
    expect(await settings.readSettings(), {'keep': 1, 'compaction': {'a': 2, 'b': 3}});
  });
  test('workspace_probe_does_not_clobber_existing_file', () async {
    final file = File('${f.root.path}/.pipocket-write-probe')..writeAsStringSync('keep');
    final path = Platform.isWindows ? f.root.path.replaceFirst(RegExp(r'^[A-Za-z]:'), '').replaceAll(r'\', '/') : f.root.path;
    expect(await WorkspaceManager().validate(path), isNull);
    expect(file.readAsStringSync(), 'keep');
  });
  test('diagnostics_redact_synthetic_secrets', () async {
    final secrets = ['sk-abcdefghijklmnopqrstuv', 'AIza12345678901234567890123456789012345',
      'ghp_abcdefghijklmnopqrstuv1234567890', 'bearer-secret-value', 'privatepass', 'query-secret-value'];
    final sample = '${secrets[0]} ${secrets[1]} ${secrets[2]} Bearer ${secrets[3]} '
        'https://user:${secrets[4]}@host/path?apiKey=${secrets[5]}';
    File('${home.path}/models.json').writeAsStringSync(jsonEncode({'providers': {'probe': {'baseUrl': sample}}}));
    EngineLog.append(f.root.path, sample);
    final out = await EngineLog.exportDiagnostics(supportPath: f.root.path,
        outDirPath: '${f.root.path}/exports', info: {'probe': sample});
    final text = File(out).readAsStringSync();
    for (final secret in secrets) { expect(text, isNot(contains(secret))); }
    for (final secret in secrets) { expect(redactForUi(sample), isNot(contains(secret))); }
    final escaped = r'{\"token\":\"escaped-secret-value\"}';
    expect(EngineLog.redactLine(escaped), isNot(contains('escaped-secret-value')));
    expect(redactForUi(r'{"\u0074oken":"unicode-secret-value"}'), isNot(contains('unicode-secret-value')));
    expect(redactForUi(jsonEncode({'error': jsonEncode({'token': 'nested-secret-value'})})), isNot(contains('nested-secret-value')));
  });
}
