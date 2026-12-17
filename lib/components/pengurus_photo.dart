import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

bool _isPngBytes(Uint8List bytes) {
  return bytes.length >= 4 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47;
}

/// Uploads compressed image bytes to Firebase Storage, or falls back to an inline
/// `data:image/...;base64,...` URI when Storage is unavailable/unauthorized.
Future<String> uploadImageBytesWithFallback({
  required String storagePath,
  required Uint8List imageBytes,
  int maxInlineBytes = 450 * 1024,
}) async {
  final isPng = _isPngBytes(imageBytes);
  final mime = isPng ? 'image/png' : 'image/jpeg';
  try {
    final ref = FirebaseStorage.instance.ref(storagePath);
    final metadata = SettableMetadata(contentType: mime);
    await ref.putData(imageBytes, metadata);
    return await ref.getDownloadURL();
  } on FirebaseException catch (e) {
    if (imageBytes.lengthInBytes <= maxInlineBytes) {
      return 'data:$mime;base64,${base64Encode(imageBytes)}';
    }
    throw FirebaseException(
      plugin: e.plugin,
      code: e.code,
      message:
          'Ukuran foto terlalu besar untuk disimpan tanpa Firebase Storage (maks. 450 KB).',
    );
  }
}

/// Displays a member photo from either an `http(s)` URL or a `data:image/...;base64,...` URI.
class PengurusPhotoImage extends StatelessWidget {
  const PengurusPhotoImage({
    super.key,
    required this.fotoUrl,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  final String? fotoUrl;
  final Widget fallback;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final url = fotoUrl?.trim() ?? '';
    if (url.isEmpty) return fallback;

    if (url.startsWith('data:image')) {
      final commaIndex = url.indexOf(',');
      if (commaIndex != -1 && commaIndex + 1 < url.length) {
        try {
          final Uint8List bytes = base64Decode(url.substring(commaIndex + 1));
          return Image.memory(
            bytes,
            fit: fit,
            errorBuilder: (context, error, stackTrace) => fallback,
          );
        } catch (_) {
          return fallback;
        }
      }
      return fallback;
    }

    return Image.network(
      url,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}
