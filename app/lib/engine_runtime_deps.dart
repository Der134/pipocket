import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'engine_setup.dart';
import 'linux_runtime.dart';
import 'notification_permission.dart';

class LaunchSpec {
  LaunchSpec({required this.spawnCwd, required this.supportPath,
    required this.home, required this.libs, required this.nodeBin,
    required this.cliPath, required List<String> engineArgs,
    required Map<String, String> env, required this.stopIntent,
    required this.generationId})
      : engineArgs = List.unmodifiable(engineArgs), env = Map.unmodifiable(env);
  final String spawnCwd, supportPath, home, libs, nodeBin, cliPath;
  final List<String> engineArgs;
  final Map<String, String> env;
  final int stopIntent, generationId;
}

class EnginePending {
  final completer = Completer<Map<String, dynamic>>();
  Timer? timer;
}

class EngineGeneration {
  EngineGeneration(this.spec, this.process, {required this.diagFrames});
  final LaunchSpec spec;
  int get generationId => spec.generationId;
  final Process process;
  bool acceptingRpc = false;
  bool exitSeen = false;
  int? exitCode;
  Future<void>? cleanupFuture;
  bool cleanupRunning = false;
  bool cleanupFailed = false;
  Future<void>? stdinCloseFuture;
  Future<void>? cancelStreamsFuture;
  final pending = <String, EnginePending>{};
  StreamSubscription<String>? stdoutSubscription, stderrSubscription;
  final stdoutDone = Completer<void>();
  final stderrDone = Completer<void>();
  final exited = Completer<void>();
  final bool diagFrames;
  final diagSentAt = <String, DateTime>{};
  final diagSentType = <String, String>{};
}

/// Runtime boundaries; production uses these defaults, tests own their instances.
class EngineProcessLauncher {
  const EngineProcessLauncher();
  Future<Process> start(String executable, List<String> arguments,
          {required String workingDirectory,
          required Map<String, String> environment}) async {
    final command = await LinuxRuntime.command(
      nativeDir: File(executable).parent.path,
      supportPath: environment['HOME']!, cwd: workingDirectory,
      nodeArgs: arguments, environment: environment,
    );
    return Process.start(command.executable, command.arguments,
        workingDirectory: workingDirectory,
        environment: command.environment, includeParentEnvironment: false);
  }
}

class EngineStartupIo {
  const EngineStartupIo();
  Future<Directory> supportDir() => EngineSetup.supportDir();
  Future<File> piCli() => EngineSetup.piCli();
  Future<File> npmCli() => EngineSetup.npmCli();
  Future<void> ensureLibs() => EngineSetup.ensureLibs();
  Future<void> extractNpm() => EngineSetup.extractNpm();
}

class EnginePlatform {
  const EnginePlatform();
  Future<String> nativeLibraryDir() async =>
      await const MethodChannel('pipocket/native')
          .invokeMethod<String>('nativeLibraryDir') ?? '';
  Future<void> startForeground() async {
    final ok = await const MethodChannel('pipocket/engine_fg')
        .invokeMethod<bool>('startForeground');
    if (ok == false) throw StateError('startForeground rejected');
  }
  Future<void> stopForeground() async {
    final ok = await const MethodChannel('pipocket/engine_fg')
        .invokeMethod<bool>('stopForeground');
    if (ok == false) throw StateError('stopForeground rejected');
  }
  Future<void> notificationPermission() => ensureNotificationPermission();
}

class EngineActiveMarker {
  const EngineActiveMarker();
  Future<void> set(String supportPath, bool active) async {
    final file = File('$supportPath/engine_active');
    if (active) {
      await file.writeAsString('${DateTime.now().toIso8601String()}\n', flush: true);
    } else if (file.existsSync()) {
      await file.delete();
    }
  }
}

class EngineScheduler {
  const EngineScheduler();
  DateTime now() => DateTime.now();
  Timer timer(Duration delay, void Function() action) => Timer(delay, action);
  Future<void> delay(Duration delay) {
    final done = Completer<void>();
    timer(delay, done.complete);
    return done.future;
  }
}
