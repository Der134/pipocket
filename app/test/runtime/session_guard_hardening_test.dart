import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/engine_runtime_deps.dart';
import 'package:pipocket/session_manager.dart';
import 'engine_lifecycle_test.dart' show Fixture, LocalProcess, tick, outcome;
import 'session_runtime_test.dart' show Workspaces, reply;

class CompactDeadline extends EngineScheduler {
  bool expireCompact = false;
  @override
  Timer timer(Duration delay, void Function() action) =>
      super.timer(expireCompact && delay == const Duration(minutes: 10)
          ? const Duration(milliseconds: 60) : delay, action);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  late EngineService engine;
  late SessionManager sessions;
  late CompactDeadline deadlines;
  late LocalProcess p;
  setUp(() async {
    f = Fixture();
    deadlines = CompactDeadline();
    engine = EngineService(launcher: f.launcher, startupIo: f.startup,
        platform: f.native, scheduler: deadlines);
    sessions = SessionManager(service: engine, workspace: Workspaces(f.root));
    sessions.detachConsumer(sessions.attachConsumer());
    await engine.start();
    p = f.launcher.processes.single..allowPrompt = true;
    await tick();
  });
  tearDown(() async { await engine.stop(); await f.dispose(); });
  Future<Object?> call(Future<dynamic> Function() action) async {
    try { await action(); return null; } catch (e) { return e; }
  }
  Future<void> active() async { p.emit({'type': 'agent_start'}); await tick(); }
  Map<String, dynamic> message() => {'type': 'prompt', 'message': 'local fixed fixture'};

  test('prompt_during_compact_is_rejected', () async {
    final held = Completer<Map<String, dynamic>>();
    p.receive = (c) { if (c['type'] == 'compact') { held.complete(c); } else { reply(p, c); } };
    final compacting = outcome(sessions.compact());
    final command = await held.future;
    final error = await call(() => sessions.runPrompt(message()));
    reply(p, command); await compacting;
    expect(error, isA<RpcException>());
    expect(p.commands.where((c) => c['type'] == 'prompt'), isEmpty);
  });

  test('self_test_during_active_run_is_rejected', () async {
    await active();
    expect(await call(() => sessions.runPrompt(message())), isA<RpcException>());
    expect(p.commands.where((c) => c['type'] == 'prompt'), isEmpty);
    final chat = File('lib/chat_page.dart').readAsStringSync();
    final page = File('lib/ui/engine_page.dart').readAsStringSync();
    expect(chat.contains("_sess.runPrompt({'type': 'prompt', 'message': text})"), isTrue);
    expect(page.contains("_sess.runPrompt({'type': 'prompt', 'message': '连通性自检"), isTrue);
    final selfTest = chat.split('Future<void> _selfTest() async {')[1].split('void _onEngineSelfTestReceipt')[0];
    expect(selfTest.indexOf('_sess.runPrompt'), lessThan(selfTest.indexOf('_reducer.msgs.add')));
  });

  test('steer_during_active_run_is_allowed_without_new_run_lock', () async {
    final api = sessions;
    expect(await call(() => api.steerPrompt(message())), isA<RpcException>());
    await active();
    p.receive = (c) => reply(p, c, data: {'disposition': 'handled'});
    await api.steerPrompt(message());
    await api.followUpPrompt(message());
    expect(p.commands.where((c) => c['type'] == 'prompt')
        .map((c) => c['streamingBehavior']), ['steer', 'followUp']);
    expect(engine.activeRun, isTrue);
    expect(engine.hasRunBarrier, isTrue);
    p.emit({'type': 'agent_settled'}); await tick();
    expect(engine.hasRunBarrier, isFalse);
  });

  test('compact_timeout_keeps_guard', () async {
    deadlines.expireCompact = true;
    p.receive = (c) { if (c['type'] != 'compact') reply(p, c); };
    expect(await call(() => sessions.compact()), isA<RpcException>());
    expect(engine.compactInFlight, isTrue);
    expect(engine.hasRunBarrier, isTrue);
    p.emit({'type': 'agent_settled'}); await tick();
    expect(engine.hasRunBarrier, isTrue);
    expect(await call(() => sessions.runPrompt(message())), isA<RpcException>());
    await engine.stop();
    expect(engine.hasRunBarrier, isFalse);
  });

  test('prompt_prewrite_failure_releases_intent', () async {
    await p.stdin.close();
    expect(await call(() => sessions.runPrompt(message())), isA<RpcNotWrittenException>());
    expect(p.commands.where((c) => c['type'] == 'prompt'), isEmpty);
    expect(engine.hasRunBarrier, isFalse);
  });

  test('abort_during_run_intent_or_unknown_is_allowed', () async {
    p.receive = (c) { if (c['type'] != 'prompt') reply(p, c); };
    final sending = call(() => sessions.runPrompt(message(), timeout: const Duration(milliseconds: 100)));
    await p.saw('prompt');
    expect(engine.activeRun, isFalse);
    expect(await call(sessions.abortRun), isNull);
    expect(engine.hasRunBarrier, isTrue);
    expect(await sending, isA<RpcException>());
    expect(await call(() => sessions.runPrompt(message())), isA<RpcException>());
    expect(p.commands.where((c) => c['type'] == 'prompt').length, 1);
    expect(await call(sessions.abortRun), isNull);
    expect(p.commands.where((c) => c['type'] == 'abort').length, 2);
    expect(engine.hasRunBarrier, isTrue);
  });

  test('abort_failure_does_not_mark_tools', () async {
    await active();
    p.receive = (c) => reply(p, c, success: c['type'] != 'abort');
    expect(await call(sessions.abortRun), isA<RpcException>());
    expect(engine.hasRunBarrier, isTrue);
    // UI wiring contract: an abort receipt is not a tool completion event.
    final source = File('lib/chat_page.dart').readAsStringSync();
    final stop = source.split('Future<void> _stop() async {')[1].split('// ----------')[0];
    expect(stop.contains('markRunningToolsAborted'), isFalse);
    expect(stop.contains('停止中/请稍候'), isTrue);
    expect(stop.contains('redactForUi(e)'), isTrue);
  });

  test('finishing_one_intent_preserves_other_request', () {
    final first = engine.beginRunIntent();
    final second = engine.beginRunIntent();
    engine.finishRunIntent(second);
    expect(engine.hasRunBarrier, isTrue);
    engine.finishRunIntent(second); // A duplicate receipt cannot release first.
    expect(engine.hasRunBarrier, isTrue);
    engine.finishRunIntent(first);
    expect(engine.hasRunBarrier, isFalse);
  });

  test('compact_rejection_and_prewrite_failure_release_guard', () async {
    p.receive = (c) => reply(p, c, success: c['type'] != 'compact');
    expect((await sessions.compact())['success'], isFalse);
    expect(engine.compactInFlight, isFalse);
    expect(engine.hasRunBarrier, isFalse);
    await p.stdin.close();
    expect(await call(() => sessions.compact()), isA<RpcNotWrittenException>());
    expect(engine.compactInFlight, isFalse);
    expect(engine.hasRunBarrier, isFalse);
  });
}
