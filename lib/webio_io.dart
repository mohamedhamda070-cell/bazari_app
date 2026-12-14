import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

/// Read bytes from a local file path (mobile/desktop).
Future<Uint8List?> bytesFromPath(String path) async {
  try {
    final b = await File(path).readAsBytes();
    return b.isEmpty ? null : b;
  } catch (_) {
    return null;
  }
}

/// A writable temp path for recordings. Null when the platform has no file system.
Future<String?> tempFile(String name) async {
  try {
    final d = await getTemporaryDirectory();
    return '${d.path}/$name';
  } catch (_) {
    return null;
  }
}
