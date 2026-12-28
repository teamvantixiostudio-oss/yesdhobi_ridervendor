import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Cross-platform image widget that renders `Image.network` on Web (for `blob:`
/// and `http(s):` URLs) and `Image.file` on native mobile platforms.
class PlatformImage extends StatelessWidget {
  final String path;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final ImageErrorWidgetBuilder? errorBuilder;

  const PlatformImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit,
    this.errorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb ||
        path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('blob:') ||
        path.startsWith('data:')) {
      return Image.network(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: errorBuilder,
      );
    }
    return Image.file(
      File(path),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: errorBuilder,
    );
  }
}

bool localFileExists(String? path) {
  if (path == null || path.isEmpty) return false;
  if (kIsWeb) return true;
  if (path.startsWith('http://') || path.startsWith('https://')) return true;
  return File(path).existsSync();
}

Future<Uint8List?> readLocalFileBytes(String path) async {
  if (path.isEmpty) return null;
  if (kIsWeb ||
      path.startsWith('blob:') ||
      path.startsWith('http://') ||
      path.startsWith('https://')) {
    final resp = await http.get(Uri.parse(path));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return resp.bodyBytes;
    }
    return null;
  }
  final file = File(path);
  if (await file.exists()) {
    return file.readAsBytes();
  }
  return null;
}
