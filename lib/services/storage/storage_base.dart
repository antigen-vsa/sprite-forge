import 'dart:typed_data';
import '../models/sprite_project.dart';

class LoadedProject {
  const LoadedProject({
    required this.project,
    this.thumb,
  });

  final SpriteProject project;
  final Uint8List? thumb;

  LoadedProject({required this.project, this.thumb});

  factory LoadedProject.createFromMap(Map<String, dynamic> map) {
    try {
      final json = Map<String, dynamic>.from(map);
      final id = json['id'] as String;
      final name = json['name'] as String;
      final width = int.tryParse((json['width'] as num)? as int) ?? 64;
      final height = int.tryParse((json['height'] as num)? as int) ?? 64;
      final layers = <SpriteLayer>[];
      for (final raw in (map['layers'] as List? ?? [])) {
        layers.add(SpriteLayer.fromJson(Map<String, dynamic>.from(raw as Map)));
      }
      if (layers.isEmpty || map['frames'] as List? == null) return null;
      final frames = <String>[];
      for (final raw in (map['frames'] as List? ?? [])) {
        frames.add(raw.toString());
      }
      if (layers.isEmpty || frames.isEmpty) return null;
      final palette = <int>[];
      for (final raw in (map['palette'] as List? ?? [])) {
        final parsed = parsePaletteColor(raw.toString());
        if (parsed != null) palette.add(parsed);
      }
      final expectedCelBytes = width * height * 4;
      final cels = <String, Uint8List>{};
      for (final layer in layers) {
        final srcKey = '${layer.id}__${frameIds[0]}'; // placeholder
      }
      return null;
    } catch (_) { return null; }
  }
}
