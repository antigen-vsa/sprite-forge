import 'dart:math' as math;
import 'dart:typed_data';

import '../engine/pixel_ops.dart';

/// A single layer of a sprite project. Layers span every frame.
class SpriteLayer {
  SpriteLayer({
    required this.id,
    required this.name,
    this.visible = true,
    this.locked = false,
    this.opacity = 1.0,
    this.blend = BlendType.normal,
  });

  final String id;
  String name;
  bool visible;
  bool locked;
  double opacity;
  BlendType blend;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'visible': visible,
        'locked': locked,
        'opacity': opacity,
        'blend': blend.name,
      };

  factory SpriteLayer.fromJson(Map<String, dynamic> json) => SpriteLayer(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? 'Layer',
        visible: (json['visible'] as bool?) ?? true,
        locked: (json['locked'] as bool?) ?? false,
        opacity: ((json['opacity'] as num?) ?? 1.0).toDouble().clamp(0.0, 1.0).toDouble(),
        blend: BlendTypeInfo.parse(json['blend'] as String?),
      );

  SpriteLayer copyWith({String? id, String? name}) => SpriteLayer(
        id: id ?? this.id,
        name: name ?? this.name,
        visible: visible,
        locked: locked,
        opacity: opacity,
        blend: blend,
      );
}

/// Categories used to organize the sprite library.
class SpriteCategory {
  static const List<String> all = [
    'character',
    'item',
    'tile',
    'ui',
    'fx',
    'other',
  ];

  static String label(String category) {
    switch (category) {
      case 'character':
        return 'Character';
      case 'item':
        return 'Item';
      case 'tile':
        return 'Tile';
      case 'ui':
        return 'UI';
      case 'fx':
        return 'FX';
      default:
        return 'Other';
    }
  }
}

/// A pixel art document: canvas size, layers, frames, cels and metadata.
///
/// Pixel buffers are stored as raw RGBA bytes (`width * height * 4`), keyed by
/// [celKey] so every layer/frame pair can hold its own cel.
class SpriteProject {
  SpriteProject({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.layers,
    required this.frameIds,
    required this.cels,
    required this.palette,
    required this.category,
    required this.favorite,
    required this.fps,
    required this.createdAt,
    required this.updatedAt,
  });

  static const int minCanvas = 1;
  static const int maxCanvas = 512;
  static const int maxUndo = 80;

  String id;
  String name;
  final int width;
  final int height;
  List<SpriteLayer> layers;
  List<String> frameIds;
  Map<String, Uint8List> cels;
  List<int> palette;
  String category;
  bool favorite;
  int fps;
  final DateTime createdAt;
  DateTime updatedAt;

  static final math.Random _random = math.Random();
  static int _seq = 0;

  static String newId(String prefix) {
    final micros = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final seq = (_seq++).toRadixString(36);
    final extra = _random.nextInt(46656).toRadixString(36).padLeft(3, '0');
    return '$prefix${micros}${seq}${extra}';
  }

  static String celKey(String layerId, String frameId) =>
      '${layerId}__$frameId';

  int get pixelCount => width * height;
  int get celBytes => width * height * 4;

  Uint8List newCel() => Uint8List(celBytes);

  /// Returns the stored cel buffer, or a fresh zero-filled buffer when
  /// [create] is false and the cel does not exist yet.
  Uint8List celFor(String layerId, String frameId, {bool create = false}) {
    final key = celKey(layerId, frameId);
    final existing = cels[key];
    if (existing != null) return existing;
    final fresh = Uint8List(celBytes);
    if (create) cels[key] = fresh;
    return fresh;
  }

  Uint8List ensureCel(String layerId, String frameId) =>
      celFor(layerId, frameId, create: true);

  /// Composites all visible layers of [frameIndex] into a fresh RGBA buffer.
  Uint8List compositeFrame(int frameIndex) {
    final dst = Uint8List(celBytes);
    if (frameIds.isEmpty) return dst;
    final fid = frameIds[frameIndex.clamp(0, frameIds.length - 1).toInt()];
    for (final layer in layers) {
      if (!layer.visible || layer.opacity <= 0) continue;
      final src = cels[celKey(layer.id, fid)];
      if (src == null) continue;
      compositeInto(dst, src, layer.opacity, layer.blend);
    }
    return dst;
  }

  factory SpriteProject.create({
    required String name,
    required int width,
    required int height,
    String category = 'other',
    List<int> palette = const [],
  }) {
    final layer = SpriteLayer(id: newId('l'), name: 'Layer 1');
    final frameId = newId('f');
    final now = DateTime.now();
    return SpriteProject(
      id: newId('p'),
      name: name,
      width: width.clamp(minCanvas, maxCanvas).toInt(),
      height: height.clamp(minCanvas, maxCanvas).toInt(),
      layers: [layer],
      frameIds: [frameId],
      cels: {celKey(layer.id, frameId): Uint8List(width * height * 4)},
      palette: List<int>.from(palette),
      category: category,
      favorite: false,
      fps: 8,
      createdAt: now,
      updatedAt: now,
    );
  }

  SpriteProject duplicate({String? newName}) {
    final layerMap = <String, String>{};
    final newLayers = <SpriteLayer>[];
    for (final layer in layers) {
      final newLayerId = newId('l');
      layerMap[layer.id] = newLayerId;
      newLayers.add(layer.copyWith(id: newLayerId));
    }
    final frameMap = <String, String>{};
    final newFrames = <String>[];
    for (final fid in frameIds) {
      final newFid = newId('f');
      frameMap[fid] = newFid;
      newFrames.add(newFid);
    }
    final newCels = <String, Uint8List>{};
    for (final layer in layers) {
      for (final fid in frameIds) {
        final src = cels[celKey(layer.id, fid)];
        if (src == null) continue;
        newCels[celKey(layerMap[layer.id]!, frameMap[fid]!)] =
            Uint8List.fromList(src);
      }
    }
    final now = DateTime.now();
    return SpriteProject(
      id: newId('p'),
      name: newName ?? name,
      width: width,
      height: height,
      layers: newLayers,
      frameIds: newFrames,
      cels: newCels,
      palette: List<int>.from(palette),
      category: category,
      favorite: favorite,
      fps: fps,
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'id': id,
        'name': name,
        'width': width,
        'height': height,
        'fps': fps,
        'category': category,
        'favorite': favorite,
        'layers': layers.map((l) => l.toJson()).toList(),
        'frames': List<String>.from(frameIds),
        'palette': palette
            .map((c) => '#${(c & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0')}')
            .toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  static SpriteProject? fromJson(
    Map<String, dynamic> json,
    Map<String, Uint8List> cels,
  ) {
    try {
      final width = (json['width'] as num).toInt();
      final height = (json['height'] as num).toInt();
      final layers = <SpriteLayer>[];
      for (final raw in (json['layers'] as List? ?? const [])) {
        layers.add(SpriteLayer.fromJson(Map<String, dynamic>.from(raw as Map)));
      }
      final frames = <String>[];
      for (final raw in (json['frames'] as List? ?? const [])) {
        frames.add(raw.toString());
      }
      if (layers.isEmpty || frames.isEmpty) return null;
      final palette = <int>[];
      for (final raw in (json['palette'] as List? ?? const [])) {
        final parsed = parsePaletteColor(raw.toString());
        if (parsed != null) palette.add(parsed);
      }
      final expected = width * height * 4;
      cels.removeWhere((_, bytes) => bytes.length != expected);
      return SpriteProject(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? 'Untitled',
        width: width,
        height: height,
        layers: layers,
        frameIds: frames,
        cels: cels,
        palette: palette,
        category: (json['category'] as String?) ?? 'other',
        favorite: (json['favorite'] as bool?) ?? false,
        fps: ((json['fps'] as num?) ?? 8).toInt().clamp(1, 24).toInt(),
        createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
            DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  static int? parsePaletteColor(String raw) {
    var s = raw.trim().replaceFirst('#', '');
    if (s.length == 6) s = 'FF$s';
    if (s.length != 8) return null;
    final value = int.tryParse(s, radix: 16);
    if (value == null) return null;
    return value;
  }
}
