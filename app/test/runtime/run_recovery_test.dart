import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pipocket/ui/run_recovery.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/session_manager.dart';
import 'engine_lifecycle_test.dart' show Fixture, LocalProcess, tick, outcome, RetryMarker;
import 'session_runtime_test.dart' show Workspaces, reply;
import 'settled_barrier_test.dart' show WatchClock, WatchTimer;

class RecoveryClock extends WatchClock {
  @override Timer timer(Duration delay, void Function() action) {
    if (delay == const Duration(seconds: 2)) {
      final t = WatchTimer(delay, action); watches.add(t); return t;
    }
    return super.timer(delay, action);
  }
}

class RecoveryNoticeService extends EngineService {
  bool unknown = true;
  int stops = 0;
  @override bool get runUnknown => unknown;
  @override Future<void> stop() async {
    stops++; unknown = false; runBarrierVersion.value++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  late EngineService engine;
  late SessionManager sessions;
  late RecoveryClock clock;
  late LocalProcess p;
  late Object consumer;
  late StreamSubscription<Map<String, dynamic>> sub;
  late String target;
  final events = <Map<String, dynamic>>[];
  setUp(() async {
    f = Fixture(); clock = RecoveryClock();
    engine = EngineService(launcher: f.launcher, startupIo: f.startup,
        platform: f.native, scheduler: clock);
    final ws = Workspaces(f.root);
    target = await ws.seedSession(f.root.path);
    sessions = SessionManager(service: engine, workspace: ws);
    consumer = sessions.attachConsumer();
    events.clear(); sub = engine.events.listen(events.add);
    await engine.start(); p = f.launcher.processes.single..allowPrompt = true;
    await tick();
  });
  tearDown(() async { await sub.cancel(); await engine.stop(); await f.dispose(); });
  Future<void> emit(String type, [Map<String, dynamic> data = const {}]) async {
    p.emit({'type': type, ...data}); await tick();
  }
  void ack() {
    final stamp = events.lastWhere((e) => e['type'] == 'agent_settled')['_pipocket'] as EngineEventStamp;
    sessions.ackRunSettled(stamp.seq, sessions.captureRead()!, consumer: consumer);
  }
  test('ack_timeout_enters_unknown', () async {
    await emit('agent_start'); await emit('agent_settled'); clock.fire(2);
    expect(engine.runUnknown, isTrue); expect(engine.hasRunBarrier, isTrue);
    ack(); expect(engine.hasRunBarrier, isTrue);
  });
  test('paused_consumer_does_not_deadlock', () async {
    sub.pause(); await emit('agent_start'); await emit('agent_settled'); clock.fire(2);
    expect(engine.runUnknown, isTrue);
    await engine.stop(); expect(engine.isDraining, isFalse);
    sub.resume(); await tick();
  });
  test('queue_empty_after_ack_with_unconfirmed_intent_enters_unknown', () async {
    await emit('agent_start');
    p.receive = (c) => reply(p, c, data: {'disposition': 'queued'});
    await sessions.followUpPrompt({'message': 'fixed follow-up'});
    await emit('queue_update', {'steering': <String>[], 'followUp': ['fixed follow-up']});
    await emit('agent_settled'); ack();
    await emit('queue_update', {'steering': <String>[], 'followUp': <String>[]});
    expect(engine.runUnknown, isTrue); expect(engine.hasRunBarrier, isTrue);
  });
  test('stop_and_switch_uses_new_generation', () async {
    final old = engine.sessionToken;
    await emit('agent_start');
    f.launcher.gate = Completer<void>();
    final switching = sessions.stopAndSwitchSession(target);
    for (var i = 0; i < 100 && f.launcher.processes.length < 2; i++) { await tick(); }
    final next = f.launcher.processes.last;
    next.receive = (c) => reply(next, c, data: {'sessionFile': target});
    f.release(f.launcher.gate); await switching;
    expect(engine.sessionToken.generationId, isNot(old.generationId));
    expect(p.commands.where((c) => c['type'] == 'switch_session'), isEmpty);
    expect(p.exited.isCompleted, isTrue);
    expect(f.launcher.processes.last.commands.where((c) => c['type'] == 'switch_session')
        .single['sessionPath'], target);
    expect(sessions.currentSessionFile, target); expect(sessions.isBusy, isFalse);
  });
  test('fast_switch_still_used_when_idle', () async {
    final old = engine.sessionToken;
    await sessions.switchSession(target);
    expect(engine.sessionToken, old); expect(f.launcher.processes, hasLength(1));
    expect(p.commands.where((c) => c['type'] == 'switch_session').single['sessionPath'], target);
  });
  testWidgets('abort_continue_wait_can_reopen_notice', (tester) async {
    final notice = RecoveryNoticeService();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RunRecoveryBanner(service: notice))));
    await tester.tap(find.byKey(const ValueKey('run-recovery'))); await tester.pumpAndSettle();
    expect(find.text('未确认停止'), findsOneWidget);
    await tester.tap(find.text('继续等待')); await tester.pumpAndSettle();
    expect(notice.runUnknown, isTrue); expect(notice.stops, 0);
    await tester.tap(find.byKey(const ValueKey('run-recovery'))); await tester.pumpAndSettle();
    expect(find.text('停止引擎'), findsOneWidget);
    await tester.tap(find.text('停止引擎'));
    await tester.pumpAndSettle();
    expect(notice.stops, 1); expect(notice.runUnknown, isFalse);
    expect(find.byKey(const ValueKey('run-recovery')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test('reducer_exception_does_not_leave_draining', () async {
    await emit('agent_start'); await emit('agent_settled');
    final event = events.lastWhere((e) => e['type'] == 'agent_settled');
    expect(() => sessions.consumeRunEvent(event, consumer,
        () => throw StateError('controlled reducer failure')), throwsA(isA<StateError>()));
    expect(engine.runUnknown, isTrue);
    expect(engine.hasRunBarrier, isTrue);
    expect(engine.isDraining, isFalse);
  });
  test('queue_update_field_names_match_fixture', () async {
    final fixture = jsonDecode(File('test/runtime/fixtures/queue_update_pi130.json').readAsStringSync()) as Map<String, dynamic>;
    final frames = (fixture['frames'] as List).cast<Map<String, dynamic>>();
    expect(frames.first.keys.toSet(), {'type', 'steering', 'followUp'});
    expect(frames.first['steering'], isEmpty); expect(frames.first['followUp'], isEmpty);
    p.emit(Map<String, dynamic>.from(frames.last)); await tick();
    expect(engine.hasRunBarrier, isTrue);
    p.emit(Map<String, dynamic>.from(frames.first)); await tick();
    expect(engine.hasRunBarrier, isFalse);
  });
  test('queue_empty_after_response_release_clears_barrier', () async {
    await emit('agent_start');
    final held = Completer<Map<String, dynamic>>();
    p.receive = (c) { if (c['type'] == 'prompt') { held.complete(c); } else { reply(p, c); } };
    final prompt = sessions.followUpPrompt({'message': 'fixed follow-up'});
    final command = await held.future;
    await emit('queue_update', {'steering': <String>[], 'followUp': ['fixed follow-up']});
    await emit('agent_settled'); ack();
    reply(p, command, data: {'disposition': 'handled'}); await prompt;
    await emit('queue_update', {'steering': <String>[], 'followUp': <String>[]});
    expect(engine.hasRunBarrier, isFalse); expect(engine.runUnknown, isFalse);
  });
  test('ack_deadline_cancelled_on_ack_and_generation_cleanup', () async {
    await emit('agent_start'); await emit('agent_settled'); ack(); clock.fire(2);
    expect(engine.runUnknown, isFalse);
    await emit('agent_settled'); await engine.stop(); await engine.start(); clock.fire(2);
    expect(engine.runUnknown, isFalse); expect(engine.hasRunBarrier, isFalse);
  });
  test('stop_and_switch_start_failure_keeps_unknown', () async {
    await emit('agent_start'); f.launcher.fail = true;
    expect(await outcome(sessions.stopAndSwitchSession(target)), isNotNull);
    expect(engine.runUnknown, isTrue); expect(engine.hasRunBarrier, isTrue);
    expect(sessions.currentSessionFile, isNull); expect(sessions.isBusy, isFalse);
    expect(p.commands.where((c) => c['type'] == 'switch_session'), isEmpty);
    f.launcher.fail = false;
    await sessions.stopAndSwitchSession(target);
    expect(engine.runUnknown, isFalse);
  });
  test('stop_and_switch_stop_failure_does_not_spawn', () async {
    await sub.cancel(); await engine.stop();
    final marker = RetryMarker();
    engine = EngineService(launcher: f.launcher, startupIo: f.startup,
        platform: f.native, scheduler: clock, marker: marker);
    sessions = SessionManager(service: engine, workspace: Workspaces(f.root));
    sub = engine.events.listen(events.add);
    await engine.start(); p = f.launcher.processes.last;
    await emit('agent_start'); marker.failRemoval = true;
    final count = f.launcher.processes.length;
    expect(await outcome(sessions.stopAndSwitchSession(target)), isNotNull);
    expect(f.launcher.processes, hasLength(count));
    expect(engine.runUnknown, isTrue); expect(sessions.isBusy, isFalse);
    expect(p.commands.where((c) => c['type'] == 'switch_session'), isEmpty);
    await engine.forceReset(); expect(engine.runUnknown, isFalse);
  });
  test('external_stop_cancels_isolated_switch', () async {
    await emit('agent_start');
    final switching = outcome(sessions.stopAndSwitchSession(target));
    await p.killRequested.future;
    await engine.stop();
    expect(await switching, isA<SessionOperationCancelled>());
    expect(f.launcher.processes, hasLength(1)); expect(sessions.isBusy, isFalse);
    expect(p.commands.where((c) => c['type'] == 'switch_session'), isEmpty);
  });
  test('retired_generation_event_does_not_reach_reducer_after_recovery', () async {
    await emit('agent_start'); await emit('message_start', {'message': {'role': 'assistant'}});
    final oldEvent = events.last;
    await sessions.stopAndSwitchSession(target);
    var consumed = false;
    sessions.consumeRunEvent(oldEvent, consumer, () { consumed = true; });
    expect(consumed, isFalse);
  });
  test('stop_and_enter_workspace_uses_new_generation_and_saves_target', () async {
    final old = engine.sessionToken;
    final workspace = Directory('${f.root.path}/next')..createSync();
    await emit('agent_start');
    f.launcher.gate = Completer<void>();
    final entering = sessions.stopAndEnterWorkspace(workspace.path);
    for (var i = 0; i < 100 && f.launcher.processes.length < 2; i++) { await tick(); }
    final next = f.launcher.processes.last;
    String? selected;
    next.receive = (c) {
      if (c['type'] == 'switch_session') selected = c['sessionPath'] as String;
      reply(next, c, data: {'sessionFile': selected});
    };
    f.release(f.launcher.gate);
    expect((await entering).ok, isTrue);
    expect(engine.sessionToken.generationId, isNot(old.generationId));
    expect(sessions.effectiveWorkspace, workspace.path);
    expect(engine.cwdOverride, workspace.path);
    expect(p.commands.where((c) => c['type'] == 'switch_session'), isEmpty);
  });
}
