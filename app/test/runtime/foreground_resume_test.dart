import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/engine_runtime_deps.dart';
import 'engine_lifecycle_test.dart' show Fixture, tick, outcome;

class DeniedPlatform extends EnginePlatform {
  DeniedPlatform(this.path);
  final String path;
  @override Future<String> nativeLibraryDir() async => path;
  @override Future<void> startForeground() async => throw StateError('FGS denied');
  @override Future<void> stopForeground() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Fixture f;
  setUp(() => f = Fixture());
  tearDown(() => f.dispose());
  Future<void> crashInBackground() async {
    await f.service.start();
    await f.service.setAppForeground(false);
    f.launcher.processes.single.finish();
    await tick(150);
  }
  test('background_crash_does_not_spawn_or_start_fgs', () async {
    await crashInBackground(); await tick(1200);
    expect(f.launcher.processes, hasLength(1));
    expect(f.native.calls.where((c) => c == 'start-enter'), hasLength(1));
    expect(f.service.pendingForegroundResume, true);
    expect(File('${f.root.path}/engine_active').existsSync(), true);
  });
  test('background_timer_fires_does_not_spawn', () async {
    await f.service.start(); f.launcher.processes.single.finish(); await tick(100);
    await f.service.setAppForeground(false); await tick(2500);
    expect(f.launcher.processes, hasLength(1));
    expect(f.service.pendingForegroundResume, true);
  });
  test('resume_after_background_crash_starts_pi_and_fgs', () async {
    await crashInBackground(); await f.service.setAppForeground(true);
    expect(f.launcher.processes, hasLength(2)); expect(f.native.active, true);
    expect(f.service.pendingForegroundResume, false);
  });
  test('user_stop_in_background_cancels_pending_resume', () async {
    await crashInBackground(); await f.service.stop();
    await f.service.setAppForeground(true);
    expect(f.launcher.processes, hasLength(1));
    expect(File('${f.root.path}/engine_active').existsSync(), false);
    expect(f.service.pendingForegroundResume, false);
  });
  test('foreground_crash_auto_restart_unchanged', () async {
    await f.service.start(); f.launcher.processes.single.finish(); await tick(2500);
    expect(f.launcher.processes, hasLength(2)); expect(f.native.active, true);
  });
  for (final name in ['auto_resume_fgs_denied_stops_and_cleans_up', 'no_orphan_process_after_denied_fgs']) {
    test(name, () async {
      final svc = EngineService(launcher: f.launcher, startupIo: f.startup,
          platform: DeniedPlatform(f.root.path));
      await outcome(svc.start(userInitiated: false));
      expect(svc.isRunning, false);
      expect(f.launcher.processes.single.exited.isCompleted, true);
      expect(File('${f.root.path}/engine_active').existsSync(), false);
      await svc.stop();
    });
  }
}
