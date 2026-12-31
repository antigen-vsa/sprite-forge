import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';

import 'package:material_ui/material_ui.dart';

import '../editor_controller.dart';
import '../engine/pixel_ops.dart';
import '../models/sprite_project.dart';
import '../theme.dart';

/// Rect occupied by the sprite inside [size] for the current zoom and pan.
Rect canvasRect(Size size, int pixelsWide, int pixelsHigh, double zoom, Offset pan) {
  final fit = math.min(size.width / pixelsWide, size.height / pixelsHigh) * 0.86;
  final scale = math.max(fit * zoom, 0.01);
  final width = pixelsWide * scale;
  final height = pixelsHigh * scale;
  final center = size.center(Offset.zero) + pan;
  return Rect.fromLTWH(
    center.dx - width / 2,
    center.dy - height / 2,
    width,
    height,
  );
}

/// Pan and zoom shared by the canvas and its zoom indicator.
class CanvasViewport extends ChangeNotifier {
  double zoom = 1.0;
  Offset pan = Offset.zero;

  bool get isDefault => (zoom - 1.0).abs() < 0.001 && pan.distance < 0.5;

  void setView(double newZoom, Offset newPan) {
    final z = newZoom.clamp(0.5, 8.0).toDouble();
    if (z == zoom && newPan == pan) return;
    zoom = z;
    pan = newPan;
    notifyListeners();
  }

  void zoomBy(double factor) {
    final z = (zoom * factor).clamp(0.5, 8.0).toDouble();
    if (z == zoom) return;
    zoom = z;
    notifyListeners();
  }

  void reset() {
    if (isDefault) return;
    zoom = 1.0;
    pan = Offset.zero;
    notifyListeners();
  }
}

Future<ui.Image>? _checkerFuture;
ui.Image? _checkerImage;

Future<ui.Image> _decodeChecker() {
  final data = Uint8List(16);
  void put(int index, int r, int g, int b) {
    data[index * 4] = r;
    data[index * 4 + 1] = g;
    data[index * 4 + 2] = b;
    data[index * 4 + 3] = 255;
  }

  put(0, 0x1C, 0x1C, 0x24);
  put(1, 0x11, 0x11, 0x17);
  put(2, 0x11, 0x11, 0x17);
  put(3, 0x1C, 0x1C, 0x24);
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    data,
    2,
    2,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}

class CanvasView extends StatefulWidget {
  const CanvasView({
    super.key,
    required this.controller,
    required this.viewport,
  });

  final EditorController controller;
  final CanvasViewport viewport;

  @override
  State<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends State<CanvasView> {
  Size _size = Size.zero;
  final Map<int, Offset> _pointers = <int, Offset>{};
  int? _activePointer;
  bool _panning = false;
  Offset? _panLast;
  bool _pinching = false;
  double _pinchStartZoom = 1;
  double _pinchStartDistance = 1;
  Offset _pinchStartFocal = Offset.zero;
  Offset _pinchStartPan = Offset.zero;

  @override
  void initState() {
    super.initState();
    if (_checkerImage == null) {
      _checkerFuture ??= _decodeChecker();
      _checkerFuture!.then((image) {
        _checkerImage ??= image;
        if (mounted) setState(() {});
      }).catchError((Object _) {});
    }
  }

  PixelPoint _pixelAt(Offset local) {
    final ctrl = widget.controller;
    final rect = canvasRect(
      _size,
      ctrl.project.width,
      ctrl.project.height,
      widget.viewport.zoom,
      widget.viewport.pan,
    );
    final fx = (local.dx - rect.left) / rect.width * ctrl.project.width;
    final fy = (local.dy - rect.top) / rect.height * ctrl.project.height;
    return PixelPoint(fx.floor(), fy.floor());
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_size.isEmpty) return;
    _pointers[event.pointer] = event.localPosition;
    final ctrl = widget.controller;
    if (_pointers.length == 1) {
      _activePointer = event.pointer;
      if (ctrl.tool == EditorTool.pan) {
        _panning = true;
        _panLast = event.localPosition;
      } else {
        _panning = false;
        _panLast = null;
        ctrl.pointerDown(_pixelAt(event.localPosition));
      }
      return;
    }
    if (_pointers.length == 2) {
      if (_activePointer != null && !_panning) ctrl.pointerCancel();
      _activePointer = null;
      _panning = false;
      _panLast = null;
      _pinching = true;
      final pts = _pointers.values.take(2).toList(growable: false);
      _pinchStartFocal = (pts[0] + pts[1]) / 2;
      _pinchStartDistance = math.max((pts[0] - pts[1]).distance, 1.0);
      _pinchStartZoom = widget.viewport.zoom;
      _pinchStartPan = widget.viewport.pan;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    if (_pinching && _pointers.length >= 2) {
      final pts = _pointers.values.take(2).toList(growable: false);
      final focal = (pts[0] + pts[1]) / 2;
      final distance = math.max((pts[0] - pts[1]).distance, 1.0);
      final zoom = _pinchStartZoom * (distance / _pinchStartDistance);
      final pan = _pinchStartPan + (focal - _pinchStartFocal);
      widget.viewport.setView(zoom, pan);
      return;
    }
    if (event.pointer != _activePointer) return;
    if (_panning) {
      final last = _panLast;
      if (last != null) {
        widget.viewport.setView(
          widget.viewport.zoom,
          widget.viewport.pan + (event.localPosition - last),
        );
      }
      _panLast = event.localPosition;
      return;
    }
    widget.controller.pointerMove(_pixelAt(event.localPosition));
  }

  void _endPointer(int pointer, {required bool cancelled}) {
    _pointers.remove(pointer);
    if (_pinching) {
      if (_pointers.length < 2) {
        _pinching = false;
        _activePointer = null;
        _panning = false;
        _panLast = null;
      }
      return;
    }
    if (pointer == _activePointer) {
      if (_panning) {
        _panning = false;
        _panLast = null;
      } else if (cancelled) {
        widget.controller.pointerCancel();
      } else {
        widget.controller.pointerUp();
      }
      _activePointer = null;
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      widget.viewport.zoomBy(event.scrollDelta.dy > 0 ? 0.9 : 1.1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: (event) =>
              _endPointer(event.pointer, cancelled: false),
          onPointerCancel: (event) =>
              _endPointer(event.pointer, cancelled: true),
          onPointerSignal: _onPointerSignal,
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              widget.controller,
              widget.viewport,
            ]),
            builder: (context, _) {
              final ctrl = widget.controller;
              final rect = canvasRect(
                _size,
                ctrl.project.width,
                ctrl.project.height,
                widget.viewport.zoom,
                widget.viewport.pan,
              );
              return CustomPaint(
                size: Size.infinite,
                painter: _CanvasPainter(
                  rect: rect,
                  project: ctrl.project,
                  display: ctrl.displayImage,
                  onion: ctrl.onionSkin ? ctrl.onionImage : null,
                  draft: ctrl.draft,
                  color: ctrl.color,
                  brushSize: ctrl.brushSize,
                  filledShapes: ctrl.filledShapes,
                  mirrorX: ctrl.mirrorX,
                  showGrid: ctrl.showGrid,
                  checker: _checkerImage,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter({
    required this.rect,
    required this.project,
    required this.display,
    required this.onion,
    required this.draft,
    required this.color,
    required this.brushSize,
    required this.filledShapes,
    required this.mirrorX,
    required this.showGrid,
    required this.checker,
  });

  final Rect rect;
  final SpriteProject project;
  final ui.Image? display;
  final ui.Image? onion;
  final ShapeDraft? draft;
  final Color color;
  final int brushSize;
  final bool filledShapes;
  final bool mirrorX;
  final bool showGrid;
  final ui.Image? checker;

  @override
  void paint(Canvas canvas, Size size) {
    if (rect.width <= 0 || rect.height <= 0) return;
    final w = project.width;
    final h = project.height;
    final scale = rect.width / w;
    final clip = RRect.fromRectAndRadius(rect, const Radius.circular(6));

    canvas.save();
    canvas.clipRRect(clip);

    final checkerImg = checker;
    if (checkerImg != null) {
      const cell = 8.0;
      final matrix = Float64List.fromList(<double>[
        cell, 0, 0, 0, //
        0, cell, 0, 0, //
        0, 0, 1, 0, //
        0, 0, 0, 1, //
      ]);
      final shader = ui.ImageShader(
        checkerImg,
        ui.TileMode.repeated,
        ui.TileMode.repeated,
        matrix,
        filterQuality: ui.FilterQuality.none,
      );
      canvas.drawRect(rect, Paint()..shader = shader);
    } else {
      canvas.drawRect(rect, Paint()..color = const Color(0xFF15151B));
    }

    final src = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    final onionImg = onion;
    if (onionImg != null) {
      canvas.drawImageRect(
        onionImg,
        src,
        rect,
        Paint()
          ..filterQuality = ui.FilterQuality.none
          ..isAntiAlias = false
          ..colorFilter =
              const ColorFilter.mode(Color(0x66FFFFFF), BlendMode.modulate),
      );
    }
    final displayImg = display;
    if (displayImg != null) {
      canvas.drawImageRect(
        displayImg,
        src,
        rect,
        Paint()
          ..filterQuality = ui.FilterQuality.none
          ..isAntiAlias = false,
      );
    }

    final activeDraft = draft;
    if (activeDraft != null) {
      _paintDraft(canvas, activeDraft, w, h, scale);
    }

    if (showGrid && scale >= 8) {
      final step = scale < 12 ? 2 : 1;
      final grid = Path();
      for (var x = step; x < w; x += step) {
        final dx = rect.left + x * scale;
        grid.moveTo(dx, rect.top);
        grid.lineTo(dx, rect.bottom);
      }
      for (var y = step; y < h; y += step) {
        final dy = rect.top + y * scale;
        grid.moveTo(rect.left, dy);
        grid.lineTo(rect.right, dy);
      }
      canvas.drawPath(
        grid,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: 0.10),
      );
    }

    canvas.restore();
    canvas.drawRRect(
      clip,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.wine.withValues(alpha: 0.6),
    );
  }

  void _paintDraft(Canvas canvas, ShapeDraft d, int w, int h, double scale) {
    final argb = color.toARGB32();
    final alpha = ((argb >> 24) & 0xFF) / 255.0;
    final previewColor =
        color.withValues(alpha: (alpha * 0.85).clamp(0.3, 0.9).toDouble());
    final paint = Paint()
      ..color = previewColor
      ..isAntiAlias = false;

    void px(int x, int y) {
      if (x < 0 || y < 0 || x >= w || y >= h) return;
      canvas.drawRect(
        Rect.fromLTWH(
          rect.left + x * scale,
          rect.top + y * scale,
          scale + 0.5,
          scale + 0.5,
        ),
        paint,
      );
      if (!mirrorX) return;
      final mx = w - 1 - x;
      if (mx == x) return;
      canvas.drawRect(
        Rect.fromLTWH(
          rect.left + mx * scale,
          rect.top + y * scale,
          scale + 0.5,
          scale + 0.5,
        ),
        paint,
      );
    }

    final s = brushSize.clamp(1, 16);

    void stamp(int cx, int cy) {
      if (s == 1) {
        px(cx, cy);
        return;
      }
      final start = -(s ~/ 2);
      final radius = s / 2.0;
      for (var dy = 0; dy < s; dy++) {
        for (var dx = 0; dx < s; dx++) {
          if (s > 2) {
            final ox = dx + 0.5 - s / 2.0;
            final oy = dy + 0.5 - s / 2.0;
            if (ox * ox + oy * oy > radius * radius + 0.01) continue;
          }
          px(cx + start + dx, cy + start + dy);
        }
      }
    }

    void line(int x0, int y0, int x1, int y1) {
      var x = x0;
      var y = y0;
      final dx = (x1 - x0).abs();
      final dy = -(y1 - y0).abs();
      final sx = x0 < x1 ? 1 : -1;
      final sy = y0 < y1 ? 1 : -1;
      var err = dx + dy;
      var guard = 0;
      while (guard++ < 10000) {
        stamp(x, y);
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

    if (d.tool == EditorTool.line) {
      line(d.start.x, d.start.y, d.end.x, d.end.y);
      return;
    }

    final left = math.min(d.start.x, d.end.x);
    final right = math.max(d.start.x, d.end.x);
    final top = math.min(d.start.y, d.end.y);
    final bottom = math.max(d.start.y, d.end.y);

    if (d.tool == EditorTool.rect) {
      if (filledShapes) {
        for (var y = top; y <= bottom; y++) {
          for (var x = left; x <= right; x++) {
            px(x, y);
          }
        }
      } else {
        line(left, top, right, top);
        line(left, bottom, right, bottom);
        line(left, top, left, bottom);
        line(right, top, right, bottom);
      }
      return;
    }

    if (d.tool == EditorTool.ellipse) {
      final cx = (left + right + 1) / 2.0;
      final cy = (top + bottom + 1) / 2.0;
      final rx = math.max((right - left + 1) / 2.0, 0.5);
      final ry = math.max((bottom - top + 1) / 2.0, 0.5);
      bool inside(int x, int y) {
        final nx = (x + 0.5 - cx) / rx;
        final ny = (y + 0.5 - cy) / ry;
        return nx * nx + ny * ny <= 1.0;
      }

      if (filledShapes) {
        for (var y = top; y <= bottom; y++) {
          for (var x = left; x <= right; x++) {
            if (inside(x, y)) px(x, y);
          }
        }
      } else {
        for (var y = top; y <= bottom; y++) {
          for (var x = left; x <= right; x++) {
            if (!inside(x, y)) continue;
            final edge = x == left ||
                x == right ||
                y == top ||
                y == bottom ||
                !inside(x - 1, y) ||
                !inside(x + 1, y) ||
                !inside(x, y - 1) ||
                !inside(x, y + 1);
            if (edge) stamp(x, y);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter oldDelegate) => true;
}
