import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/session_manager.dart';
import 'engine_lifecycle_test.dart' show Fixture, LocalProcess, tick;
import 'session_runtime_test.dart' show Workspaces, reply;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  late Workspaces ws;
  late SessionManager sessions;
  late EngineService engine;
  late LocalProcess p;
  late String a, b, sa, sb;
  setUp(() async {
    f = Fixture(); ws = Workspaces(f.root);
    a = (Directory('${f.root.path}/A')..createSync()).path;
    b = (Directory('${f.root.path}/B')..createSync()).path;
    ws.desired = a; f.service.cwdOverride = a;
    sa = await ws.seedSession(a); sb = await ws.seedSession(b);
    sessions = SessionManager(service: f.service, workspace: ws);
    engine = f.service;
    sessions.detachConsumer(sessions.attachConsumer());
    await f.service.start(); p = f.launcher.processes.single; p.allowPrompt = true;
  });
  tearDown(() async { f.release(ws.saveGate); f.release(ws.validateGate); await f.dispose(); });

  Future<Object?> call(dynamic Function() fn) async {
    try { await fn(); return null; } catch (e) { return e; }
  }
  Future<dynamic> prompt(Map<String, dynamic> command, {Duration? timeout = const Duration(seconds: 30)}) =>
      sessions.runPrompt(command, timeout: timeout);
  Future<dynamic> abort() => sessions.abortRun();
  Future<dynamic> compact() => sessions.compact();
  bool getBarrier() => engine.hasRunBarrier;
  bool sessionBusy() => sessions.isBusy;
  Future<void> active() async { p.emit({'type': 'agent_start'}); await tick(); }

  test('prompt_during_switch_is_rejected', () async {
    final held = Completer<Map<String, dynamic>>();
    p.receive = (c) { if (c['type'] == 'switch_session') { held.complete(c); } else { reply(p,c); } };
    final switching = sessions.switchSession(sb); final cmd = await held.future;
    final err = await call(() => prompt({'type':'prompt','message':'local fixture'}));
    reply(p,cmd); await switching;
    expect(err, isA<RpcException>());
    expect(p.commands.where((c)=>c['type']=='prompt'), isEmpty);
  });
  test('prompt_after_switch_success_lands_in_target', () async {
    String? current = sa;
    p.receive = (c) { if (c['type']=='switch_session') current=c['sessionPath'] as String; reply(p,c,data:{'sessionFile':current, 'disposition':'handled'}); };
    await sessions.switchSession(sb);
    await prompt({'type':'prompt','message':'local fixture'});
    expect(current, sb); expect(p.commands.where((c)=>c['type']=='prompt').length,1);
  });
  test('switch_during_active_run_is_rejected', () async {
    await active(); final err=await call(()=>sessions.switchSession(sb));
    expect(err,isA<RpcException>()); expect(p.commands.where((c)=>c['type']=='switch_session'),isEmpty);
  });
  test('prompt_intent_before_agent_start_blocks_switch', () async {
    final held=Completer<Map<String,dynamic>>();
    p.receive=(c){ if(c['type']=='prompt') { held.complete(c); } else {reply(p,c);} };
    final sending = call(()=>prompt({'type':'prompt','message':'local fixture'}));
    final cmd=await held.future; final err=await call(()=>sessions.switchSession(sb));
    expect(err,isA<RpcException>()); reply(p,cmd,data:{'disposition':'handled'}); await sending;
  });
  for (final action in ['abort','compact']) {
    test('${action}_during_switch_is_rejected', () async {
      final held=Completer<Map<String,dynamic>>();
      p.receive=(c){ if(c['type']=='switch_session') { held.complete(c); } else {reply(p,c);} };
      final switching=sessions.switchSession(sb); final cmd=await held.future;
      final err=await call(()=>action=='abort' ? abort() : compact());
      reply(p,cmd); await switching;
      expect(err,isA<RpcException>()); expect(p.commands.where((c)=>c['type']==action),isEmpty);
    });
  }
  test('self_test_and_slash_share_guard', () async {
    final chat = File('lib/chat_page.dart').readAsStringSync();
    final enginePage = File('lib/ui/engine_page.dart').readAsStringSync();
    expect(chat.contains("_sess.runPrompt({'type': 'prompt', 'message': text})"), isTrue);
    expect(chat.contains("_sess.runPrompt({'type': 'prompt', 'message': msg}, timeout: null)"), isTrue);
    expect(enginePage.contains("_sess.runPrompt({'type': 'prompt', 'message': '连通性自检"), isTrue);
    await active();
    final start=await call(()=>sessions.switchSession(sb)); expect(start,isA<RpcException>());
    p.emit({'type':'agent_settled'}); await tick();
    final first=await call(()=>prompt({'type':'prompt','message':'local fixture'}));
    expect(first,isNull); expect(getBarrier(),isTrue);
    final err=await call(()=>prompt({'type':'prompt','message':'/local-fixture'}, timeout:null));
    expect(err,isA<RpcException>());
    p.emit({'type':'agent_settled'}); await tick();
    expect(await call(()=>prompt({'type':'prompt','message':'/local-fixture'}, timeout:null)),isNull);
  });
  test('guard_released_after_switch_failure', () async {
    p.receive=(c){ reply(p,c,success:c['type']!='switch_session'); };
    expect(await call(()=>sessions.switchSession(sb)),isA<RpcException>());
    expect(sessionBusy(),isFalse);
    final err=await call(()=>prompt({'type':'prompt','message':'local fixture'}));
    expect(err,isNull);
  });
  test('prompt_timeout_enters_unknown_and_blocks_switch', () async {
    p.receive=(c){ if(c['type']!='prompt') reply(p,c); };
    final err=await call(()=>prompt({'type':'prompt','message':'local fixture'},timeout:const Duration(milliseconds:50)));
    expect(err,isA<RpcException>()); expect(getBarrier(),isTrue);
    expect(await call(()=>sessions.switchSession(sb)),isA<RpcException>());
  });
  test('settled_before_prompt_timeout_remains_unknown', () async {
    final held = Completer<void>();
    p.receive=(c){ if(c['type']=='prompt') { held.complete(); } else { reply(p,c); } };
    final sending=call(()=>prompt({'type':'prompt','message':'local fixture'},timeout:const Duration(milliseconds:100)));
    await held.future; p.emit({'type':'agent_start'}); p.emit({'type':'agent_settled'});
    expect(await sending,isA<RpcException>());
    expect(engine.hasRunBarrier,isTrue);
    expect(await call(()=>sessions.switchSession(sb)),isA<RpcException>());
  });
  test('old_generation_events_cannot_clear_new_guard', () async {
    await active(); final old=p..keepStdout=true; await f.service.restart();
    final next=f.launcher.processes.last; next.allowPrompt=true;
    next.emit({'type':'agent_start'}); await tick();
    expect(old.out.isClosed,isFalse);
    old.emit({'type':'agent_settled'}); await tick();
    expect(getBarrier(),isTrue);
    expect(await call(()=>sessions.switchSession(sb)),isA<RpcException>());
  });
  test('handled_and_settled_release_only_the_current_gate', () async {
    p.receive=(c) { reply(p,c,data:{'disposition':'handled'}); };
    await prompt({'type':'prompt','message':'local fixture'});
    expect(getBarrier(),isFalse);
    await active(); expect(getBarrier(),isTrue);
    p.emit({'type':'agent_settled'}); await tick(); expect(getBarrier(),isFalse);
  });
  test('mutation_reservation_is_synchronous', () async {
    final held=Completer<Map<String,dynamic>>();
    p.receive=(c){ if(c['type']=='switch_session') { held.complete(c); } else {reply(p,c);} };
    final switching=sessions.switchSession(sb);
    expect(sessions.isBusy,isTrue);
    expect(await call(()=>prompt({'type':'prompt','message':'local fixture'})),isA<RpcException>());
    reply(p,await held.future); await switching; expect(sessions.isBusy,isFalse);
  });
  test('compact_allows_abort_but_blocks_switch', () async {
    final held=Completer<Map<String,dynamic>>();
    p.receive=(c){ if(c['type']=='compact') { held.complete(c); } else {reply(p,c);} };
    final work=sessions.compact(); final cmd=await held.future;
    expect(engine.hasRunBarrier,isTrue);
    expect(await call(()=>sessions.switchSession(sb)),isA<RpcException>());
    await sessions.abortRun();
    expect(p.commands.any((c)=>c['type']=='abort'),isTrue);
    reply(p,cmd); await work;
    expect(engine.hasRunBarrier,isTrue); // The abort receipt is not a consumed settled event.
    p.emit({'type':'agent_settled'}); await tick();
    expect(engine.hasRunBarrier,isFalse);
  });
}
