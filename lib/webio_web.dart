import 'dart:typed_data';
import 'package:http/http.dart' as http;

/// On web a recording comes back as a blob: URL, so read it over HTTP.
Future<Uint8List?> bytesFromPath(String path) async {
  try {
    final r = await http.get(Uri.parse(path));
    return r.bodyBytes.isEmpty ? null : r.bodyBytes;
  } catch (_) {
    return null;
  }
}

/// The browser has no temp directory; the recorder picks its own storage.
Future<String?> tempFile(String name) async => null;
