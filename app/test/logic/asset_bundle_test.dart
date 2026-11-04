import 'dart:io';

import '../../lib/engine_asset_transaction.dart';

const piRequired = <String>[
  'dist/bundle/cli.js',
  'dist/core/agent-session.js',
  'dist/modes/rpc/rpc-mode.js',
  'package.json',
  'node_modules/jiti/package.json',
];
const npmRequired = <String>['bin/npm-cli.js', 'lib/cli.js', 'package.json'];

Future<void> main(List<String> args) async {
  final pi = File.fromUri(Platform.script.resolve('../../assets/engine/pi.tgz'))
      .readAsBytesSync();
  final npm = File.fromUri(
    Platform.script.resolve('../../assets/engine/npm.tgz'),
  ).readAsBytesSync();
  final installer = EngineAssetTransaction();
  Future<void> install(
    Directory root, {
    List<int>? piBytes,
    List<int>? npmBytes,
    int version = 12,
    void Function()? beforeSecondSwap,
    void Function()? beforeActiveMarker,
  }) => installer.installBundle(
    root,
    piTgz: piBytes ?? pi,
    npmTgz: npmBytes ?? npm,
    assetVersion: version,
    piVersion: '1.3.0',
    piRequired: piRequired,
    npmRequired: npmRequired,
    beforeSecondSwap: beforeSecondSwap,
    beforeActiveMarker: beforeActiveMarker,
  );

  if (args.length == 2 && args.first == '--kill') {
    await install(
      Directory(args.last),
      version: 13,
      beforeSecondSwap: () => exit(17),
    );
    throw StateError('kill seam was not reached');
  }

  final root = await Directory.systemTemp.createTemp('pipocket-bundle-test-');
  try {
    await install(root);
    if (!installer.isBundleInstalled(
      root,
      12,
      '1.3.0',
      piRequired,
      npmRequired,
    )) {
      throw StateError('initial real assets not active');
    }
    final active = File('${root.path}/.engine-assets-active.json');
    final marker = active.readAsBytesSync();
    active.writeAsStringSync('{"assetVersion":13}');
    if (installer.isBundleInstalled(
      root,
      12,
      '1.3.0',
      piRequired,
      npmRequired,
    )) {
      throw StateError('mixed marker was accepted');
    }
    active.writeAsBytesSync(marker);
    final npmPackage = File('${root.path}/npm/package.json');
    final oldNpmPackage = npmPackage.readAsBytesSync();
    npmPackage.writeAsStringSync('{"version":"0.0.0"}');
    if (installer.isBundleInstalled(
      root,
      12,
      '1.3.0',
      piRequired,
      npmRequired,
    )) {
      throw StateError('mixed npm version was accepted');
    }
    npmPackage.writeAsBytesSync(oldNpmPackage);
    print('PASS partial_or_mixed_bundle_rejected');
    Future<void> rejects(String name, Future<void> Function() action) async {
      var failed = false;
      try {
        await action();
      } catch (_) {
        failed = true;
      }
      if (!failed ||
          !installer.isBundleInstalled(
            root,
            12,
            '1.3.0',
            piRequired,
            npmRequired,
          ) ||
          File('${root.path}/.engine-assets-active.json')
                  .readAsBytesSync()
                  .toString() !=
              marker.toString()) {
        throw StateError('$name did not preserve both old assets');
      }
      print('PASS $name');
    }

    await rejects(
      'npm_unpack_failure_preserves_both',
      () => install(root, npmBytes: npm.sublist(0, 32), version: 13),
    );
    await rejects(
      'pi_unpack_failure_preserves_both',
      () => install(root, piBytes: pi.sublist(0, 32), version: 13),
    );
    await rejects(
      'second_swap_failure_rolls_back_first',
      () => install(
        root,
        version: 13,
        beforeSecondSwap: () =>
            throw StateError('injected second swap failure'),
      ),
    );
    await rejects(
      'active_marker_failure_preserves_both',
      () => install(
        root,
        version: 13,
        beforeActiveMarker: () => throw StateError('injected marker failure'),
      ),
    );
    print('PASS install_failure_still_leaves_previous_bundle');

    final piDir = Directory('${root.path}/pi-apk');
    final stale = Directory('${root.path}/.pi-apk-staging-stale')..createSync();
    final old = Directory('${root.path}/.pi-apk-old-stale')..createSync();
    await installer.recoverBundle(root);
    if (stale.existsSync() || old.existsSync() || !piDir.existsSync()) {
      throw StateError('owned residue not cleaned');
    }
    print('PASS destination_exists_cleans_owned_residue');
    final groupStage = Directory('${root.path}/.engine-assets-staging-stale')
      ..createSync();
    final groupOld = Directory('${root.path}/.engine-assets-old-stale')
      ..createSync();
    await installer.recoverBundle(root);
    if (groupStage.existsSync() || groupOld.existsSync()) {
      throw StateError('owned bundle residue not cleaned');
    }
    print('PASS committed_bundle_cleans_old_and_stage');

    final singleOld = await piDir.rename('${root.path}/.pi-apk-old-single');
    await installer.recoverBundle(root);
    if (!piDir.existsSync() || singleOld.existsSync()) {
      throw StateError('single old tree not restored');
    }
    print('PASS missing_destination_restores_single_old');

    final firstOld = await piDir.rename('${root.path}/.pi-apk-old-first');
    final secondOld = Directory('${root.path}/.pi-apk-old-second')
      ..createSync();
    var ambiguousRejected = false;
    try {
      await installer.recoverBundle(root);
    } catch (_) {
      ambiguousRejected = true;
    }
    if (!ambiguousRejected ||
        !firstOld.existsSync() ||
        !secondOld.existsSync()) {
      throw StateError('multiple old trees were guessed or removed');
    }
    await secondOld.delete();
    await firstOld.rename(piDir.path);
    print('PASS multiple_old_trees_preserved_unknown');

    final child = await Process.run(Platform.resolvedExecutable, [
      'run',
      Platform.script.toFilePath(),
      '--kill',
      root.path,
    ]);
    if (child.exitCode != 17) {
      throw StateError('child did not exit between swaps: ${child.stderr}');
    }
    await installer.recoverBundle(root);
    if (!installer.isBundleInstalled(
      root,
      12,
      '1.3.0',
      piRequired,
      npmRequired,
    )) {
      throw StateError('killed transaction did not restore old assets');
    }
    print('PASS kill_between_swaps_recovers_old_bundle');
    final journal = File('${root.path}/.engine-assets-journal.json')
      ..writeAsStringSync('{bad');
    var unknown = false;
    try {
      await installer.recoverBundle(root);
    } catch (error) {
      unknown = error.toString().contains('UNKNOWN');
    }
    if (!unknown || !journal.existsSync()) {
      throw StateError('corrupt journal did not preserve UNKNOWN state');
    }
    await journal.delete();
    print('PASS corrupt_journal_preserved_unknown');

    journal.writeAsStringSync('{bad');
    final corruptQuarantine = await installer.forceResetBundle(root);
    if (!File('${corruptQuarantine.path}/.engine-assets-journal.json')
            .existsSync() ||
        !Directory('${corruptQuarantine.path}/pi-apk').existsSync() ||
        !Directory('${corruptQuarantine.path}/npm').existsSync()) {
      throw StateError('corrupt journal assets were not quarantined');
    }
    await install(root);
    if (!installer.isBundleInstalled(
      root,
      12,
      '1.3.0',
      piRequired,
      npmRequired,
    )) {
      throw StateError('reinstall after corrupt journal failed');
    }
    print('PASS corrupt_journal_allows_force_reset_and_reinstall');

    final oldA = Directory('${root.path}/.engine-assets-old-101-1')
      ..createSync();
    final oldB = Directory('${root.path}/.engine-assets-old-102-1')
      ..createSync();
    var multipleRejected = false;
    try {
      await installer.recoverBundle(root);
    } catch (_) {
      multipleRejected = true;
    }
    if (!multipleRejected || !oldA.existsSync() || !oldB.existsSync()) {
      throw StateError('multiple bundle backups were silently removed');
    }
    final multipleQuarantine = await installer.forceResetBundle(root);
    if (!Directory('${multipleQuarantine.path}/.engine-assets-old-101-1')
            .existsSync() ||
        !Directory('${multipleQuarantine.path}/.engine-assets-old-102-1')
            .existsSync()) {
      throw StateError('multiple bundle backups were not quarantined');
    }
    print('PASS multiple_old_dirs_quarantined_not_deleted_silently');

    await install(root);
    final savedMarker = active.readAsBytesSync();
    final markerlessOld = Directory('${root.path}/.pi-apk-old-markerless')
      ..createSync();
    active.deleteSync();
    var missingMarkerRejected = false;
    try {
      await installer.recoverBundle(root);
    } catch (_) {
      missingMarkerRejected = true;
    }
    if (!missingMarkerRejected || !markerlessOld.existsSync()) {
      throw StateError('missing marker removed an old asset');
    }
    active.writeAsBytesSync(savedMarker);
    await installer.recoverBundle(root);
    print('PASS missing_marker_preserves_old_asset');

    final pihome = Directory('${root.path}/pihome/sessions')
      ..createSync(recursive: true);
    final session = File('${pihome.path}/keep.jsonl')
      ..writeAsStringSync('session-canary');
    final auth = File('${root.path}/pihome/auth.json')
      ..writeAsStringSync('auth-canary');
    final settings = File('${root.path}/pihome/settings.json')
      ..writeAsStringSync('settings-canary');
    final protectedQuarantine = await installer.forceResetBundle(root);
    if (session.readAsStringSync() != 'session-canary' ||
        auth.readAsStringSync() != 'auth-canary' ||
        settings.readAsStringSync() != 'settings-canary' ||
        Directory('${protectedQuarantine.path}/pihome').existsSync()) {
      throw StateError('force reset touched pihome, sessions, or credentials');
    }
    await install(root);
    print('PASS force_reset_does_not_touch_pihome_sessions_auth');
    print('asset_bundle_test: PASS');
  } finally {
    await root.delete(recursive: true);
  }
}
