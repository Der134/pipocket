import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/engine_runtime_deps.dart';
import 'package:pipocket/session_manager.dart';
import 'engine_lifecycle_test.dart' show Fixture, LocalProcess, tick;
import 'session_runtime_test.dart' show Workspaces, reply;

class WatchTimer implements Timer {
  WatchTimer(this.delay, this.action);
  final Duration delay;
  final void Function() action;
  bool live = true;
  @override bool get isActive => live;
  @override int get tick => live ? 0 : 1;
  @override void cancel() { live = false; }
  void fire() { if (live) { live = false; action(); } }
}

class WatchClock extends EngineScheduler {
  final watches = <WatchTimer>[];
  @override Timer timer(Duration delay, void Function() action) {
    if (delay == const Duration(seconds: 3) || delay == const Duration(seconds: 10)) {
      final timer = WatchTimer(delay, action); watches.add(timer); return timer;
    }
    return super.timer(delay, action);
  }
  void fire(int seconds) {
    for (final t in watches.toList()) { if (t.delay.inSeconds == seconds) t.fire(); }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  late EngineService engine;
  late SessionManager sessions;
  late WatchClock clock;
  late LocalProcess p;
  late Object consumer;
  late StreamSubscription<Map<String, dynamic>> sub;
  final events = <Map<String, dynamic>>[];
  setUp(() async {
    f = Fixture(); clock = WatchClock();
    engine = EngineService(launcher: f.launcher, startupIo: f.startup,
        platform: f.native, scheduler: clock);
    sessions = SessionManager(service: engine, workspace: Workspaces(f.root));
    consumer = sessions.attachConsumer();
    events.clear(); sub = engine.events.listen(events.add);
    await engine.start(); p = f.launcher.processes.single..allowPrompt = true;
    await tick();
  });
  tearDown(() async { await sub.cancel(); await engine.stop(); await f.dispose(); });
  Future<void> emit(String type, [Map<String, dynamic> data = const {}]) async {
    p.emit({'type': type, ...data}); await tick();
  }
  void ack(Map<String, dynamic> event) {
    final stamp = event['_pipocket'] as EngineEventStamp;
    sessions.ackRunSettled(stamp.seq, sessions.captureRead()!, consumer: consumer);
  }
  Map<String, dynamic> settled() => events.lastWhere((e) => e['type'] == 'agent_settled');

  test('event_ack_barrier_blocks_switch_until_consumed', () async {
    await emit('agent_start'); sub.pause(); await emit('agent_settled');
    expect(engine.hasRunBarrier, isTrue);
    expect(events.where((e) => e['type'] == 'agent_settled'), isEmpty);
    await expectLater(sessions.newSession(), throwsA(isA<RpcException>()));
    sub.resume(); await tick(); ack(settled()); expect(engine.hasRunBarrier, isFalse);
  });
  test('settled_ack_releases_draining', () async {
    await emit('agent_start'); await emit('agent_settled');
    expect(engine.hasRunBarrier, isTrue); ack(settled());
    expect(engine.hasRunBarrier, isFalse);
  });
  test('late_ack_cannot_release_new_activity', () async {
    await emit('agent_start'); await emit('agent_settled'); final old = settled();
    await emit('agent_start'); ack(old);
    expect(engine.activeRun, isTrue); expect(engine.hasRunBarrier, isTrue);
  });
  test('queue_update_nonempty_blocks_release', () async {
    await emit('agent_start');
    await emit('queue_update', {'steering': <String>[], 'followUp': ['fixed local message']});
    await emit('agent_settled'); ack(settled());
    expect(engine.hasRunBarrier, isTrue);
    await emit('queue_update', {'steering': <String>[], 'followUp': <String>[]});
    expect(engine.hasRunBarrier, isFalse);
  });
  test('follow_up_intent_survives_current_settled', () async {
    await emit('agent_start');
    p.receive = (c) => reply(p, c, data: {'disposition': 'queued'});
    await sessions.followUpPrompt({'message': 'fixed local message'});
    await emit('queue_update', {'steering': <String>[], 'followUp': ['fixed local message']});
    await emit('agent_settled'); ack(settled());
    await emit('queue_update', {'steering': <String>[], 'followUp': <String>[]});
    expect(engine.hasRunBarrier, isTrue);
    await emit('agent_start'); await emit('agent_settled'); ack(settled());
    expect(engine.runUnknown, isTrue); expect(engine.hasRunBarrier, isTrue);
    await engine.stop(); await engine.start(); expect(engine.hasRunBarrier, isFalse);
  });
  test('steer_intent_released_on_current_settled', () async {
    await emit('agent_start');
    p.receive = (c) => reply(p, c, data: {'disposition': 'queued'});
    await sessions.steerPrompt({'message': 'fixed local message'});
    await emit('agent_settled'); expect(engine.hasRunBarrier, isTrue);
    ack(settled()); expect(engine.hasRunBarrier, isFalse);
  });
  test('abort_without_settled_marks_unknown', () async {
    await emit('agent_start'); await sessions.abortRun(); clock.fire(3);
    expect(engine.abortUnconfirmed, isTrue);
    expect(engine.hasRunBarrier, isTrue);
    await emit('agent_settled'); ack(settled());
    expect(engine.runUnknown, isTrue); expect(engine.hasRunBarrier, isTrue);
  });
  test('page_unmount_detach_does_not_deadlock', () async {
    await emit('agent_start'); await emit('agent_settled');
    expect(engine.hasRunBarrier, isTrue);
    sessions.detachConsumer(consumer);
    expect(engine.hasRunBarrier, isFalse);
    await emit('agent_start'); await emit('agent_settled');
    expect(engine.hasRunBarrier, isFalse);
  });
  test('old_settled_ack_does_not_clear_new_run', () async {
    await emit('agent_start'); await emit('agent_settled'); final old = settled(); ack(old);
    await sessions.runPrompt({'type': 'prompt', 'message': 'fixed local message'});
    await emit('agent_start'); ack(old);
    expect(engine.hasRunBarrier, isTrue);
    await emit('agent_settled'); ack(settled()); expect(engine.hasRunBarrier, isFalse);
  });

  test('detach_waits_for_other_consumer_and_rejects_stale_revision', () async {
    final other = sessions.attachConsumer();
    await emit('agent_start'); await emit('agent_settled');
    final stamp = settled()['_pipocket'] as EngineEventStamp;
    final ticket = sessions.captureRead()!;
    sessions.ackRunSettled(stamp.seq, (engine: ticket.engine, revision: ticket.revision + 1), consumer: consumer);
    expect(engine.isDraining, isTrue);
    sessions.detachConsumer(other);
    expect(engine.isDraining, isTrue);
    ack(settled()); expect(engine.isDraining, isFalse);
  });
  test('abort_total_deadline_and_generation_cleanup_cancel_watchdog', () async {
    await emit('agent_start');
    final held = Completer<Map<String, dynamic>>();
    p.receive = (c) { if (c['type'] == 'abort' && !held.isCompleted) { held.complete(c); } else { reply(p,c); } };
    final aborting = sessions.abortRun(); final command = await held.future;
    clock.fire(10); expect(engine.abortUnconfirmed, isTrue);
    reply(p, command); await aborting;
    await engine.stop();
    await engine.start(); clock.fire(3); clock.fire(10);
    expect(engine.hasRunBarrier, isFalse); expect(engine.runUnknown, isFalse);
  });
  test('settled_ack_before_abort_response_cancels_both_deadlines', () async {
    await emit('agent_start');
    final held = Completer<Map<String, dynamic>>();
    p.receive = (c) { if (c['type'] == 'abort' && !held.isCompleted) { held.complete(c); } else { reply(p,c); } };
    final aborting = sessions.abortRun(); final command = await held.future;
    await emit('agent_settled'); ack(settled());
    reply(p, command); await aborting; clock.fire(3); clock.fire(10);
    expect(engine.hasRunBarrier, isFalse); expect(engine.abortUnconfirmed, isFalse);
  });
  test('queue_empty_before_ack_does_not_reassign_follow_up', () async {
    await emit('agent_start');
    p.receive = (c) => reply(p,c,data: {'disposition': 'queued'});
    await sessions.followUpPrompt({'message': 'fixed local message'});
    await emit('queue_update', {'steering': <String>[], 'followUp': ['fixed local message']});
    await emit('agent_settled'); final old = settled();
    await emit('queue_update', {'steering': <String>[], 'followUp': <String>[]});
    ack(old); expect(engine.hasRunBarrier, isTrue);
    await emit('agent_start'); await emit('agent_settled'); ack(settled());
    expect(engine.runUnknown, isTrue); expect(engine.hasRunBarrier, isTrue);
    await engine.stop(); await engine.start(); expect(engine.hasRunBarrier, isFalse);
  });
  test('abort_intent_before_start_accepts_its_later_settled_ack', () async {
    await sessions.runPrompt({'type': 'prompt', 'message': 'fixed local message'});
    await sessions.abortRun();
    await emit('agent_start'); await emit('agent_settled'); ack(settled());
    clock.fire(3); clock.fire(10);
    expect(engine.hasRunBarrier, isFalse); expect(engine.abortUnconfirmed, isFalse);
  });
}
