import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sprite_forge/core/color_utils.dart';

void main() {
  group('hex parsing', () {
    test('accepts RGB, RGBA, RRGGBB and RRGGBBAA', () {
      expect(parseHex('#FF0000'), 0xFFFF0000);
      expect(parseHex('#f00'), 0xFFFF0000);
      expect(parseHex('#FF000080'), 0x80FF0000);
      expect(parseHex('#f008'), 0x88FF0000);
      expect(parseHex('D42A5C'), 0xFFD42A5C);
      expect(parseHex('  #d42a5c  '), 0xFFD42A5C);
    });

    test('rejects invalid values', () {
      expect(parseHex(''), isNull);
      expect(parseHex('#12'), isNull);
      expect(parseHex('#12345'), isNull);
      expect(parseHex('#GGGGGG'), isNull);
      expect(parseHex('nope'), isNull);
    });

    test('colorFromHex returns matching color', () {
      expect(colorFromHex('#D42A5C'), const Color(0xFFD42A5C));
      expect(colorFromHex('nope'), isNull);
    });
  });

  group('hex output', () {
    test('hexOf formats rgb and argb as CSS hex', () {
      expect(hexOf(const Color(0xFFD42A5C)), '#D42A5C');
      expect(hexOf(const Color(0x80FF0000), includeAlpha: true), '#FF000080');
      expect(hexOf(const Color(0xFF00FF00), includeAlpha: true), '#00FF00FF');
    });
  });

  group('suggestions', () {
    test('foregroundOn picks contrasting text', () {
      expect(foregroundOn(const Color(0xFFFFFFFF)), const Color(0xFF120E12));
      expect(foregroundOn(const Color(0xFF000000)), const Color(0xFFFDF7FA));
    });

    test('harmoniesFor returns five distinct hues', () {
      final list = harmoniesFor(const Color(0xFFD42A5C));
      expect(list, hasLength(5));
      expect(list.map((s) => s.label).toList(),
          ['Complement', 'Analog +', 'Analog -', 'Triad +', 'Triad -']);
      expect(list.map((s) => s.color.toARGB32()).toSet().length, 5);
    });

    test('shadesFor returns five colors including the input', () {
      const base = Color(0xFFD42A5C);
      final list = shadesFor(base);
      expect(list, hasLength(5));
      expect(list[2], base);
      expect(list.map((c) => c.toARGB32()).toSet().length, 5);
    });
  });

  group('palettePresets', () {
    test('every preset has eight colors and a unique name', () {
      expect(palettePresets.length, greaterThanOrEqualTo(6));
      expect(palettePresets.map((p) => p.name).toSet().length,
          palettePresets.length);
      for (final preset in palettePresets) {
        expect(preset.colors, hasLength(8), reason: preset.name);
      }
    });
  });
}
