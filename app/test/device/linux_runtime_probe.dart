import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/engine_setup.dart';
import 'package:pipocket/engine_test.dart';
import 'package:pipocket/main.dart' as app;

Future<void> main() async {
  app.main();
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  final support = await EngineSetup.supportDir();
  final file = File('${support.path}/linux-probe-result.json');
  final steps = <Map<String, Object?>>[];
  final result = <String, Object?>{
    'schema': 1,
    'startedAt': DateTime.now().toUtc().toIso8601String(),
    'complete': false,
    'modelCalls': 0,
    'steps': steps,
  };
  Future<void> save() => file.writeAsString(jsonEncode(result), flush: true);
  await save();
  final engine = EngineService.instance;
  try {
    final watch = Stopwatch()..start();
    final probe = EngineProbe();
    final ok = await probe.run();
    steps.add({
      'name': 'linux-node-shell-child-file-pi-version',
      'ok': ok,
      'elapsedMs': watch.elapsedMilliseconds,
      'log': probe.log,
    });
    await save();
    if (!ok) throw StateError('Linux execution probe failed');
    engine.cwdOverride = support.path;
    engine.setAppForeground(true);
    for (var round = 1; round <= 2; round++) {
      watch.reset();
      await engine.start();
      final state = await engine.rpc({'type': 'get_state'});
      if (state['success'] != true) throw StateError('get_state failed');
      final commands = await engine.rpc({'type': 'get_commands'});
      if (commands['success'] != true) throw StateError('get_commands failed');
      steps.add({
        'name': 'engine-start-read-state-$round',
        'ok': true,
        'elapsedMs': watch.elapsedMilliseconds,
      });
      await save();
      watch.reset();
      await engine.stop();
      if (engine.status.value != EngineStatus.stopped) {
        throw StateError('Engine did not reach stopped');
      }
      steps.add({
        'name': 'engine-stop-$round',
        'ok': true,
        'elapsedMs': watch.elapsedMilliseconds,
      });
      await save();
    }
    result['ok'] = true;
  } catch (error, stack) {
    result['ok'] = false;
    result['error'] = '$error';
    result['stack'] = '$stack';
  } finally {
    try {
      await engine.stop();
    } catch (error) {
      result['ok'] = false;
      result['cleanupError'] = '$error';
    }
    result['complete'] = true;
    result['finishedAt'] = DateTime.now().toUtc().toIso8601String();
    await save();
  }
}
