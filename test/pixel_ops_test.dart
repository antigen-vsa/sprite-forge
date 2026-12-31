import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sprite_forge/engine/pixel_ops.dart';

void main() {
  group('writePixelExact', () {
    test('writes RGBA bytes', () {
      final buf = Uint8List(4);
      writePixelExact(buf, 0, 0xAABBCCDD);
      expect(buf, [0xBB, 0xCC, 0xDD, 0xAA]);
    });
  });

  group('stampBrush', () {
    test('stamps a single pixel and mirror copy', () {
      final buf = Uint8List(5 * 5 * 4);
      stampBrush(buf, 5, 5, 1, 2, 0xFF0000FF, 1, mirrorX: true);
      expect(buf[(2 * 5 + 1) * 4 + 3], 255);
      expect(buf[(2 * 5 + 3) * 4 + 3], 255);
      expect(buf[(2 * 5 + 0) * 4 + 3], 0);
    });

    test('never writes outside the buffer', () {
      final buf = Uint8List(3 * 3 * 4);
      stampBrush(buf, 3, 3, 0, 0, 0xFFFFFFFF, 3);
      expect(buf.length, 36);
    });
  });

  group('drawLine', () {
    test('draws a horizontal line', () {
      final buf = Uint8List(5 * 5 * 4);
      drawLine(buf, 5, 5, 0, 0, 4, 0, 0xFFFF0000);
      for (var x = 0; x < 5; x++) {
        expect(buf[x * 4], 255);
        expect(buf[x * 4 + 3], 255);
      }
      expect(buf[(1 * 5) * 4 + 3], 0);
    });
  });

  group('drawRect', () {
    test('outline leaves the center empty', () {
      final buf = Uint8List(5 * 5 * 4);
      drawRect(buf, 5, 5, 1, 1, 3, 3, 0xFF00FF00);
      expect(buf[(1 * 5 + 1) * 4 + 3], 255);
      expect(buf[(1 * 5 + 2) * 4 + 3], 255);
      expect(buf[(3 * 5 + 3) * 4 + 3], 255);
      expect(buf[(2 * 5 + 2) * 4 + 3], 0);
    });

    test('filled covers every pixel in the rect', () {
      final buf = Uint8List(5 * 5 * 4);
      drawRect(buf, 5, 5, 1, 1, 3, 3, 0xFF00FF00, filled: true);
      var filled = 0;
      for (var i = 0; i < 25; i++) {
        if (buf[i * 4 + 3] == 255) filled++;
      }
      expect(filled, 9);
    });
  });

  group('drawEllipse', () {
    test('filled ellipse covers the middle and skips corners', () {
      final buf = Uint8List(5 * 5 * 4);
      drawEllipse(buf, 5, 5, 0, 0, 4, 4, 0xFFFFFFFF, filled: true);
      expect(buf[(2 * 5 + 2) * 4 + 3], 255);
      expect(buf[(0 * 5 + 0) * 4 + 3], 0);
      expect(buf[(0 * 5 + 2) * 4 + 3], 255);
    });

    test('outline keeps the center empty', () {
      final buf = Uint8List(5 * 5 * 4);
      drawEllipse(buf, 5, 5, 0, 0, 4, 4, 0xFFFFFFFF);
      expect(buf[(2 * 5 + 2) * 4 + 3], 0);
      expect(buf[(0 * 5 + 2) * 4 + 3], 255);
    });
  });

  group('floodFill', () {
    test('fills a bounded region and reports the pixel count', () {
      final buf = Uint8List(4 * 4 * 4);
      final changed = floodFill(buf, 4, 4, 0, 0, 0xFFFF0000);
      expect(changed, 16);
      expect(buf[0], 255);
      expect(buf[3], 255);
      expect(floodFill(buf, 4, 4, 0, 0, 0xFFFF0000), 0);
    });

    test('stops at a different color', () {
      final buf = Uint8List(4 * 1 * 4);
      buf[8] = 1;
      buf[11] = 255;
      final changed = floodFill(buf, 4, 1, 0, 0, 0xFF00FF00);
      expect(changed, 2);
      expect(buf[(2) * 4 + 3], 255);
      expect(buf[(2) * 4 + 1], 0);
    });
  });

  group('compositeInto', () {
    test('normal blend over transparent dst takes the source', () {
      final dst = Uint8List(4);
      final src = Uint8List.fromList([10, 20, 30, 255]);
      compositeInto(dst, src, 1.0, BlendType.normal);
      expect(dst, [10, 20, 30, 255]);
    });

    test('respects layer opacity', () {
      final dst = Uint8List(4);
      final src = Uint8List.fromList([255, 0, 0, 255]);
      compositeInto(dst, src, 0.5, BlendType.normal);
      expect(dst[3], closeTo(128, 1));
      expect(dst[0], closeTo(255, 1));
    });

    test('multiply darkens opaque pixels', () {
      final dst = Uint8List.fromList([128, 128, 128, 255]);
      final src = Uint8List.fromList([255, 128, 0, 255]);
      compositeInto(dst, src, 1.0, BlendType.multiply);
      expect(dst[0], closeTo(128, 1));
      expect(dst[1], closeTo(64, 1));
      expect(dst[2], 0);
      expect(dst[3], 255);
    });

    test('zero opacity leaves dst untouched', () {
      final dst = Uint8List.fromList([1, 2, 3, 4]);
      compositeInto(dst, Uint8List.fromList([9, 9, 9, 9]), 0.0, BlendType.normal);
      expect(dst, [1, 2, 3, 4]);
    });
  });
}
