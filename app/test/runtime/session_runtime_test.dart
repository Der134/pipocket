import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pipocket/session_manager.dart';
import 'package:pipocket/workspace_manager.dart';
import 'engine_lifecycle_test.dart' show Fixture, LocalProcess, tick, outcome;

class Workspaces extends WorkspaceManager {
  Workspaces(this.root);
  final Directory root;
  String? desired;
  bool failSave = false;
  Completer<void>? saveGate;
  Completer<void>? validateGate;
  final saveEntered = Completer<void>();
  final validateEntered = Completer<void>();
  @override Future<String?> validate(String path) async {
    if (!validateEntered.isCompleted) validateEntered.complete();
    if (validateGate != null) await validateGate!.future;
    return Directory(path).existsSync() ? null : 'missing directory';
  }
  @override Future<String?> currentPath() async => desired;
  @override Future<void> setCurrentPath(String path) async {
    if (!saveEntered.isCompleted) saveEntered.complete();
    if (saveGate != null) await saveGate!.future;
    if (failSave) throw FileSystemException('save failed', path);
    desired = path;
  }
  @override Future<void> clearLegacyPath() async {}
  @override Future<Directory> sessionsRoot() async => Directory('${root.path}/sessions');
  @override Future<Directory> sessionDirFor(String cwd) async =>
      Directory('${root.path}/sessions/${WorkspaceManager.sessionSlug(cwd)}');
}

void reply(LocalProcess p, Map<String, dynamic> c,
    {bool success = true, Map<String, dynamic> data = const {}}) {
  if (c['id'] != null) {
    p.emit({'type': 'response', 'id': c['id'],
      'success': success, 'data': data, if (!success) 'error': 'fixture rejection'});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  late Workspaces ws;
  late SessionManager sessions;
  late String a, b, sa, sb;
  setUp(() async {
    f = Fixture(); ws = Workspaces(f.root);
    a = (Directory('${f.root.path}/A')..createSync()).path;
    b = (Directory('${f.root.path}/B')..createSync()).path;
    ws.desired = a; f.service.cwdOverride = a;
    sa = await ws.seedSession(a); sb = await ws.seedSession(b);
    sessions = SessionManager(service: f.service, workspace: ws);
  });
  tearDown(() async {
    f.release(ws.saveGate); f.release(ws.validateGate);
    await f.dispose();
  });

  test('session_lane_continuous_A_B_is_serial', () async {
    await f.service.start();
    final p = f.launcher.processes.single;
    final first = Completer<Map<String, dynamic>>();
    String? active;
    p.receive = (c) {
      if (c['type'] == 'switch_session') {
        active = c['sessionPath'] as String;
        if (!first.isCompleted) { first.complete(c); return; }
      }
      reply(p, c, data: {'sessionFile': active});
    };
    final one = sessions.switchSession(sa);
    final held = await first.future;
    final two = sessions.switchSession(sb);
    await tick();
    final countBeforeRelease = p.commands.where((c) => c['type'] == 'switch_session').length;
    reply(p, held); await one; await two;
    expect(countBeforeRelease, 1);
    expect(sessions.currentSessionFile, sb);
    expect(ws.desired, b); expect(f.service.cwdOverride, b);
  });

  test('session_lane_nested_rename_restores_before_next_switch', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    final held = Completer<Map<String, dynamic>>(); String? active = sa;
    p.receive = (c) {
      if (c['type'] == 'switch_session') active = c['sessionPath'] as String;
      if (c['type'] == 'set_session_name') { held.complete(c); return; }
      reply(p, c, data: {'sessionFile': active});
    };
    final rename = sessions.renameSession(sb, 'renamed', backTo: sa);
    final command = await held.future;
    final next = sessions.switchSession(sb); await tick(); reply(p, command);
    await rename; await next;
    expect(p.commands.where((c) => c['type'] == 'switch_session')
        .map((c) => c['sessionPath']).toList(), [sb, sa, sb]);
    expect(sessions.currentSessionFile, sb);
  });

  test('session_lane_start_then_workspace_waits_for_runtime', () async {
    f.startup.libsGate = Completer<void>();
    final start = f.service.start(); await f.startup.libsEntered.future;
    final enter = sessions.enterWorkspace(b); await tick();
    final desiredWhileStarting = ws.desired;
    f.release(f.startup.libsGate); await start; final result = await enter;
    expect(desiredWhileStarting, a);
    expect(result.ok, isTrue);
    expect(f.service.currentLaunchSpec!.spawnCwd, a);
    expect(f.launcher.processes.single.commands.any((c) => c['type'] == 'switch_session'), isTrue);
    expect(ws.desired, b);
  });

  test('session_lane_external_stop_never_triggers_fallback', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    p.receive = (c) { if (c['type'] != 'switch_session') reply(p, c); };
    final enter = sessions.enterWorkspace(b);
    await p.saw('switch_session'); await f.service.stop();
    final result = await enter;
    expect(result.ok, isFalse);
    expect(f.launcher.processes.length, 1);
    expect(f.service.isRunning, isFalse);
    expect(ws.desired, a);
  });

  test('session_lane_old_sync_cannot_overwrite_new_switch', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    final held = Completer<Map<String, dynamic>>(); String active = sa;
    p.receive = (c) {
      if (c['type'] == 'get_state' && !held.isCompleted) { held.complete(c); return; }
      if (c['type'] == 'switch_session') active = c['sessionPath'] as String;
      reply(p, c, data: {'sessionFile': active});
    };
    final refresh = sessions.syncSessionFile(); final old = await held.future;
    await sessions.switchSession(sb); reply(p, old, data: {'sessionFile': sa});
    await refresh;
    expect(sessions.currentSessionFile, sb);
  });

  test('session_lane_save_failure_does_not_restart_switched_process', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    p.receive = (c) => reply(p, c, data: {'sessionFile': sb});
    ws.failSave = true;
    final result = await outcome(sessions.enterWorkspace(b));
    expect(result, isNotNull);
    expect(p.commands.any((c) => c['type'] == 'switch_session'), isTrue);
    expect(f.launcher.processes.length, 1);
    expect(ws.desired, a);
    expect(sessions.effectiveWorkspace, b);
  });

  test('session_lane_fallback_restart_external_stop_wins', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    p.receive = (c) => reply(p, c, success: c['type'] != 'switch_session');
    f.native.stopGate = Completer<void>();
    final enter = sessions.enterWorkspace(b);
    await f.native.stopEntered.future;
    final stop = f.service.stop(); f.release(f.native.stopGate);
    final result = await enter; await stop;
    expect(result.ok, isFalse);
    expect(f.launcher.processes.length, 1);
    expect(f.service.isRunning, isFalse);
    expect(ws.desired, b);
    expect(sessions.effectiveWorkspace, isNull);
  });

  test('session_lane_nested_rename_external_restart_skips_restore', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    p.receive = (c) {
      if (c['type'] != 'set_session_name') reply(p, c, data: {'sessionFile': sb});
    };
    final rename = outcome(sessions.renameSession(sb, 'rename', backTo: sa));
    await p.saw('set_session_name'); await f.service.restart();
    expect(await rename, isNotNull);
    expect(f.launcher.processes.last.commands.where((c) => c['type'] == 'switch_session'), isEmpty);
    expect(f.launcher.processes.length, 2);
  });

  test('session_lane_owned_restart_handoff_keeps_queued_operation', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    final held = Completer<Map<String, dynamic>>();
    p.receive = (c) {
      if (c['type'] == 'switch_session') { held.complete(c); return; }
      reply(p, c);
    };
    final enter = sessions.enterWorkspace(b); final command = await held.future;
    final next = outcome(sessions.switchSession(sa));
    reply(p, command, success: false);
    expect((await enter).ok, isTrue);
    expect(await next, isNull);
    expect(f.service.currentLaunchSpec!.spawnCwd, b);
    expect(ws.desired, a);
    expect(sessions.effectiveWorkspace, a);
  });

  test('session_lane_failed_operation_does_not_poison_queue', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    p.receive = (c) => reply(p, c,
        success: c['sessionPath'] != sa, data: {'sessionFile': sb});
    final bad = outcome(sessions.switchSession(sa));
    final good = sessions.switchSession(sb);
    expect(await bad, isNotNull); await good;
    expect(sessions.currentSessionFile, sb);
    expect(ws.desired, b);
  });

  test('session_lane_revision_rejects_all_old_snapshot_commits', () async {
    await f.service.start();
    final ticket = sessions.captureRead()!;
    await sessions.switchSession(sb);
    expect(sessions.accepts(ticket), isFalse);
    expect(sessions.applyState({'sessionFile': sa}, ticket), isFalse);
    final newer = sessions.captureRead()!;
    await f.service.restart();
    expect(sessions.accepts(newer), isFalse);
    expect(await outcome(sessions.readRpc(newer, {'type': 'get_entries'})), isNotNull);
  });

  test('session_lane_offline_save_barrier_blocks_spawn_until_commit', () async {
    ws.saveGate = Completer<void>();
    final enter = sessions.enterWorkspace(b); await ws.saveEntered.future;
    final start = f.service.start(); await tick();
    expect(f.launcher.processes, isEmpty);
    f.release(ws.saveGate); expect((await enter).ok, isTrue); await start;
    expect(ws.desired, b);
    expect(f.service.currentLaunchSpec!.spawnCwd, b);
  });

  test('session_lane_start_during_workspace_validation', () async {
    ws.validateGate = Completer<void>();
    final enter = sessions.enterWorkspace(b); await ws.validateEntered.future;
    await f.service.start(); f.release(ws.validateGate);
    expect((await enter).ok, isTrue);
    expect(f.service.currentLaunchSpec!.spawnCwd, a);
    expect(sessions.effectiveWorkspace, b);
    expect(f.launcher.processes.single.commands.any((c) => c['type'] == 'switch_session'), isTrue);
  });

  test('session_lane_hung_save_blocks_spawn_but_not_stop', () async {
    ws.saveGate = Completer<void>();
    final enter = outcome(sessions.enterWorkspace(b)); await ws.saveEntered.future;
    final start = outcome(f.service.start());
    expect(await enter, isNotNull); expect(await start, isNotNull);
    await f.service.stop();
    expect(f.launcher.processes, isEmpty);
    f.release(ws.saveGate); await tick();
    expect(f.service.cwdOverride, b);
    await f.service.start();
    expect(f.service.currentLaunchSpec!.spawnCwd, b);
  });

  test('session_lane_fallback_spawn_failure_keeps_saved_not_effective', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    p.receive = (c) => reply(p, c, success: c['type'] != 'switch_session');
    f.launcher.fail = true;
    final result = await sessions.enterWorkspace(b);
    expect(result.ok, isFalse); expect(ws.desired, b);
    expect(f.service.cwdOverride, b); expect(sessions.effectiveWorkspace, isNull);
    expect(sessions.workspaceError, contains('已保存'));
  });

  test('session_lane_rejected_preference_write_preserves_desired', () async {
    SharedPreferences.resetStatic();
    const channel = MethodChannel('plugins.flutter.io/shared_preferences');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getAll') return {'flutter.workspace.current': a};
      if (call.method == 'setString' && (call.arguments as Map)['value'] == b) return false;
      return true;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      SharedPreferences.resetStatic();
    });
    final real = WorkspaceManager();
    expect(await real.currentPath(), a);
    expect(await outcome(real.setCurrentPath(b)), isNotNull);
    expect(await real.currentPath(), a);
  });

  test('session_lane_external_restart_waits_for_inflight_workspace_save', () async {
    await f.service.start();
    ws.saveGate = Completer<void>();
    final enter = outcome(sessions.enterWorkspace(b)); await ws.saveEntered.future;
    final restart = f.service.restart();
    await f.launcher.processes.single.saw('abort');
    f.release(ws.saveGate);
    expect(await enter, isNotNull); await restart;
    expect(ws.desired, b);
    expect(f.service.currentLaunchSpec!.spawnCwd, b);
    expect(sessions.effectiveWorkspace, b);
  });
}
