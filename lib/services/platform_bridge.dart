import 'dart:typed_data';

import 'package:flutter/services.dart';

class GallerySaveException implements Exception {
  GallerySaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thin bridge to the Android host activity (gallery saving via MediaStore).
class PlatformBridge {
  static const MethodChannel _channel =
      MethodChannel('io.github.antigenvsa.sprite_forge/native');

  /// Saves [bytes] as an image in `Pictures/SpriteForge`.
  ///
  /// Returns the created content URI, or `null` when the host has no gallery
  /// bridge (web preview, widget tests).
  static Future<String?> saveToGallery(
    Uint8List bytes,
    String name, {
    String mimeType = 'image/png',
  }) async {
    try {
      return await _channel.invokeMethod<String>('saveToGallery', <String, Object>{
        'bytes': bytes,
        'name': name,
        'mimeType': mimeType,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      throw GallerySaveException(
        error.message ?? 'Could not save the image to the gallery.',
      );
    }
  }
}
