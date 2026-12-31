import 'dart:math' as math;
import 'dart:typed_data';

/// How a layer is blended over the layers below it.
enum BlendType { normal, multiply, screen, overlay, add }

extension BlendTypeInfo on BlendType {
  String get label {
    switch (this) {
      case BlendType.normal:
        return 'Normal';
      case BlendType.multiply:
        return 'Multiply';
      case BlendType.screen:
        return 'Screen';
      case BlendType.overlay:
        return 'Overlay';
      case BlendType.add:
        return 'Add';
    }
  }

  static BlendType parse(String? name) {
    for (final value in BlendType.values) {
      if (value.name == name) return value;
    }
    return BlendType.normal;
  }
}

/// A single pixel position on a sprite canvas.
class PixelPoint {
  const PixelPoint(this.x, this.y);

  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is PixelPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'PixelPoint($x, $y)';
}

/// Writes [argb] over the pixel at [index] (RGBA buffer, 4 bytes per pixel).
void writePixelExact(Uint8List buf, int index, int argb) {
  final o = index * 4;
  buf[o] = (argb >> 16) & 0xFF;
  buf[o + 1] = (argb >> 8) & 0xFF;
  buf[o + 2] = argb & 0xFF;
  buf[o + 3] = (argb >> 24) & 0xFF;
}

void _putExact(Uint8List buf, int w, int h, int x, int y, int argb) {
  if (x < 0 || y < 0 || x >= w || y >= h) return;
  writePixelExact(buf, y * w + x, argb);
}

/// Stamps a round brush of [size] pixels centered on ([cx], [cy]).
/// When [mirrorX] is true the same brush is also stamped horizonally mirrored.
void stampBrush(
  Uint8List buf,
  int w,
  int h,
  int cx,
  int cy,
  int argb,
  int size, {
  bool mirrorX = false,
}) {
  final s = size.clamp(1, 16);
  if (s == 1) {
    _putExact(buf, w, h, cx, cy, argb);
    if (mirrorX) _putExact(buf, w, h, w - 1 - cx, cy, argb);
    return;
  }
  final start = -(s ~/ 2);
  final radius = s / 2.0;
  final center = s / 2.0;
  for (var dy = 0; dy < s; dy++) {
    for (var dx = 0; dx < s; dx++) {
      if (s > 2) {
        final ox = dx + 0.5 - center;
        final oy = dy + 0.5 - center;
        if (ox * ox + oy * oy > radius * radius + 0.01) continue;
      }
      final px = cx + start + dx;
      final py = cy + start + dy;
      _putExact(buf, w, h, px, py, argb);
      if (mirrorX) _putExact(buf, w, h, w - 1 - px, py, argb);
    }
  }
}

/// Draws a 1-pixel Bresenham line, stamping the brush along the way.
void drawLine(
  Uint8List buf,
  int w,
  int h,
  int x0,
  int y0,
  int x1,
  int y1,
  int argb, {
  int size = 1,
  bool mirrorX = false,
}) {
  var x = x0;
  var y = y0;
  final dx = (x1 - x0).abs();
  final dy = -(y1 - y0).abs();
  final sx = x0 < x1 ? 1 : -1;
  final sy = y0 < y1 ? 1 : -1;
  var err = dx + dy;
  while (true) {
    stampBrush(buf, w, h, x, y, argb, size, mirrorX: mirrorX);
    if (x == x1 && y == y1) break;
    final e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y += sy;
    }
  }
}

void drawRect(
  Uint8List buf,
  int w,
  int h,
  int x0,
  int y0,
  int x1,
  int y1,
  int argb, {
  int size = 1,
  bool filled = false,
  bool mirrorX = false,
}) {
  final left = math.min(x0, x1);
  final right = math.max(x0, x1);
  final top = math.min(y0, y1);
  final bottom = math.max(y0, y1);
  if (filled) {
    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        _putExact(buf, w, h, x, y, argb);
        if (mirrorX) _putExact(buf, w, h, w - 1 - x, y, argb);
      }
    }
    if (size > 1) {
      drawLine(buf, w, h, left, top, right, top, argb,
          size: size, mirrorX: mirrorX);
      drawLine(buf, w, h, left, bottom, right, bottom, argb,
          size: size, mirrorX: mirrorX);
      drawLine(buf, w, h, left, top, left, bottom, argb,
          size: size, mirrorX: mirrorX);
      drawLine(buf, w, h, right, top, right, bottom, argb,
          size: size, mirrorX: mirrorX);
    }
    return;
  }
  drawLine(buf, w, h, left, top, right, top, argb,
      size: size, mirrorX: mirrorX);
  drawLine(buf, w, h, left, bottom, right, bottom, argb,
      size: size, mirrorX: mirrorX);
  drawLine(buf, w, h, left, top, left, bottom, argb,
      size: size, mirrorX: mirrorX);
  drawLine(buf, w, h, right, top, right, bottom, argb,
      size: size, mirrorX: mirrorX);
}

void drawEllipse(
  Uint8List buf,
  int w,
  int h,
  int x0,
  int y0,
  int x1,
  int y1,
  int argb, {
  int size = 1,
  bool filled = false,
  bool mirrorX = false,
}) {
  final left = math.min(x0, x1);
  final right = math.max(x0, x1);
  final top = math.min(y0, y1);
  final bottom = math.max(y0, y1);
  final cx = (left + right + 1) / 2.0;
  final cy = (top + bottom + 1) / 2.0;
  final rx = math.max((right - left + 1) / 2.0, 0.5);
  final ry = math.max((bottom - top + 1) / 2.0, 0.5);

  bool inside(int x, int y) {
    final nx = (x + 0.5 - cx) / rx;
    final ny = (y + 0.5 - cy) / ry;
    return nx * nx + ny * ny <= 1.0;
  }

  if (filled) {
    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        if (!inside(x, y)) continue;
        _putExact(buf, w, h, x, y, argb);
        if (mirrorX) _putExact(buf, w, h, w - 1 - x, y, argb);
      }
    }
    return;
  }

  final gridW = right - left + 1;
  final gridH = bottom - top + 1;
  final mask = Uint8List(gridW * gridH);
  for (var y = top; y <= bottom; y++) {
    for (var x = left; x <= right; x++) {
      if (inside(x, y)) mask[(y - top) * gridW + (x - left)] = 1;
    }
  }
  for (var y = top; y <= bottom; y++) {
    for (var x = left; x <= right; x++) {
      if (mask[(y - top) * gridW + (x - left)] == 0) continue;
      final edge = x == left ||
          x == right ||
          y == top ||
          y == bottom ||
          mask[(y - top) * gridW + (x - 1 - left)] == 0 ||
          mask[(y - top) * gridW + (x + 1 - left)] == 0 ||
          mask[(y - 1 - top) * gridW + (x - left)] == 0 ||
          mask[(y + 1 - top) * gridW + (x - left)] == 0;
      if (!edge) continue;
      stampBrush(buf, w, h, x, y, argb, size, mirrorX: mirrorX);
    }
  }
}

/// Replaces the connected region of pixels matching the clicked pixel with
/// [argb]. Returns the number of pixels changed.
int floodFill(
  Uint8List buf,
  int w,
  int h,
  int x,
  int y,
  int argb,
) {
  if (x < 0 || y < 0 || x >= w || y >= h) return 0;
  final start = (y * w + x) * 4;
  final tr = buf[start];
  final tg = buf[start + 1];
  final tb = buf[start + 2];
  final ta = buf[start + 3];
  final nr = (argb >> 16) & 0xFF;
  final ng = (argb >> 8) & 0xFF;
  final nb = argb & 0xFF;
  final na = (argb >> 24) & 0xFF;
  if (tr == nr && tg == ng && tb == nb && ta == na) return 0;

  final visited = Uint8List(w * h);
  final stack = <int>[y * w + x];
  var changed = 0;
  while (stack.isNotEmpty) {
    final idx = stack.removeLast();
    if (visited[idx] == 1) continue;
    visited[idx] = 1;
    final o = idx * 4;
    if (buf[o] != tr ||
        buf[o + 1] != tg ||
        buf[o + 2] != tb ||
        buf[o + 3] != ta) {
      continue;
    }
    writePixelExact(buf, idx, argb);
    changed++;
    final px = idx % w;
    final py = idx ~/ w;
    if (px > 0) stack.add(idx - 1);
    if (px < w - 1) stack.add(idx + 1);
    if (py > 0) stack.add(idx - w);
    if (py < h - 1) stack.add(idx + w);
  }
  return changed;
}

double _blendChannel(BlendType mode, double cb, double cs) {
  switch (mode) {
    case BlendType.normal:
      return cs;
    case BlendType.multiply:
      return cb * cs;
    case BlendType.screen:
      return cb + cs - cb * cs;
    case BlendType.overlay:
      return cb <= 0.5
          ? 2.0 * cb * cs
          : 1.0 - 2.0 * (1.0 - cb) * (1.0 - cs);
    case BlendType.add:
      return math.min(1.0, cb + cs);
  }
}

/// Composites [src] over [dst] in place (both RGBA, same length) using the
/// W3C separable blending formula with layer [opacity] and [mode].
void compositeInto(
  Uint8List dst,
  Uint8List src,
  double opacity,
  BlendType mode,
) {
  if (opacity <= 0) return;
  final count = dst.length ~/ 4;
  for (var i = 0; i < count; i++) {
    final o = i * 4;
    final sa = (src[o + 3] / 255.0) * opacity;
    if (sa <= 0) continue;
    final da = dst[o + 3] / 255.0;
    final outA = sa + da * (1.0 - sa);
    if (outA <= 0) continue;
    for (var c = 0; c < 3; c++) {
      final cs = src[o + c] / 255.0;
      final cb = dst[o + c] / 255.0;
      final blended = mode == BlendType.normal
          ? cs
          : _blendChannel(mode, cb, cs);
      final co = sa * (1.0 - da) * cs +
          sa * da * blended +
          (1.0 - sa) * da * cb;
      final out = co / outA;
      dst[o + c] = (out.clamp(0.0, 1.0) * 255.0).round();
    }
    dst[o + 3] = (outA.clamp(0.0, 1.0) * 255.0).round();
  }
}
