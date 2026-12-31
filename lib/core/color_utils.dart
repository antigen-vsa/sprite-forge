import 'package:material_ui/material_ui.dart';

/// Hex helpers and color suggestions for the full-hex picker.

/// Formats [color] as `#RRGGBB` (or `#RRGGBBAA` when [includeAlpha] is true).
String hexOf(Color color, {bool includeAlpha = false}) {
  final argb = color.toARGB32();
  final rgb = (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
  if (!includeAlpha) return '#$rgb';
  final alpha = ((argb >> 24) & 0xFF).toRadixString(16).padLeft(2, '0');
  return '#$rgb${alpha.toUpperCase()}';
}

/// Parses the usual hex notations: `#RGB`, `#RGBA`, `#RRGGBB`, `#RRGGBBAA`
/// (CSS order, alpha last). Returns an ARGB int or null when invalid.
int? parseHex(String input) {
  var s = input.trim().replaceAll('#', '').replaceAll(' ', '');
  if (s.startsWith('0x') || s.startsWith('0X')) s = s.substring(2);
  if (s.isEmpty || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(s)) return null;
  String expand(String hex) {
    final out = StringBuffer();
    for (final ch in hex.split('')) {
      out.write(ch);
      out.write(ch);
    }
    return out.toString();
  }

  if (s.length == 3) {
    s = expand(s);
    s = '${s}FF';
  } else if (s.length == 4) {
    s = expand(s);
  } else if (s.length == 6) {
    s = '${s}FF';
  }
  if (s.length != 8) return null;
  // RRGGBBAA -> AARRGGBB
  final argb = '${s.substring(6, 8)}${s.substring(0, 6)}';
  return int.tryParse(argb, radix: 16);
}

Color? colorFromHex(String input) {
  final argb = parseHex(input);
  return argb == null ? null : Color(argb);
}

/// Returns a readable foreground color (black or white) for [background].
Color foregroundOn(Color background) {
  final argb = background.toARGB32();
  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  final luminance = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0;
  return luminance > 0.58 ? const Color(0xFF120E12) : const Color(0xFFFDF7FA);
}

class ColorSuggestion {
  const ColorSuggestion(this.label, this.color);

  final String label;
  final Color color;
}

/// Smart color wheel companions: complement, analogous and triads.
List<ColorSuggestion> harmoniesFor(Color color) {
  final hsv = HSVColor.fromColor(color);
  Color shift(double degrees) =>
      hsv.withHue((hsv.hue + degrees) % 360.0).toColor();
  return [
    ColorSuggestion('Complement', shift(180)),
    ColorSuggestion('Analog +', shift(30)),
    ColorSuggestion('Analog -', shift(-30)),
    ColorSuggestion('Triad +', shift(120)),
    ColorSuggestion('Triad -', shift(-120)),
  ];
}

/// Tints and shades of [color] from deep to light.
List<Color> shadesFor(Color color) {
  final hsv = HSVColor.fromColor(color);
  final v = hsv.value;
  final s = hsv.saturation;
  Color withValue(double target) => hsv.withValue(target.clamp(0.0, 1.0).toDouble()).toColor();
  return [
    withValue(v * 0.5),
    withValue(v * 0.75),
    color,
    hsv
        .withValue((v + (1 - v) * 0.28).clamp(0.0, 1.0).toDouble())
        .withSaturation((s * 0.82).clamp(0.0, 1.0).toDouble())
        .toColor(),
    hsv
        .withValue((v + (1 - v) * 0.55).clamp(0.0, 1.0).toDouble())
        .withSaturation((s * 0.6).clamp(0.0, 1.0).toDouble())
        .toColor(),
  ];
}

class PalettePreset {
  const PalettePreset(this.name, this.colors);

  final String name;
  final List<Color> colors;
}

const List<PalettePreset> palettePresets = [
  PalettePreset('Vineyard', [
    Color(0xFF000000),
    Color(0xFF1A1114),
    Color(0xFF3D1420),
    Color(0xFF5E0F26),
    Color(0xFF9E1B3F),
    Color(0xFFD42A5C),
    Color(0xFFFF6B93),
    Color(0xFFF4EFF2),
  ]),
  PalettePreset('Graphite', [
    Color(0xFF000000),
    Color(0xFF101114),
    Color(0xFF24262B),
    Color(0xFF3B3E45),
    Color(0xFF63666F),
    Color(0xFF9B9CA3),
    Color(0xFFC9CBD1),
    Color(0xFFFFFFFF),
  ]),
  PalettePreset('Ember', [
    Color(0xFF1A0B0B),
    Color(0xFF3B1313),
    Color(0xFF7A1E1E),
    Color(0xFFC0392B),
    Color(0xFFE67E22),
    Color(0xFFF4B350),
    Color(0xFFF8E3A0),
    Color(0xFFFFF7E6),
  ]),
  PalettePreset('Mint', [
    Color(0xFF0B1F1A),
    Color(0xFF123B30),
    Color(0xFF1E6B57),
    Color(0xFF2FA384),
    Color(0xFF6FD6B6),
    Color(0xFFA8EBD3),
    Color(0xFFD9F7EA),
    Color(0xFFF4FFFA),
  ]),
  PalettePreset('Deep Sea', [
    Color(0xFF050B1A),
    Color(0xFF0B1E3D),
    Color(0xFF123A6B),
    Color(0xFF1F5FA3),
    Color(0xFF3A8FD1),
    Color(0xFF74BCEB),
    Color(0xFFB9E1F7),
    Color(0xFFF0FAFF),
  ]),
  PalettePreset('Arcade 8', [
    Color(0xFF0F0F1B),
    Color(0xFF2B2D6E),
    Color(0xFFA1246B),
    Color(0xFF1F8A70),
    Color(0xFFD9822B),
    Color(0xFF7A6F6A),
    Color(0xFFD9D4CE),
    Color(0xFFFFF8EE),
  ]),
  PalettePreset('Sunset', [
    Color(0xFF1B0A2A),
    Color(0xFF3D1250),
    Color(0xFF7A1E6E),
    Color(0xFFC22A72),
    Color(0xFFF0506E),
    Color(0xFFFF8A5B),
    Color(0xFFFFC15E),
    Color(0xFFFFF0B3),
  ]),
  PalettePreset('Pastel', [
    Color(0xFF2A2230),
    Color(0xFF5B4B66),
    Color(0xFFA88FB8),
    Color(0xFFF2A6C0),
    Color(0xFFF9C6A0),
    Color(0xFFF7E3A1),
    Color(0xFFB8E0D2),
    Color(0xFFF6F2EE),
  ]),
];
