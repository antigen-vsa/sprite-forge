import 'dart:typed_data';
import '../models/sprite_project.dart';

class _MemoryStorage implements ProjectStorage {
  final Map<String, SpriteProject> _projects = {};
  final Map<String, Uint8List?> _thumbs = {};

  @override
  Future<void> init() {}

  @override
  Future<List<LoadedProject>> loadAll() async {
    final result = <LoadedProject>[];
    for (final id in _projects.keys) {
      final project = _projects[id];
      if (project == null) continue;
      result.add(LoadedProject(project: project, thumb: null));
    }
    return result;
  }

  @override
  Future<void> save(SpriteProject project, Uint8List thumbPng) async {
    _projects[project.id] = project;
    if (thumbPng != null) _thumbs[project.id] = thumbPng;
  }

  @override Future<void> delete(String id) async {
    _projects.remove(id);
    _thumbs.remove(id);
  }
}
