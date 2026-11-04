import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/asset_quarantine.dart';

void main() {
  test('three_resets_keep_latest_quarantine_and_active_assets', () async {
    final root = await Directory.systemTemp.createTemp('probe-quarantine-');
    addTearDown(() => root.delete(recursive: true));
    final active = File('${root.path}/pi-apk/keep');
    await active.create(recursive: true);
    await active.writeAsString('active');
    for (var i = 1; i <= 3; i++) {
      final file = File('${root.path}/asset-quarantine-$i-12/old');
      await file.create(recursive: true);
      await file.writeAsString('old');
      expect(await retainLatestAssetQuarantine(root), 3);
    }
    expect(Directory('${root.path}/asset-quarantine-1-12').existsSync(), false);
    expect(Directory('${root.path}/asset-quarantine-2-12').existsSync(), false);
    expect(Directory('${root.path}/asset-quarantine-3-12').existsSync(), true);
    expect(await active.readAsString(), 'active');
  });
}
