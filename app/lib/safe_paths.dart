import 'dart:io';

void requireFileName(String name) {
  if (name.isEmpty || name == '.' || name == '..' ||
      name.contains('/') || name.contains(r'\') || name.contains('\u0000')) {
    throw ArgumentError('文件名不得包含路径分隔符或父目录');
  }
}

String canonicalNoLinks(String path) {
  var absolute = File(path).absolute.uri.normalizePath().toFilePath();
  var cursor = absolute;
  final missing = <String>[];
  while (true) {
    final type = FileSystemEntity.typeSync(cursor, followLinks: false);
    if (type == FileSystemEntityType.link) throw ArgumentError('不允许符号链接：$cursor');
    if (type != FileSystemEntityType.notFound) break;
    missing.add(File(cursor).uri.pathSegments.last);
    final parent = File(cursor).parent.path;
    if (parent == cursor) throw ArgumentError('路径无法解析');
    cursor = parent;
  }
  // Check every existing ancestor, including a link to an in-root destination.
  for (var p = cursor;;) {
    if (FileSystemEntity.typeSync(p, followLinks: false) == FileSystemEntityType.link) {
      throw ArgumentError('不允许符号链接：$p');
    }
    final parent = File(p).parent.path;
    if (parent == p) break;
    p = parent;
  }
  final resolved = FileSystemEntity.isDirectorySync(cursor)
      ? Directory(cursor).resolveSymbolicLinksSync() : File(cursor).resolveSymbolicLinksSync();
  absolute = resolved;
  for (final part in missing.reversed) { absolute = '$absolute${Platform.pathSeparator}$part'; }
  return absolute;
}

String requireWithin(String root, String path) {
  final base = canonicalNoLinks(root);
  final target = canonicalNoLinks(path);
  final prefix = base.endsWith(Platform.pathSeparator) ? base : '$base${Platform.pathSeparator}';
  if (!(Platform.isWindows ? target.toLowerCase().startsWith(prefix.toLowerCase()) : target.startsWith(prefix))) {
    throw ArgumentError('路径必须位于指定目录内');
  }
  return target;
}
