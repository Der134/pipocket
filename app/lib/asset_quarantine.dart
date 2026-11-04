import 'dart:io';

/// Call only after the replacement bundle has installed successfully.
Future<int> retainLatestAssetQuarantine(Directory support) async {
  final pattern = RegExp(r'^asset-quarantine-(\d+)-\d+$');
  final entries = <Directory>[];
  await for (final entry in support.list(followLinks: false)) {
    if (entry is Directory &&
        pattern.hasMatch(entry.path.split(Platform.pathSeparator).last)) {
      entries.add(entry);
    }
  }
  int timestamp(Directory d) => int.parse(
      pattern.firstMatch(d.path.split(Platform.pathSeparator).last)!.group(1)!);
  entries.sort((a, b) => timestamp(b).compareTo(timestamp(a)));
  for (final entry in entries.skip(1)) {
    await entry.delete(recursive: true);
  }
  var bytes = 0;
  if (entries.isNotEmpty) {
    await for (final entry in entries.first.list(recursive: true, followLinks: false)) {
      if (entry is File) bytes += await entry.length();
    }
  }
  return bytes;
}
