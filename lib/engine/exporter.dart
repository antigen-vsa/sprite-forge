import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/sprite_project.dart';

/// Result of exporting every frame as a spritesheet PNG plus JSON metadata.
class SpritesheetResult {
  const SpritesheetResult({required this.png, required this.metadata});

  final Uint8List png;
  final String metadata;
}

class Exporter {
  static Uint8List encodeRgba(Uint8List rgba, int width, int height) {
    final image = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      bytesOffset: rgba.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    return img.encodePng(image);
  }

  /// Encodes one frame (all visible layers) as PNG bytes.
  static Uint8List framePng(SpriteProject project, int frameIndex) {
    final rgba = project.compositeFrame(frameIndex);
    return encodeRgba(rgba, project.width, project.height);
  }

  /// Thumbnail PNG of frame 0, used by the library cards.
  static Uint8List thumbnailPng(SpriteProject project) =>
      framePng(project, 0);

  /// Builds a spritesheet PNG (horizontal strip, wrapped into a grid when
  /// there are more than 8 frames) and a JSON metadata document.
  static SpritesheetResult spritesheet(SpriteProject project) {
    final frames = project.frameIds.length;
    final cols = frames <= 8 ? math.max(frames, 1) : math.sqrt(frames).ceil();
    final rows = (frames / cols).ceil();
    final sheetW = cols * project.width;
    final sheetH = rows * project.height;
    final sheet = Uint8List(sheetW * sheetH * 4);
    final frameMeta = <Map<String, dynamic>>[];

    for (var i = 0; i < frames; i++) {
      final frame = project.compositeFrame(i);
      final col = i % cols;
      final row = i ~/ cols;
      final ox = col * project.width;
      final oy = row * project.height;
      for (var y = 0; y < project.height; y++) {
        final srcStart = y * project.width * 4;
        final dstStart = ((oy + y) * sheetW + ox) * 4;
        sheet.setRange(
          dstStart,
          dstStart + project.width * 4,
          frame,
          srcStart,
        );
      }
      frameMeta.add({
        'index': i,
        'x': ox,
        'y': oy,
        'w': project.width,
        'h': project.height,
      });
    }

    final metadata = jsonEncode({
      'frames': frameMeta,
      'meta': {
        'app': 'Sprite Forge',
        'image': '${slugify(project.name)}_sheet.png',
        'format': 'RGBA8888',
        'size': {'w': sheetW, 'h': sheetH},
        'frameSize': {'w': project.width, 'h': project.height},
        'scale': '1',
        'fps': project.fps,
        'frameCount': frames,
        'columns': cols,
        'rows': rows,
      },
    });

    return SpritesheetResult(
      png: encodeRgba(sheet, sheetW, sheetH),
      metadata: metadata,
    );
  }

  /// Turns a project name into a safe file name (without extension).
  static String slugify(String name) {
    final lower = name.trim().toLowerCase();
    final buffer = StringBuffer();
    var lastDash = false;
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      final isAlphaNum = RegExp(r'[a-z0-9]').hasMatch(ch);
      if (isAlphaNum) {
        buffer.write(ch);
        lastDash = false;
      } else if (!lastDash && buffer.isNotEmpty) {
        buffer.write('-');
        lastDash = true;
      }
    }
    var out = buffer.toString();
    while (out.endsWith('-')) {
      out = out.substring(0, out.length - 1);
    }
    if (out.isEmpty) out = 'sprite';
    if (out.length > 60) out = out.substring(0, 60);
    return out;
  }
}
