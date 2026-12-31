import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../engine/exporter.dart';
import '../models/sprite_project.dart';
import 'storage.dart';

/// Owns the sprite library: loading, metadata edits and debounced saving.
class LibraryController extends ChangeNotifier {
  LibraryController({ProjectStorage? storage})
      : _storage = storage ?? createProjectStorage();

  final ProjectStorage _storage;
  final Map<String, SpriteProject> _projects = <String, SpriteProject>{};
  final Map<String, Uint8List?> _thumbs = <String, Uint8List?>{};
  final Map<String, Timer> _timers = <String, Timer>{};
  final Map<String, Future<void>> _queues = <String, Future<void>>{};
  final Set<String> _pending = <String>{};
  bool _loading = true;
  bool _loadStarted = false;
  bool _disposed = false;

  bool get loading => _loading;

  /// Newest first.
  List<SpriteProject> get projects {
    final list = _projects.values.toList(growable: false);
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  SpriteProject? projectById(String id) => _projects[id];

  Uint8List? thumbById(String id) => _thumbs[id];

  Future<void> load() async {
    if (_loadStarted) return;
    _loadStarted = true;
    try {
      await _storage.init();
      final loaded = await _storage.loadAll();
      _projects.clear();
      _thumbs.clear();
      for (final item in loaded) {
        _projects[item.project.id] = item.project;
        _thumbs[item.project.id] = item.thumb;
      }
    } catch (_) {}
    if (_disposed) return;
    _loading = false;
    notifyListeners();
  }

  SpriteProject createProject({
    required String name,
    required int width,
    required int height,
    String category = 'other',
    List<int> palette = const <int>[],
  }) {
    final clean = name.trim();
    final project = SpriteProject.create(
      name: clean.isEmpty ? 'Untitled' : clean,
      width: width,
      height: height,
      category: category,
      palette: palette,
    );
    _projects[project.id] = project;
    _thumbs[project.id] = null;
    notifyListeners();
    markDirty(project, immediate: true);
    return project;
  }

  void rename(String id, String name) {
    final project = _projects[id];
    final clean = name.trim();
    if (project == null || clean.isEmpty || clean == project.name) return;
    project.name = clean;
    notifyListeners();
    markDirty(project, immediate: true);
  }

  void setCategory(String id, String category) {
    final project = _projects[id];
    if (project == null || project.category == category) return;
    project.category = category;
    notifyListeners();
    markDirty(project, immediate: true);
  }

  void toggleFavorite(String id) {
    final project = _projects[id];
    if (project == null) return;
    project.favorite = !project.favorite;
    notifyListeners();
    markDirty(project, immediate: true);
  }

  SpriteProject? duplicate(String id) {
    final source = _projects[id];
    if (source == null) return null;
    final copy = source.duplicate(newName: '${source.name} copy');
    _projects[copy.id] = copy;
    _thumbs[copy.id] = _thumbs[id];
    notifyListeners();
    markDirty(copy, immediate: true);
    return copy;
  }

  Future<void> delete(String id) async {
    _timers.remove(id)?.cancel();
    _pending.remove(id);
    _projects.remove(id);
    _thumbs.remove(id);
    if (!_disposed) notifyListeners();
    try {
      await _storage.delete(id);
    } catch (_) {}
  }

  /// Queues a background save. [immediate] flushes right away (metadata edits
  /// and leaving the editor); otherwise the write is debounced by 700 ms.
  void markDirty(SpriteProject project, {bool immediate = false}) {
    if (_disposed) return;
    project.updatedAt = DateTime.now();
    _pending.add(project.id);
    _timers.remove(project.id)?.cancel();
    if (immediate) {
      _flush(project.id);
    } else {
      _timers[project.id] = Timer(
        const Duration(milliseconds: 700),
        () => _flush(project.id),
      );
    }
  }

  void _flush(String id) {
    _timers.remove(id)?.cancel();
    if (!_pending.remove(id)) return;
    final previous = _queues[id] ?? Future<void>.value();
    final next = previous.catchError((Object _) {}).then((_) async {
      final project = _projects[id];
      if (project == null) return;
      try {
        final thumb = Exporter.thumbnailPng(project);
        _thumbs[id] = thumb;
        await _storage.save(project, thumb);
      } catch (_) {}
    });
    _queues[id] = next;
    next.whenComplete(() {
      if (identical(_queues[id], next)) _queues.remove(id);
    });
    next.then((_) {
      if (!_disposed) notifyListeners();
    });
  }

  Future<void> flushAll() async {
    for (final id in _timers.keys.toList(growable: false)) {
      _flush(id);
    }
    final queues = _queues.values.toList(growable: false);
    for (final queue in queues) {
      try {
        await queue;
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    super.dispose();
  }
}
