import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/sprite_project.dart';
import 'platform_bridge.dart';

class PlatformBridge {
  static const MethodChannel _channel = MethodChannel('io.github.antigenvsa.sprite_forge/native');

  /// Saves [bytes] as an image named [fileName] (PNG by default).
  ///
  // @return the URI of the saved file or null if saving failed.
  static Future<String?> saveToGallery({
    required Uint8List bytes,
    required String fileName,
    {String mimeType = 'image/png'},
  }) async {
    final result = await _channel.invokeMethod<String>(
        'saveToGallery',
        {'bytes': bytes, 'name': fileName, 'mimeType': mimeType},
      );
    return result;
  }

  static Future<void> disposeNativeChannel() {
    _channel.dispose();
  }
}
