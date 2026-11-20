import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/engine_runtime_deps.dart';
import 'package:pipocket/ui/engine_page.dart';

Future<void> tick([int ms = 20]) => Future<void>.delayed(Duration(milliseconds: ms));
Future<Object?> outcome(Future<dynamic> future) async {
  try { await future; return null; } catch (e) { return e; }
}

class InputConsumer implements StreamConsumer<List<int>> {
  InputConsumer(this.receive);
  final void Function(List<int>) receive;
  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final bytes in stream) { receive(bytes); }
  }
  @override
  Future<void> close() async {}
}

class LocalProcess implements Process {
  LocalProcess(this.pid) {
    stdin = IOSink(InputConsumer((bytes) {
      buffer += utf8.decode(bytes);
      while (buffer.contains('\n')) {
        final split = buffer.indexOf('\n');
        final command = jsonDecode(buffer.substring(0, split)) as Map<String, dynamic>;
        buffer = buffer.substring(split + 1);
        commands.add(command);
        final received = seen.putIfAbsent('${command['type']}', Completer<void>.new);
        if (!received.isCompleted) received.complete();
        if (command['type'] == 'prompt' && !allowPrompt) throw StateError('MODEL CALL FORBIDDEN');
        if (receive != null) { receive!(command); continue; }
        if (command['id'] != null && command['type'] != 'hold') {
          emit({'type': 'response', 'id': command['id'], 'success': true,
            'data': {'commands': <dynamic>[], 'value': 'fixed'}});
        }
      }
    }));
  }
  void Function(Map<String, dynamic>)? receive;
  bool allowPrompt = false;
  String buffer = '';
  final out = StreamController<List<int>>();
  final err = StreamController<List<int>>();
  final exited = Completer<int>();
  final commands = <Map<String, dynamic>>[];
  final kills = <ProcessSignal>[];
  final seen = <String, Completer<void>>{};
  final killRequested = Completer<void>();
  Future<void> saw(String type) => seen.putIfAbsent(type, Completer<void>.new).future;
  bool killExits = true;
  bool keepStdout = false;
  @override final int pid;
  @override late IOSink stdin;
  @override Stream<List<int>> get stdout => out.stream;
  @override Stream<List<int>> get stderr => err.stream;
  @override Future<int> get exitCode => exited.future;
  void emit(Map<String, dynamic> frame, {bool newline = true}) {
    if (!out.isClosed) out.add(utf8.encode('${jsonEncode(frame)}${newline ? '\n' : ''}'));
  }
  void finish() {
    if (!exited.isCompleted) exited.complete(0);
    if (!keepStdout && !out.isClosed) unawaited(out.close());
    if (!err.isClosed) unawaited(err.close());
  }
  @override bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    kills.add(signal);
    if (!killRequested.isCompleted) killRequested.complete();
    if (killExits) finish();
    return true;
  }
  Future<void> dispose() async {
    keepStdout = false;
    finish();
    await stdin.close();
  }
}

class HeldCloseSink implements IOSink {
  HeldCloseSink(this.delegate);
  final IOSink delegate;
  final gate = Completer<void>();
  int closes = 0;
  @override void writeln([Object? object = '']) => delegate.writeln(object);
  @override void add(List<int> data) => delegate.add(data);
  @override Future<void> close() async { closes++; await gate.future; await delegate.close(); }
  @override dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class Launcher extends EngineProcessLauncher {
  final processes = <LocalProcess>[];
  final entered = Completer<void>();
  Completer<void>? gate;
  bool fail = false;
  bool finishBeforeReturn = false;
  @override Future<Process> start(String executable, List<String> arguments,
      {required String workingDirectory, required Map<String, String> environment}) async {
    if (fail) throw StateError('spawn failed');
    final p = LocalProcess(100 + processes.length);
    processes.add(p);
    if (!entered.isCompleted) entered.complete();
    if (gate != null) await gate!.future;
    if (finishBeforeReturn) p.finish();
    return p;
  }
}

class FailedCloseSink extends HeldCloseSink {
  FailedCloseSink(super.delegate);
  @override Future<void> close() async => throw const SocketException(
      'unexpected IO failure', osError: OSError('fixture', 5));
}

class RealLauncher extends EngineProcessLauncher {
  final processes = <Process>[];
  @override Future<Process> start(String executable, List<String> arguments,
      {required String workingDirectory, required Map<String, String> environment}) async {
    final process = await Process.start('F:/flutter-sdk/bin/cache/dart-sdk/bin/dart.exe',
        [File('test/runtime/fixed_engine.dart').absolute.path],
        workingDirectory: workingDirectory, environment: environment);
    processes.add(process);
    return process;
  }
}

class DelayedExitProcess implements Process {
  DelayedExitProcess(this.inner);
  final Process inner;
  @override IOSink get stdin => inner.stdin;
  @override Stream<List<int>> get stdout => inner.stdout;
  @override Stream<List<int>> get stderr => inner.stderr;
  @override int get pid => inner.pid;
  @override late final Future<int> exitCode = inner.exitCode.then((code) async {
    await tick(300);
    return code;
  });
  @override bool kill([ProcessSignal signal = ProcessSignal.sigterm]) => inner.kill(signal);
}

class PipeLauncher extends RealLauncher {
  @override Future<Process> start(String executable, List<String> arguments,
      {required String workingDirectory, required Map<String, String> environment}) async =>
    DelayedExitProcess(await super.start(executable, arguments,
        workingDirectory: workingDirectory, environment: environment));
}

class RetryMarker extends EngineActiveMarker {
  bool failRemoval = false;
  // R9 补测门控：仅作用于 removal（active=false）。removalGate 非空时延迟/永不返回，
  // removalEntered 在首次进入 removal 时完成。removalGate 为空时即时失败语义不变。
  Completer<void>? removalGate;
  final removalEntered = Completer<void>();
  @override Future<void> set(String supportPath, bool active) async {
    if (!active) {
      if (!removalEntered.isCompleted) removalEntered.complete();
      if (removalGate != null) await removalGate!.future;
      if (failRemoval) {
        failRemoval = false;
        throw const FileSystemException('controlled marker removal failure');
      }
    }
    await super.set(supportPath, active);
  }
}

class FailingMarker extends EngineActiveMarker {
  @override Future<void> set(String supportPath, bool active) async {
    if (active) throw FileSystemException('fixture marker failure', supportPath);
    await super.set(supportPath, active);
  }
}

class Startup extends EngineStartupIo {
  Startup(this.root);
  final Directory root;
  Completer<void>? supportGate;
  Completer<void>? libsGate;
  bool failSupport = false;
  final supportEntered = Completer<void>();
  final libsEntered = Completer<void>();
  @override Future<Directory> supportDir() async {
    if (!supportEntered.isCompleted) supportEntered.complete();
    if (supportGate != null) await supportGate!.future;
    if (failSupport) throw StateError("support lookup failed");
    return root;
  }
  @override Future<File> piCli() async => File('${root.path}/cli.js');
  @override Future<File> npmCli() async => File('${root.path}/absent-npm.js');
  @override Future<void> ensureLibs() async {
    if (!libsEntered.isCompleted) libsEntered.complete();
    if (libsGate != null) await libsGate!.future;
  }
  @override Future<void> extractNpm() async {}
}

class Native extends EnginePlatform {
  Native(this.root);
  final Directory root;
  final calls = <String>[];
  Completer<void>? startGate;
  Completer<void>? stopGate;
  bool active = false;
  final startEntered = Completer<void>();
  final stopEntered = Completer<void>();
  @override Future<String> nativeLibraryDir() async => root.path;
  @override Future<void> notificationPermission() async {}
  @override Future<void> startForeground() async {
    calls.add('start-enter');
    if (!startEntered.isCompleted) startEntered.complete();
    if (startGate != null) await startGate!.future;
    active = true;
    calls.add('start-done');
  }
  @override Future<void> stopForeground() async {
    calls.add('stop-enter');
    if (!stopEntered.isCompleted) stopEntered.complete();
    if (stopGate != null) await stopGate!.future;
    active = false;
    calls.add('stop-done');
  }
}

class Fixture {
  Fixture() {
    File('${root.path}/cli.js').writeAsStringSync('// fixed local fixture');
    File('${root.path}/libnode.so').writeAsStringSync('fake process boundary');
    startup = Startup(root);
    native = Native(root);
    service = EngineService(launcher: launcher, startupIo: startup, platform: native);
  }
  final root = Directory.systemTemp.createTempSync('pipocket-lifecycle-case-');
  final launcher = Launcher();
  late final Startup startup;
  late final Native native;
  late final EngineService service;
  void release(Completer<void>? gate) { if (gate != null && !gate.isCompleted) gate.complete(); }
  Future<void> dispose() async {
    release(startup.supportGate); release(startup.libsGate); release(launcher.gate);
    release(native.startGate); release(native.stopGate);
    for (final p in launcher.processes) { p.killExits = true; p.keepStdout = false; }
    await outcome(service.stop()).timeout(const Duration(seconds: 5), onTimeout: () => 'timeout');
    for (final p in launcher.processes) { await p.dispose(); }
    await tick(50);
    if (root.existsSync()) root.deleteSync(recursive: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  setUp(() { f = Fixture(); });
  tearDown(() async { await f.dispose(); });

  test('stop_cancels_suspended_start', () async {
    f.startup.supportGate = Completer<void>();
    final starting = outcome(f.service.start());
    await f.startup.supportEntered.future;
    final stopped = outcome(f.service.stop());
    final result = await stopped.timeout(const Duration(milliseconds: 3300), onTimeout: () => 'HUNG');
    expect(result, isNot('HUNG'));
    f.release(f.startup.supportGate);
    await starting;
    expect(f.launcher.processes, isEmpty);
    await f.service.forceReset();
    expect(f.service.status.value.name, 'stopped');
  });

  test('late_process_is_reclaimed', () async {
    f.launcher.gate = Completer<void>();
    final starting = outcome(f.service.start());
    await f.launcher.entered.future;
    final stopped = outcome(f.service.stop());
    await tick(50);
    f.release(f.launcher.gate);
    await starting; await stopped; await tick();
    expect(f.launcher.processes.single.exited.isCompleted, isTrue);
    expect(f.service.isRunning, isFalse);
  });

  test('stop_cleanup_budget_starts_after_lane_queue', () async {
    await f.service.start();
    final p = f.launcher.processes.single;
    final sink = HeldCloseSink(p.stdin);
    p.stdin = sink;
    f.native.stopGate = Completer<void>();
    p.finish();
    for (var i = 0; i < 100 && sink.closes == 0; i++) { await tick(); }
    expect(sink.closes, 1);
    final watch = Stopwatch()..start();
    final stopping = outcome(f.service.stop());
    await tick(2500);
    f.release(sink.gate);
    await f.native.stopEntered.future;
    await tick(1100);
    expect(watch.elapsedMilliseconds, greaterThan(3000));
    f.release(f.native.stopGate);
    p.stdin = sink.delegate;
    expect(await stopping, isNull);
    expect(f.service.status.value, EngineStatus.stopped);
    expect(f.service.cleanupError.value, isNull);
    expect(f.native.calls.where((call) => call == 'stop-enter').length, 2);
    expect(f.native.active, isFalse);
    expect(f.service.canStart, isTrue);
  });

  test('marker_removal_has_independent_one_second_budget_after_prior_cleanup', () async {
    final marker = RetryMarker();
    final service = EngineService(launcher: f.launcher, startupIo: f.startup,
        platform: f.native, marker: marker);
    try {
      await service.start();
      final p = f.launcher.processes.single;
      final sink = HeldCloseSink(p.stdin);
      p.stdin = sink;
      marker.removalGate = Completer<void>();
      final stopping = outcome(service.stop());
      for (var i = 0; i < 100 && sink.closes == 0; i++) { await tick(); }
      expect(sink.closes, 1);
      await tick(2600); // 前序 stdin 清理消耗 3 秒预算中的 2.6 秒（剩余 ~0.4 秒）
      f.release(sink.gate);
      p.stdin = sink.delegate;
      await marker.removalEntered.future;
      await tick(800); // marker 延迟 0.8 秒：> 剩余 ~0.4 秒，但 < 独立 1 秒预算
      f.release(marker.removalGate);
      expect(await stopping.timeout(const Duration(seconds: 6), onTimeout: () => 'HUNG'), isNull);
      expect(service.status.value, EngineStatus.stopped);
      expect(service.cleanupError.value, isNull);
      expect(service.canStart, isTrue);
      expect(File('${f.root.path}/engine_active').existsSync(), isFalse);
    } finally {
      f.release(marker.removalGate);
      await outcome(service.stop());
    }
  });

  test('never_returning_marker_removal_times_out_and_force_reset_recovers', () async {
    final marker = RetryMarker();
    final service = EngineService(launcher: f.launcher, startupIo: f.startup,
        platform: f.native, marker: marker);
    try {
      await service.start();
      marker.removalGate = Completer<void>(); // 永不返回，直到显式释放
      final stopping = outcome(service.stop());
      await marker.removalEntered.future;
      final failure = await stopping.timeout(const Duration(seconds: 6), onTimeout: () => 'HUNG');
      expect(failure, isA<RpcException>());
      expect(service.status.value, EngineStatus.stopping);
      expect(service.cleanupError.value, isNotNull);
      expect(service.canStart, isFalse);
      f.release(marker.removalGate); // 释放后 forceReset 可恢复
      await tick();
      expect(await outcome(service.forceReset()).timeout(const Duration(seconds: 6), onTimeout: () => 'HUNG'), isNull);
      expect(service.status.value, EngineStatus.stopped);
      expect(service.cleanupError.value, isNull);
      expect(service.canStart, isTrue);
      expect(File('${f.root.path}/engine_active').existsSync(), isFalse);
    } finally {
      f.release(marker.removalGate);
      await outcome(service.stop());
    }
  });

  test('restart_cleanup_budget_starts_after_lane_queue', () async {
    f.startup.supportGate = Completer<void>();
    final starting = outcome(f.service.start());
    await f.startup.supportEntered.future;
    await tick(3300); // 前序 start 准备占用 lane 超过旧 3 秒预算（status 仍 starting）
    expect(f.service.status.value, EngineStatus.starting);
    final restarting = outcome(f.service.restart());
    await tick(300);
    f.release(f.startup.supportGate); // 准备在 restart 执行时的新预算内完成
    expect(await restarting.timeout(const Duration(seconds: 8), onTimeout: () => 'HUNG'), isNull);
    await starting;
    await tick(100);
    expect(f.service.isRunning, isTrue);
    expect(f.service.cleanupError.value, isNull);
  });

  test('force_reset_cleanup_budget_starts_after_lane_queue', () async {
    await f.service.start();
    final p = f.launcher.processes.single;
    final sink = HeldCloseSink(p.stdin);
    p.stdin = sink;
    p.finish(); // 退出触发 _finishExit 占用 lane，清理挂在 sink.close
    for (var i = 0; i < 100 && sink.closes == 0; i++) { await tick(); }
    expect(sink.closes, 1);
    await tick(3300); // _finishExit 清理超过旧 3 秒预算 -> cleanupError，lane 排空
    expect(f.service.status.value, EngineStatus.stopping);
    expect(f.service.cleanupError.value, isNotNull);
    final watch = Stopwatch()..start();
    final reset = outcome(f.service.forceReset());
    await tick(300);
    f.release(sink.gate);
    p.stdin = sink.delegate; // 重试清理在 forceReset 执行时的新预算内完成
    expect(await reset.timeout(const Duration(seconds: 8), onTimeout: () => 'HUNG'), isNull);
    expect(watch.elapsedMilliseconds, lessThan(3000)); // 获得完整新预算，未继承已消耗的 deadline
    expect(f.service.status.value, EngineStatus.stopped);
    expect(f.service.cleanupError.value, isNull);
    expect(f.service.canStart, isTrue);
  });

  test('old_generation_cannot_mutate_new', () async {
    await f.service.start();
    final old = f.launcher.processes.single..killExits = false..keepStdout = true;
    final stopping = outcome(f.service.stop());
    await old.killRequested.future;
    final starting = outcome(f.service.start());
    await tick(30);
    old.finish();
    await stopping; await starting; await tick();
    expect(f.service.status.value.name, 'running');
    expect(f.native.active, isTrue);
    expect((await f.service.rpc({'type': 'get_state'}))['success'], isTrue);
    final version = f.service.commandsVersion.value;
    final log = f.service.stdoutBuf.toString();
    old.out.add(utf8.encode('OLD_GENERATION_LOG\n'));
    old.emit({'type': 'response', 'id': 'r1', 'success': true,
      'data': {'commands': [{'name': 'old-command'}]}});
    await tick();
    expect(f.service.stdoutBuf.toString(), log);
    expect(f.service.commandsVersion.value, version);
    expect(f.service.lastError.value, isNull);
  });

  test('restart_during_stop_targets_old_only', () async {
    await f.service.start();
    final old = f.launcher.processes.single;
    final stopping = outcome(f.service.stop());
    await old.saw('abort');
    final starting = outcome(f.service.start());
    await stopping; await starting; await tick();
    expect(old.exited.isCompleted, isTrue);
    expect(f.launcher.processes.last.kills, isEmpty);
    expect(f.service.isRunning, isTrue);
  });

  test('listener_before_running', () async {
    var listening = false;
    f.service.status.addListener(() {
      if (f.service.isRunning) {
        listening = f.launcher.processes.last.out.hasListener && f.launcher.processes.last.err.hasListener;
      }
    });
    await f.service.start();
    expect(listening, isTrue);
  });

  test('exit_tail_completes_pending', () async {
    f.native.startGate = Completer<void>();
    final starting = outcome(f.service.start());
    await f.native.startEntered.future;
    final response = f.service.rpc({'type': 'hold'}).then<Object?>((v) => v, onError: (Object e) => e);
    final p = f.launcher.processes.single;
    await p.saw('hold');
    final request = p.commands.singleWhere((c) => c['type'] == 'hold');
    p.emit({'type': 'response', 'id': request['id'], 'success': true}, newline: false);
    p.finish();
    f.release(f.native.startGate);
    await starting;
    expect(await response, isA<Map<String, dynamic>>());
  });

  test('stdout_never_closes_bounded', () async {
    await f.service.start();
    final p = f.launcher.processes.single..keepStdout = true;
    final response = outcome(f.service.rpc({'type': 'hold'}));
    await tick();
    await outcome(f.service.stop()).timeout(const Duration(milliseconds: 3300));
    expect(await response, isA<RpcException>());
    expect(p.out.hasListener, isFalse);
  });

  test('failed_operation_does_not_poison_lane', () async {
    f.launcher.fail = true;
    expect(await outcome(f.service.start()), isNotNull);
    f.launcher.fail = false;
    await f.service.start();
    expect(f.service.isRunning, isTrue);
  });

  test('fgs_order_old_stop_cannot_stop_new', () async {
    await f.service.start();
    f.native.stopGate = Completer<void>();
    final stopping = outcome(f.service.stop());
    await f.native.stopEntered.future;
    final starting = outcome(f.service.start());
    await tick(80);
    expect(f.launcher.processes.length, 1);
    f.release(f.native.stopGate);
    await stopping; await starting; await tick();
    expect(f.native.active, isTrue);
  });

  test('stopping_blocks_start_until_cleanup', () async {
    await f.service.start();
    f.launcher.processes.single.killExits = false;
    expect(await outcome(f.service.stop()), isA<RpcException>());
    expect(f.service.status.value.name, 'stopping');
    expect(await outcome(f.service.start()), isA<RpcException>());
    expect(f.launcher.processes.length, 1);
  });

  test('force_reset_after_cleanup_timeout', () async {
    await f.service.start();
    final p = f.launcher.processes.single..killExits = false;
    expect(await outcome(f.service.stop()), isA<RpcException>());
    p.killExits = true;
    await (f.service as dynamic).forceReset();
    expect(f.service.status.value.name, 'stopped');
    await f.service.start();
    expect(f.service.isRunning, isTrue);
    expect(p.exited.isCompleted, isTrue);
  });

  test('launch_spec_is_immutable_and_cwd_is_entry_snapshot', () async {
    final a = Directory('${f.root.path}/A')..createSync();
    final b = Directory('${f.root.path}/B')..createSync();
    f.service.cwdOverride = a.path;
    f.startup.libsGate = Completer<void>();
    final starting = f.service.start();
    await f.startup.libsEntered.future;
    expect(f.service.currentLaunchSpec, isNull);
    f.service.cwdOverride = b.path;
    f.release(f.startup.libsGate);
    await starting;
    final spec = f.service.currentLaunchSpec!;
    expect(spec.spawnCwd, a.path);
    expect(spec.supportPath, f.root.path);
    expect(() => spec.engineArgs.add('bad'), throwsUnsupportedError);
    expect(() => spec.env['HOME'] = 'bad', throwsUnsupportedError);
    await f.service.restart();
    expect(f.service.currentLaunchSpec!.spawnCwd, b.path);
    expect(f.service.currentLaunchSpec!.generationId, greaterThan(spec.generationId));
  });

  test('never_returning_preparation_does_not_block_stop', () async {
    f.startup.libsGate = Completer<void>();
    final starting = outcome(f.service.start());
    await f.startup.libsEntered.future;
    final watch = Stopwatch()..start();
    expect(await outcome(f.service.stop()), isA<RpcException>());
    expect(watch.elapsedMilliseconds, lessThan(3200));
    expect(await starting, isA<RpcException>());
    expect(f.service.canStart, isFalse);
    expect(await outcome(f.service.start()), isA<RpcException>());
    f.release(f.startup.libsGate);
    await tick();
    await f.service.forceReset();
    await f.service.start();
    expect(f.service.isRunning, isTrue);
  });

  test('stop_waits_for_preparation_completing_within_budget', () async {
    f.startup.libsGate = Completer<void>();
    final starting = outcome(f.service.start());
    await f.startup.libsEntered.future;
    final stopping = outcome(f.service.stop());
    await tick(300);
    f.release(f.startup.libsGate);
    expect(await stopping, isNull);
    expect(f.service.status.value, EngineStatus.stopped);
    expect(f.service.cleanupError.value, isNull);
    expect(await starting, isA<RpcException>());
    expect(f.launcher.processes, isEmpty);
    expect(f.service.canStart, isTrue);
  });

  test('rpc_no_wait_gets_exactly_one_terminal_failure', () async {
    await f.service.start();
    final done = Completer<Map<String, dynamic>>();
    var count = 0;
    f.service.rpcNoWait({'type': 'hold'}, onDone: (response) {
      count++; done.complete(response);
    });
    await tick();
    await f.service.stop();
    expect((await done.future)['success'], isFalse);
    expect(count, 1);
    await f.service.start();
    await tick();
    expect(count, 1);
  });

  test('stop_escalates_term_to_kill_within_total_budget', () async {
    await f.service.start();
    final p = f.launcher.processes.single..killExits = false;
    final watch = Stopwatch()..start();
    expect(await outcome(f.service.stop()), isA<RpcException>());
    expect(watch.elapsedMilliseconds, lessThan(3200));
    expect(p.kills, [ProcessSignal.sigterm, ProcessSignal.sigkill]);
    expect(f.service.canStart, isFalse);
  });

  test('fgs_stop_has_independent_three_second_budget', () async {
    await f.service.start();
    f.native.stopGate = Completer<void>();
    final stopping = outcome(f.service.stop());
    await f.native.stopEntered.future;
    await tick(1200);
    f.release(f.native.stopGate);
    expect(await stopping, isNull);
    expect(f.service.status.value, EngineStatus.stopped);
    expect(f.service.cleanupError.value, isNull);
    expect(f.native.active, isFalse);
    expect(f.service.canStart, isTrue);
  });

  test('fgs_timeout_keeps_running_but_blocks_unsafe_replacement', () async {
    f.native.startGate = Completer<void>();
    await f.service.start();
    expect(f.service.isRunning, isTrue);
    expect(f.service.foregroundError.value, isNotNull);
    expect(await outcome(f.service.stop()), isA<RpcException>());
    expect(f.service.status.value.name, 'stopping');
    expect(await outcome(f.service.start()), isA<RpcException>());
    f.release(f.native.startGate);
    await tick();
    await f.service.forceReset();
    expect(f.native.active, isFalse);
    expect(f.service.canStart, isTrue);
    await f.service.start();
    expect(f.native.active, isTrue);
  });

  test('marker_failure_does_not_roll_back_running', () async {
    final service = EngineService(launcher: f.launcher, startupIo: f.startup,
        platform: f.native, marker: FailingMarker());
    try {
      await service.start();
      expect(service.isRunning, isTrue);
      expect(service.markerError.value, contains('标记保存失败'));
      expect(service.lastError.value, isNull);
    } finally { await service.stop(); }
  });

  test('default_fgs_method_channel_reports_rejection_without_crash', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('pipocket/native'),
        (_) async => f.root.path);
    messenger.setMockMethodCallHandler(const MethodChannel('pipocket/engine_fg'),
        (call) async => call.method != 'startForeground');
    final service = EngineService(launcher: f.launcher, startupIo: f.startup);
    try {
      await service.start();
      expect(service.isRunning, isTrue);
      expect(service.foregroundError.value, contains('保活不可用'));
    } finally {
      await service.stop();
      messenger.setMockMethodCallHandler(const MethodChannel('pipocket/native'), null);
      messenger.setMockMethodCallHandler(const MethodChannel('pipocket/engine_fg'), null);
    }
  });

  test('unknown_stdin_close_error_keeps_stopping', () async {
    await f.service.start();
    final p = f.launcher.processes.single;
    final original = p.stdin;
    p.stdin = FailedCloseSink(original);
    try {
      expect('${await outcome(f.service.stop())}', contains('unexpected IO failure'));
      expect(f.service.status.value, EngineStatus.stopping);
    } finally {
      p.stdin = original;
    }
  });

  for (final reset in [false, true]) {
    test('real_pipe_tail_${reset ? 'force_reset' : 'stop'}', () async {
      final launcher = PipeLauncher();
      final marker = RetryMarker();
      final service = EngineService(launcher: launcher, startupIo: f.startup,
          platform: f.native, marker: marker);
      try {
        await service.start();
        expect((await service.rpc({'type': 'finish'}))['success'], isTrue);
        marker.failRemoval = reset;
        final failure = await outcome(service.stop());
        if (reset) {
          expect('$failure', contains('controlled marker removal failure'));
          expect(service.status.value, EngineStatus.stopping);
          await service.forceReset();
        } else {
          expect(failure, isNull);
        }
        expect(service.status.value, EngineStatus.stopped);
        expect(service.canStart, isTrue);
        expect(f.native.active, isFalse);
        expect(File('${f.root.path}/engine_active').existsSync(), isFalse);
        await service.start();
        expect(service.isRunning, isTrue);
        await service.stop();
        print('REAL_PIPE reset=$reset tail=received stopped restart=ok');
      } finally {
        for (final process in launcher.processes) {
          process.kill(ProcessSignal.sigkill);
          await process.exitCode;
        }
        await outcome(service.stop());
      }
    });
  }

  test('real_fixed_process_eof_tail_and_cleanup', () async {
    final launcher = RealLauncher();
    final service = EngineService(launcher: launcher, startupIo: f.startup, platform: f.native);
    try {
      await service.start();
      final state = await service.rpc({'type': 'get_state'});
      expect((state['data'] as Map)['cwd'], f.root.path);
      final response = await service.rpc({'type': 'finish'});
      expect(response['success'], isTrue);
      expect(await launcher.processes.single.exitCode, 0);
      print('REAL_FIXED_PROCESS pid=${launcher.processes.single.pid} exit=0 tail=received');
    } finally {
      await service.stop();
      for (final process in launcher.processes) {
        process.kill(ProcessSignal.sigkill);
        await process.exitCode;
      }
    }
  });

  test('cleanup_timeout_completes_no_wait_failure_and_reset_is_shared', () async {
    await f.service.start();
    final p = f.launcher.processes.single..killExits = false;
    final result = Completer<Map<String, dynamic>>();
    f.service.rpcNoWait({'type': 'hold'}, onDone: result.complete);
    await outcome(f.service.stop());
    expect((await result.future)['success'], isFalse);
    p.killExits = true;
    final first = f.service.forceReset();
    final second = f.service.forceReset();
    expect(identical(first, second), isTrue);
    await first;
    expect(f.service.canStart, isTrue);
  });

  test('two_engine_views_share_stopping_and_start_availability', () async {
    final page = EngineViewModel(service: f.service);
    final pane = EngineViewModel(service: f.service);
    try {
      await f.service.start();
      final stopping = f.service.stop();
      expect(page.canToggle, isFalse);
      expect(pane.canToggle, isFalse);
      expect(page.startStopLabel, '停止中…');
      expect(pane.startStopLabel, '停止中…');
      await stopping;
      expect(page.canToggle, isTrue);
      expect(pane.canToggle, isTrue);
      expect(page.startStopLabel, '启动引擎');
    } finally { page.dispose(); pane.dispose(); }
  });

  test('stop_revokes_auto_resume_already_waiting_for_support', () async {
    File('${f.root.path}/engine_active').writeAsStringSync('previous run');
    f.startup.supportGate = Completer<void>();
    final resume = f.service.autoResumeIfNeeded();
    await f.startup.supportEntered.future;
    final stopping = f.service.stop();
    f.release(f.startup.supportGate);
    await stopping;
    expect(await resume, isFalse);
    expect(f.launcher.processes, isEmpty);
    expect(File('${f.root.path}/engine_active').existsSync(), isFalse);
  });

  test('stop_from_command_cache_listener_cannot_publish_cancelled_generation', () async {
    Future<Object?>? stopping;
    f.service.commandsVersion.addListener(() {
      stopping ??= outcome(f.service.stop());
    });
    expect(await outcome(f.service.start()), isA<RpcException>());
    await stopping;
    expect(f.service.isRunning, isFalse);
    expect(f.launcher.processes.single.exited.isCompleted, isTrue);
  });
  test('hardening process_exits_before_current_publish', () async {
    f.launcher.finishBeforeReturn = true;
    await outcome(f.service.start());
    expect(f.service.isRunning, isFalse);
    expect(f.service.currentLaunchSpec, isNull);
    expect(f.launcher.processes.single.out.hasListener, isFalse);
    f.launcher.finishBeforeReturn = false;
    await f.service.start(); expect(f.service.isRunning, isTrue);
  });
  test('hardening hung_effect_then_force_reset', () async {
    f.native.startGate = Completer<void>(); await f.service.start();
    expect(File('${f.root.path}/engine_active').existsSync(), isTrue);
    expect(await outcome(f.service.stop()), isA<RpcException>());
    expect(File('${f.root.path}/engine_active').existsSync(), isFalse);
    final reset = await outcome(f.service.forceReset()).timeout(const Duration(seconds: 4));
    expect(reset.toString(), contains('UNKNOWN'));
    expect(f.service.canStart, isFalse);
  });
  test('hardening force_reset_does_not_start_second_cleanup', () async {
    await f.service.start(); final p = f.launcher.processes.single;
    final sink = HeldCloseSink(p.stdin); p.stdin = sink;
    try {
      await outcome(f.service.stop()); final reset = outcome(f.service.forceReset());
      await tick(100); expect(sink.closes, 1);
      sink.gate.complete(); await reset;
    } finally { f.release(sink.gate); p.stdin = sink.delegate; }
  });
  test('hardening hung_preparation_is_visible_and_recoverable', () async {
    f.startup.libsGate = Completer<void>(); final start = outcome(f.service.start());
    await f.startup.libsEntered.future; await outcome(f.service.stop()); await start;
    expect(f.service.status.value.name, 'stopping');
    expect(f.service.cleanupError.value, contains('准备未完成'));
    expect(await outcome(f.service.forceReset()), isA<RpcException>());
    f.release(f.startup.libsGate); await tick();
    await f.service.forceReset(); await f.service.start(); expect(f.service.isRunning, isTrue);
  });
  test('hardening failed_resume_support_does_not_wedge_stop', () async {
    f.startup.failSupport = true; expect(await f.service.autoResumeIfNeeded(), isFalse);
    expect(await outcome(f.service.stop()), isNull);
    expect(f.service.markerError.value, contains('路径未知'));
    f.startup.failSupport = false; await f.service.start(); expect(f.service.isRunning, isTrue);
  });
  test('hardening auto_restart_keeps_spawn_cwd', () async {
    final a = Directory('${f.root.path}/A')..createSync();
    final b = Directory('${f.root.path}/B')..createSync();
    f.service.cwdOverride = a.path; await f.service.start(); f.service.cwdOverride = b.path;
    final restarted = Completer<void>();
    f.service.status.addListener(() {
      if (f.service.isRunning && f.launcher.processes.length == 2 && !restarted.isCompleted) restarted.complete();
    });
    f.launcher.processes.single.finish();
    await restarted.future.timeout(const Duration(seconds: 5));
    expect(f.service.currentLaunchSpec!.spawnCwd, a.path);
  });

}
