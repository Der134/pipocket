import 'dart:io';

import '../../lib/engine_asset_transaction.dart';

Future<void> main() async {
  final root = await Directory.systemTemp.createTemp('pipocket-asset-test-');
  try {
    final source = File.fromUri(Platform.script.resolve('../../assets/engine/pi.tgz')).readAsBytesSync();
    final old = Directory('${root.path}/pi-apk')..createSync();
    final oldCli = File('${old.path}/dist/bundle/cli.js');
    oldCli.parent.createSync(recursive: true);
    oldCli.writeAsStringSync('old runnable cli');
    final installer = EngineAssetTransaction();
    Future<void> attempt({bool failMarker = false, bool failCommit = false,
      bool truncated = false}) =>
        installer.install(root, 'pi-apk', truncated ? source.sublist(0, 32) : source,
            12, const ['dist/bundle/cli.js', 'dist/modes/rpc/rpc-mode.js'],
            beforeMarker: failMarker ? () => throw StateError('marker failure') : null,
            beforeCommit: failCommit ? () => throw StateError('rename failure') : null);
    for (final action in [
      () => attempt(truncated: true),
      () => attempt(failMarker: true),
      () => attempt(failCommit: true),
      () => installer.install(root, 'pi-apk', source, 12,
          const ['dist/bundle/cli.js', 'dist/missing-from-real-asset.js']),
    ]) {
      var failed = false;
      try { await action(); } catch (_) { failed = true; }
      if (!failed || oldCli.readAsStringSync() != 'old runnable cli') {
        throw StateError('failed install replaced old asset');
      }
    }
    final interrupted = await old.rename('${root.path}/.pi-apk-old-interrupted');
    if (!interrupted.existsSync() || old.existsSync()) {
      throw StateError('could not simulate interrupted rename');
    }
    try { await attempt(truncated: true); } catch (_) {}
    if (oldCli.readAsStringSync() != 'old runnable cli' || interrupted.existsSync()) {
      throw StateError('interrupted old asset was not recovered');
    }
    await installer.install(root, 'pi-apk', source, 12,
        const ['dist/bundle/cli.js', 'dist/modes/rpc/rpc-mode.js']);
    if (!installer.isInstalled(root, 'pi-apk', 12,
        const ['dist/bundle/cli.js', 'dist/modes/rpc/rpc-mode.js'])) {
      throw StateError('installed asset is incomplete');
    }
    if (installer.isInstalled(root, 'pi-apk', 13,
        const ['dist/bundle/cli.js', 'dist/modes/rpc/rpc-mode.js'])) {
      throw StateError('old asset was accepted for a new APK version');
    }
    final npm = File.fromUri(Platform.script.resolve('../../assets/engine/npm.tgz')).readAsBytesSync();
    await installer.install(root, 'npm', npm, 12,
        const ['bin/npm-cli.js', 'lib/cli.js', 'package.json']);
    if (!installer.isInstalled(root, 'npm', 12,
        const ['bin/npm-cli.js', 'lib/cli.js', 'package.json'])) {
      throw StateError('npm marker or closure incomplete');
    }
    print('asset_transaction_test: PASS');
  } finally {
    await root.delete(recursive: true);
  }
}
