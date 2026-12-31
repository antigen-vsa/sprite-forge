import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'core/color_utils.dart';
import 'engine/pixel_ops.dart';
import 'models/sprite_project.dart';
import 'services/library_controller.dart';

enum EditorTool { pencil, eraser, bucket, line, rect, ellipse, eyedropper, pan }

/// In-progress shape shown as an overlay until the pointer is released.
class ShapeDraft {
  const ShapeDraft({required this.tool, required this.start, required this.end});

  final EditorTool tool;
  final PixelPoint start;
  final PixelPoint end;

  ShapeDraft withEnd(PixelPoint point) =>
      ShapeDraft(tool: tool, start: start, end: point);
}

class _HistoryEntry {
  _HistoryEntry(this.before, this.after);

  final Uint8List before;
  final Uint8List after;
}

/// Editing session state: tools, layers, frames, history and the live
/// composite image handed to the canvas painter.
class EditorController extends ChangeNotifier {
  EditorController({
    required this.project,
    required this.library,
    this.onNotice,
  }) {
    _layerIndex = project.layers.length - 1;
    _color = Color(recents.first);
    _renderNow();
  }

  final SpriteProject project;
  final LibraryController library;
  void Function(String message)? onNotice;

  // Tools & brush.
  EditorTool tool = EditorTool.pencil;
  EditorTool _drawTool = EditorTool.pencil;
  late Color _color;
  int brushSize = 1;
  bool mirrorX = false;
  bool filledShapes = false;
  bool showGrid = true;
  bool onionSkin = false;

  Color get color => _color;

  // Selection.
  late int _layerIndex;
  int _frameIndex = 0;

  int get layerIndex => _layerIndex.clamp(0, project.layers.length - 1).toInt();

  SpriteLayer get activeLayer => project.layers[layerIndex];

  int get frameIndex => _frameIndex.clamp(0, project.frameIds.length - 1).toInt();

  String get activeFrameId => project.frameIds[frameIndex];

  String get activeCelKey => SpriteProject.celKey(activeLayer.id, activeFrameId);

  // Composite images for the painter.
  ui.Image? displayImage;
  ui.Image? onionImage;

  // Color history (ARGB values), newest first.
  final List<int> recents = <int>[
    0xFFD42A5C,
    0xFFFF5C8A,
    0xFFF5F1F3,
    0xFF1A1A22,
    0xFFFFB3C8,
  ];

  // Undo / redo, kept per cel so switching layers keeps each history.
  final Map<String, List<_HistoryEntry>> _undo =
      <String, List<_HistoryEntry>>{};
  final Map<String, List<_HistoryEntry>> _redo =
      <String, List<_HistoryEntry>>{};

  bool get canUndo => _undo[activeCelKey]?.isNotEmpty ?? false;

  bool get canRedo => _redo[activeCelKey]?.isNotEmpty ?? false;

  // Stroke state.
  bool _strokeActive = false;
  bool _strokeIsShape = false;
  bool _strokeIsFreehand = false;
  bool _strokeErases = false;
  String? _strokeKey;
  Uint8List? _strokeBefore;
  PixelPoint? _lastPoint;
  ShapeDraft? draft;

  // Playback.
  bool _playing = false;
  Timer? _playTimer;

  bool get playing => _playing;

  // Rendering.
  bool _disposed = false;
  bool _renderQueued = false;
  int _renderGen = 0;

  // ---------------------------------------------------------------------------
  // Tool / brush state
  // ---------------------------------------------------------------------------

  void setTool(EditorTool value) {
    if (tool == value) return;
    if (value != EditorTool.eyedropper && value != EditorTool.pan) {
      _drawTool = value;
    }
    tool = value;
    if (!_strokeActive) draft = null;
    notifyListeners();
  }

  void cycleBrushSize() {
    const sizes = <int>[1, 2, 3, 4, 6, 8, 12];
    final index = sizes.indexOf(brushSize);
    brushSize = sizes[(index + 1) % sizes.length];
    notifyListeners();
  }

  void toggleMirror() {
    mirrorX = !mirrorX;
    notifyListeners();
  }

  void toggleGrid() {
    showGrid = !showGrid;
    notifyListeners();
  }

  void toggleOnion() {
    onionSkin = !onionSkin;
    notifyListeners();
    _scheduleRender();
  }

  void toggleFilled() {
    filledShapes = !filledShapes;
    onNotice?.call(
      filledShapes ? 'Filled shapes on.' : 'Outline shapes on.',
    );
    notifyListeners();
  }

  void setColor(Color value) {
    _color = value;
    final argb = value.toARGB32();
    recents.remove(argb);
    recents.insert(0, argb);
    if (recents.length > 14) recents.removeRange(14, recents.length);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Palette
  // ---------------------------------------------------------------------------

  void addPaletteColor(Color value) {
    final argb = value.toARGB32();
    if (project.palette.contains(argb)) return;
    project.palette.add(argb);
    library.markDirty(project);
    notifyListeners();
  }

  void removePaletteColor(int argb) {
    if (!project.palette.remove(argb)) return;
    library.markDirty(project);
    notifyListeners();
  }

  void applyPalettePreset(PalettePreset preset) {
    project.palette
      ..clear()
      ..addAll(preset.colors.map((c) => c.toARGB32()));
    library.markDirty(project);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Layers
  // ---------------------------------------------------------------------------

  void selectLayer(int index) {
    if (index < 0 || index >= project.layers.length) return;
    if (_strokeActive) pointerUp();
    if (_layerIndex == index) return;
    _layerIndex = index;
    notifyListeners();
  }

  void addLayer() {
    final id = SpriteProject.newId('l');
    final layer = SpriteLayer(id: id, name: 'Layer ${project.layers.length + 1}');
    project.layers.add(layer);
    for (final fid in project.frameIds) {
      project.ensureCel(id, fid);
    }
    _layerIndex = project.layers.length - 1;
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  void duplicateLayer(int index) {
    if (index < 0 || index >= project.layers.length) return;
    final source = project.layers[index];
    final id = SpriteProject.newId('l');
    final copy = SpriteLayer(
      id: id,
      name: '${source.name} copy',
      visible: source.visible,
      opacity: source.opacity,
      blend: source.blend,
    );
    project.layers.insert(index + 1, copy);
    for (final fid in project.frameIds) {
      final bytes = project.cels[SpriteProject.celKey(source.id, fid)];
      project.cels[SpriteProject.celKey(id, fid)] = bytes == null
          ? Uint8List(project.celBytes)
          : Uint8List.fromList(bytes);
    }
    _layerIndex = index + 1;
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  void deleteLayer(int index) {
    if (index < 0 || index >= project.layers.length) return;
    if (project.layers.length <= 1) {
      onNotice?.call('A sprite needs at least one layer.');
      return;
    }
    final removed = project.layers.removeAt(index);
    for (final fid in project.frameIds) {
      final key = SpriteProject.celKey(removed.id, fid);
      project.cels.remove(key);
      _undo.remove(key);
      _redo.remove(key);
    }
    if (_layerIndex >= project.layers.length) {
      _layerIndex = project.layers.length - 1;
    }
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  /// Positive [delta] moves the layer up (closer to the top of the stack).
  void moveLayer(int index, int delta) {
    final target = index + delta;
    if (index < 0 ||
        index >= project.layers.length ||
        target < 0 ||
        target >= project.layers.length) {
      return;
    }
    final layer = project.layers.removeAt(index);
    project.layers.insert(target, layer);
    if (layerIndex == index) _layerIndex = target;
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  void toggleLayerVisible(int index) {
    if (index < 0 || index >= project.layers.length) return;
    final layer = project.layers[index];
    layer.visible = !layer.visible;
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  void toggleLayerLocked(int index) {
    if (index < 0 || index >= project.layers.length) return;
    final layer = project.layers[index];
    layer.locked = !layer.locked;
    library.markDirty(project);
    notifyListeners();
  }

  void renameLayer(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    activeLayer.name = clean;
    library.markDirty(project);
    notifyListeners();
  }

  void setLayerOpacity(double value) {
    activeLayer.opacity = value.clamp(0.0, 1.0).toDouble();
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  void setLayerBlend(BlendType blend) {
    if (activeLayer.blend == blend) return;
    activeLayer.blend = blend;
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  // ---------------------------------------------------------------------------
  // Frames
  // ---------------------------------------------------------------------------

  void selectFrame(int index) {
    if (index < 0 || index >= project.frameIds.length) return;
    if (_strokeActive) pointerUp();
    stopPlayback();
    if (frameIndex == index) return;
    _frameIndex = index;
    notifyListeners();
    _scheduleRender();
  }

  /// Inserts a frame right after the current one (blank or a copy of it).
  void addFrame({bool duplicate = false}) {
    if (_strokeActive) pointerUp();
    stopPlayback();
    final sourceFid = activeFrameId;
    final id = SpriteProject.newId('f');
    final at = frameIndex + 1;
    project.frameIds.insert(at, id);
    for (final layer in project.layers) {
      final copyKey = SpriteProject.celKey(layer.id, id);
      if (duplicate) {
        final source = project.cels[SpriteProject.celKey(layer.id, sourceFid)];
        project.cels[copyKey] = source == null
            ? Uint8List(project.celBytes)
            : Uint8List.fromList(source);
      } else {
        project.cels[copyKey] = Uint8List(project.celBytes);
      }
    }
    _frameIndex = at;
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  void deleteFrame(int index) {
    if (index < 0 || index >= project.frameIds.length) return;
    if (project.frameIds.length <= 1) {
      onNotice?.call('A sprite needs at least one frame.');
      return;
    }
    if (_strokeActive) pointerUp();
    stopPlayback();
    final fid = project.frameIds.removeAt(index);
    for (final layer in project.layers) {
      final key = SpriteProject.celKey(layer.id, fid);
      project.cels.remove(key);
      _undo.remove(key);
      _redo.remove(key);
    }
    _frameIndex = frameIndex.clamp(0, project.frameIds.length - 1).toInt();
    library.markDirty(project);
    notifyListeners();
    _scheduleRender();
  }

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------

  void togglePlayback() {
    if (_playing) {
      stopPlayback();
    } else {
      startPlayback();
    }
  }

  void startPlayback() {
    if (project.frameIds.length < 2) {
      onNotice?.call('Add another frame to preview the animation.');
      return;
    }
    if (_strokeActive) return;
    _playing = true;
    _startPlayTimer();
    notifyListeners();
  }

  void stopPlayback() {
    if (!_playing && _playTimer == null) return;
    _playing = false;
    _playTimer?.cancel();
    _playTimer = null;
    notifyListeners();
  }

  void _startPlayTimer() {
    _playTimer?.cancel();
    final interval =
        Duration(milliseconds: (1000 / project.fps.clamp(1, 24)).round());
    _playTimer = Timer.periodic(interval, (_) {
      if (_disposed) return;
      _frameIndex = (frameIndex + 1) % project.frameIds.length;
      notifyListeners();
      _scheduleRender();
    });
  }

  void setFps(int fps) {
    final value = fps.clamp(1, 24).toInt();
    if (project.fps == value) return;
    project.fps = value;
    if (_playing) _startPlayTimer();
    library.markDirty(project);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Pointer input
  // ---------------------------------------------------------------------------

  bool _isInside(PixelPoint p) =>
      p.x >= 0 && p.y >= 0 && p.x < project.width && p.y < project.height;

  bool _canEditActiveLayer() {
    if (_playing) stopPlayback();
    final layer = activeLayer;
    if (layer.locked) {
      onNotice?.call('${layer.name} is locked. Unlock it in Layers to draw.');
      return false;
    }
    if (!layer.visible) {
      onNotice?.call('${layer.name} is hidden. Show it in Layers to draw.');
      return false;
    }
    return true;
  }

  void pointerDown(PixelPoint point) {
    if (_disposed) return;
    if (_playing) stopPlayback();
    final active = tool;
    if (active == EditorTool.pan) return;
    if (active == EditorTool.eyedropper) {
      _pickColor(point);
      return;
    }
    if (_strokeActive) return;
    if (!_canEditActiveLayer()) return;

    final key = activeCelKey;
    final buf = project.ensureCel(activeLayer.id, activeFrameId);
    final argb = active == EditorTool.eraser ? 0 : color.toARGB32();

    if (active == EditorTool.line ||
        active == EditorTool.rect ||
        active == EditorTool.ellipse) {
      if (!_isInside(point)) return;
      _beginStroke(key, buf);
      _strokeIsShape = true;
      draft = ShapeDraft(tool: active, start: point, end: point);
      notifyListeners();
      return;
    }

    if (active == EditorTool.bucket) {
      if (!_isInside(point)) return;
      final before = Uint8List.fromList(buf);
      final changed =
          floodFill(buf, project.width, project.height, point.x, point.y, argb);
      if (changed > 0) {
        _pushHistory(key, before, Uint8List.fromList(buf));
        _afterEdit(render: true);
      }
      return;
    }

    // Pencil / eraser.
    if (!_isInside(point)) return;
    _beginStroke(key, buf);
    _strokeIsFreehand = true;
    _strokeErases = active == EditorTool.eraser;
    _lastPoint = point;
    stampBrush(
      buf,
      project.width,
      project.height,
      point.x,
      point.y,
      argb,
      brushSize,
      mirrorX: mirrorX,
    );
    _scheduleRender();
  }

  void pointerMove(PixelPoint point) {
    if (_disposed || !_strokeActive) return;
    if (_strokeIsShape) {
      final current = draft;
      if (current != null) {
        draft = current.withEnd(point);
        notifyListeners();
      }
      return;
    }
    if (!_strokeIsFreehand) return;
    final key = _strokeKey;
    if (key == null) return;
    final buf = project.cels[key];
    if (buf == null) return;
    final last = _lastPoint ?? point;
    final argb = _strokeErases ? 0 : color.toARGB32();
    drawLine(
      buf,
      project.width,
      project.height,
      last.x,
      last.y,
      point.x,
      point.y,
      argb,
      size: brushSize,
      mirrorX: mirrorX,
    );
    _lastPoint = point;
    _scheduleRender();
  }

  void pointerUp() {
    if (!_strokeActive) {
      if (draft != null) {
        draft = null;
        notifyListeners();
      }
      return;
    }
    final key = _strokeKey;
    final before = _strokeBefore;
    if (key == null || before == null) {
      _resetStroke();
      notifyListeners();
      return;
    }
    if (_strokeIsShape) {
      final shape = draft;
      final buf = project.cels[key];
      if (shape != null && buf != null) {
        final argb = color.toARGB32();
        _rasterizeShape(buf, shape, argb);
        _pushHistory(key, before, Uint8List.fromList(buf));
        _resetStroke();
        _afterEdit(render: true);
        return;
      }
      _resetStroke();
      notifyListeners();
      return;
    }
    if (_strokeIsFreehand) {
      final buf = project.cels[key];
      if (buf != null && !_sameBytes(before, buf)) {
        _pushHistory(key, before, Uint8List.fromList(buf));
        _resetStroke();
        _afterEdit(render: false);
        return;
      }
    }
    _resetStroke();
    notifyListeners();
  }

  /// Aborts the active stroke (second finger lands, pointer cancelled).
  void pointerCancel() {
    if (!_strokeActive) {
      if (draft != null) {
        draft = null;
        notifyListeners();
      }
      return;
    }
    if (!_strokeIsShape) {
      final key = _strokeKey;
      final before = _strokeBefore;
      if (key != null && before != null) {
        final buf = project.cels[key];
        if (buf != null && buf.length == before.length) {
          buf.setAll(0, before);
          _scheduleRender();
        }
      }
    }
    _resetStroke();
    notifyListeners();
  }

  void _beginStroke(String key, Uint8List buf) {
    _strokeActive = true;
    _strokeIsShape = false;
    _strokeIsFreehand = false;
    _strokeErases = false;
    _strokeKey = key;
    _strokeBefore = Uint8List.fromList(buf);
    _lastPoint = null;
    draft = null;
  }

  void _resetStroke() {
    _strokeActive = false;
    _strokeIsShape = false;
    _strokeIsFreehand = false;
    _strokeErases = false;
    _strokeKey = null;
    _strokeBefore = null;
    _lastPoint = null;
    draft = null;
  }

  void _rasterizeShape(Uint8List buf, ShapeDraft shape, int argb) {
    if (shape.tool == EditorTool.line) {
      drawLine(
        buf,
        project.width,
        project.height,
        shape.start.x,
        shape.start.y,
        shape.end.x,
        shape.end.y,
        argb,
        size: brushSize,
        mirrorX: mirrorX,
      );
    } else if (shape.tool == EditorTool.rect) {
      drawRect(
        buf,
        project.width,
        project.height,
        shape.start.x,
        shape.start.y,
        shape.end.x,
        shape.end.y,
        argb,
        size: brushSize,
        filled: filledShapes,
        mirrorX: mirrorX,
      );
    } else if (shape.tool == EditorTool.ellipse) {
      drawEllipse(
        buf,
        project.width,
        project.height,
        shape.start.x,
        shape.start.y,
        shape.end.x,
        shape.end.y,
        argb,
        size: brushSize,
        filled: filledShapes,
        mirrorX: mirrorX,
      );
    }
  }

  void _pickColor(PixelPoint point) {
    if (!_isInside(point)) return;
    final rgba = project.compositeFrame(frameIndex);
    final offset = (point.y * project.width + point.x) * 4;
    final alpha = rgba[offset + 3];
    if (alpha == 0) {
      onNotice?.call('That pixel is transparent.');
      return;
    }
    final argb = (alpha << 24) |
        (rgba[offset] << 16) |
        (rgba[offset + 1] << 8) |
        rgba[offset + 2];
    setColor(Color(argb));
    tool = _drawTool;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // History
  // ---------------------------------------------------------------------------

  void _pushHistory(String key, Uint8List before, Uint8List after) {
    final stack = _undo.putIfAbsent(key, () => <_HistoryEntry>[]);
    stack.add(_HistoryEntry(before, after));
    if (stack.length > SpriteProject.maxUndo) stack.removeAt(0);
    _redo.remove(key);
  }

  void undo() {
    if (_playing) stopPlayback();
    if (_strokeActive) return;
    final key = activeCelKey;
    final stack = _undo[key];
    if (stack == null || stack.isEmpty) return;
    final entry = stack.removeLast();
    final buf = project.ensureCel(activeLayer.id, activeFrameId);
    if (buf.length == entry.before.length) buf.setAll(0, entry.before);
    _redo.putIfAbsent(key, () => <_HistoryEntry>[]).add(entry);
    _afterEdit(render: true);
  }

  void redo() {
    if (_playing) stopPlayback();
    if (_strokeActive) return;
    final key = activeCelKey;
    final stack = _redo[key];
    if (stack == null || stack.isEmpty) return;
    final entry = stack.removeLast();
    final buf = project.ensureCel(activeLayer.id, activeFrameId);
    if (buf.length == entry.after.length) buf.setAll(0, entry.after);
    _undo.putIfAbsent(key, () => <_HistoryEntry>[]).add(entry);
    _afterEdit(render: true);
  }

  bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _afterEdit({required bool render}) {
    if (render) _scheduleRender();
    library.markDirty(project);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Rendering
  // ---------------------------------------------------------------------------

  void _scheduleRender() {
    if (_disposed || _renderQueued) return;
    _renderQueued = true;
    unawaited(_renderNow());
  }

  Future<ui.Image> _decode(Uint8List rgba, int width, int height) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Future<void> _renderNow() async {
    _renderQueued = false;
    if (_disposed) return;
    final gen = ++_renderGen;
    final width = project.width;
    final height = project.height;

    ui.Image composite;
    try {
      composite = await _decode(project.compositeFrame(frameIndex), width, height);
    } catch (_) {
      return;
    }
    if (_disposed || gen != _renderGen) {
      composite.dispose();
      return;
    }
    displayImage?.dispose();
    displayImage = composite;

    if (onionSkin && project.frameIds.length > 1) {
      final count = project.frameIds.length;
      final prev = (frameIndex - 1 + count) % count;
      ui.Image onion;
      try {
        onion = await _decode(project.compositeFrame(prev), width, height);
      } catch (_) {
        if (!_disposed && gen == _renderGen) notifyListeners();
        return;
      }
      if (_disposed || gen != _renderGen) {
        onion.dispose();
        return;
      }
      onionImage?.dispose();
      onionImage = onion;
    } else {
      onionImage?.dispose();
      onionImage = null;
    }
    if (!_disposed && gen == _renderGen) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _playTimer?.cancel();
    _playTimer = null;
    displayImage?.dispose();
    displayImage = null;
    onionImage?.dispose();
    onionImage = null;
    super.dispose();
  }
}
