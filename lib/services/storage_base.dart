import 'dart:typed_data';

import '../models/sprite_project.dart';

/// A project loaded from storage together with its cached thumbnail PNG.
class LoadedProject {
  const LoadedProject(this.project, this.thumb);

  final SpriteProject project;
  final Uint8List? thumb;
}

/// Persistence contract used by the library.
abstract class ProjectStorage {
  Future<void> init();

  Future<List<LoadedProject>> loadAll();

  Future<void> save(SpriteProject project, Uint8List? thumbPng);

  Future<void> delete(String id);
}

/// In-memory storage: used on the web preview and as a test double.
class MemoryProjectStorage implements ProjectStorage {
  final Map<String, LoadedProject> _items = <String, LoadedProject>{};
  int saveCount = 0;

  @override
  Future<void> init() async {}

  @override
  Future<List<LoadedProject>> loadAll() async =>
      _items.values.toList(growable: false);

  @override
  Future<void> save(SpriteProject project, Uint8List? thumbPng) async {
    saveCount++;
    final celsCopy = <String, Uint8List>{
      for (final entry in project.cels.entries)
        entry.key: Uint8List.fromList(entry.value),
    };
    final clone = SpriteProject.fromJson(project.toJson(), celsCopy);
    _items[project.id] = LoadedProject(
      clone ?? project,
      thumbPng == null ? null : Uint8List.fromList(thumbPng),
    );
  }

  @override
  Future<void> delete(String id) async {
    _items.remove(id);
  }
}
