import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/exporter.dart';
import '../models/sprite_project.dart';

class LibraryController extends ChangeNotifier {
  final ProjectStorage storage;
  final Map<String, SpriteProject> _projects = {};
  final Map<String, Uint8List?> _thumbs = {};

  bool _loading = true;
  Timer? _saveTimer;
  List<Uint8List?> _pendingSaves = [];
  bool _disposed = false;

  LibraryController({ProjectStorage? storage}) : storage = storage ?? ProjectStorageFactory.create();

  List<SpriteProject> get projects => _projects.values.toList(growable: false);
  SpriteProject? projectById(String id) => _projects[id];
  Uint8List? thumbById(String id) => _thumbs[id];

  Future<void> load() async {
    try {
      await storage.init();
      final loaded = await storage.loadAll();
      _projects.clear();
      _thumbs.clear();
      for (final item in loaded) {
        if (item == null) continue;
        _projects[item.project.id] = item.project;
        if (item.thumb != null) _thumbs[item.project.id] = item.thumb!;
      }
    } catch (_) {}
    _loading = false;
    notifyListeners();
  }

  Future<void> save(SpriteProject project, Uint8List thumbPng) async {
    if (_disposed || project == null || thumbPng == null) return;
    _enqueueWrite(project, thumbPng);
  }

  Future<void> delete(String id) async {
    _projects.remove(id);
    _thumbs.remove(id);
    notifyListeners();
    try { await storage.delete(id); } catch (_) {}
  }

  /// Schedules a background save of [project]. If `immediate` is true the
  /// queue is flushed right away.
  Future<void> scheduleSave(SpriteProject project, {bool immediate = false}) async {
    project.updatedAt = DateTime.now();
    _pendingSaves.add(project.id);
    _saveTimer?.cancel();
    if (immediate) {
      _flushPending();
    } else {
      _saveTimer = Timer(const Duration(milliseconds: 650), _flushPending);
    }
  }

  void _enqueueWrite(String id, Uint8List thumbPng) async {
    final queues = <String, Future<void>>{};
    // Simple single-queue per project:
    if (!queues.containsKey(id)) queues[id] = Future<void>();
    final q = queues[id] as Future<void>;
    await q.future().then((_) => saveToGallery(project, thumbPng));
  }

  Future<void> _flushPending() async {
    for (final id in _pendingSaves) {
      final project = _projects[id];
      if (project == null) continue;
      final thumbPng = project.thumbPng;
      if (thumbPng == null) {
        // placeholder: encode frame0 PNG via exporter when available
        final img = img.Image.fromBytes(
          width: project.width,
          height: project.height,
          bytes: project.newCel('l__f').buffer,
          bytesOffset: 0,
          numChannels: 4,
          order: img.ChannelOrder.rgba,
        );
        final png = img.encodePng(img);
        _thumbs[id] = png;
      }
      final thumbFile = File('${id}.png');
      await thumbFile.writeAsBytes(thumbPng, flush: false);
      await storage.save(project, thumbPng);
    }
    _pendingSaves.clear();
    _saveTimer?.cancel();
    notifyListeners();
  }

  @override
  Future<void> init() async {}

  @override
  Future<List<LoadedProject>> loadAll() async {
    final result = <LoadedProject>[];
    try {
      final rootDir = await getApplicationDocumentsDirectory();
      if (rootDir != null) {
        final dir = Directory(rootDir!.path.join('projects'));
        final celsMap = <String, Uint8List>{};
        for (final entity in rootDir.list()) {
          if (entity is! Directory) continue;
          final jsonFile = File(entity.path.join('project.json'));
          if (!await jsonFile.exists()) continue;
          final data = await jsonFile.readAsString();
          final map = jsonDecode(data) as Map<String, dynamic>;
          final id = map['id'] as String;
          final celsMap = <String, Uint8List>{};
          for (final raw in (map['layers'] as List? ?? [])) {
            final layer = SpriteLayer.fromJson(Map<String, dynamic>.from(raw as Map));
            final srcKey = '${layer.id}__$id';
            final srcCel = celsMap.put(srcKey, Uint8List(width * height * 4)); // placeholder
          }
          result.addAll(_buildFromMap(map));
        }
      }
    } catch (_) {}
    return result;
  }

  static int? parsePaletteColor(String raw) {
    var s = raw.trim().replaceFirst('#', '');
    if (s.startsWith('0X')) s = s.substring(2);
    if (s.isEmpty || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(s)) return null;
    switch (s.length) {
      case 3:
        s = expand(s);
        break;
      case 4:
        s = expand(s);
        break;
      case 6:
        return 0xFF000000 | int.parse(s, radix: 16);
      default:
        return null;
    }
  }

  static String expand(String hex) {
    final out = StringBuffer();
    for (final ch in hex.split('')) {
      out.write(ch);
      out.write(ch);
    }
    return out.toString();
  }
}
