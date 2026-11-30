import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Free-tier replacement for Firebase Storage: small, compressed images are
/// stored directly inside Firestore documents as "data:image/jpeg;base64,..."
/// strings. A Firestore document is limited to 1 MiB, so the picker must
/// resize/compress first (see the maxWidth / imageQuality values used).
const int _maxChars = 700 * 1024; // keeps the document safely under 1 MiB

class ImageTooLargeException implements Exception {
  const ImageTooLargeException();
  @override
  String toString() => 'Image is too large. Pick a smaller one.';
}

Future<String> fileToDataUri(File file) async {
  final bytes = await file.readAsBytes();
  final uri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
  if (uri.length > _maxChars) throw const ImageTooLargeException();
  return uri;
}

final Map<String, Uint8List> _decoded = <String, Uint8List>{};

/// Works for data URIs (our own images) and normal http(s) URLs
/// (e.g. a Google account photo).
ImageProvider imageProviderFor(String src) {
  if (src.startsWith('data:')) {
    final bytes = _decoded.putIfAbsent(
      src,
      () => base64Decode(src.substring(src.indexOf(',') + 1)),
    );
    if (_decoded.length > 60) _decoded.remove(_decoded.keys.first);
    return MemoryImage(bytes);
  }
  return NetworkImage(src);
}
