import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../models/sprite_project.dart';
import 'storage_base.dart';

/// File-backed storage: `<documents>/projects/<id>/project.json`,
/// `cels/<layer>__<frame>.rgba` and `thumb.png`.
class IoProjectStorage implements ProjectStorage {
  Directory? _root;

  @override
  Future<void> init() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}${Platform.pathSeparator}projects');
      await dir.create(recursive: true);
      _root = dir;
    } catch (_) {
      _root = null;
    }
  }

  @override
  Future<List<LoadedProject>> loadAll() async {
    final root = _root;
    final result = <LoadedProject>[];
    if (root == null || !await root.exists()) return result;
    final sep = Platform.pathSeparator;
    try {
      await for (final entity in root.list(followLinks: false)) {
        if (entity is! Directory) continue;
        try {
          final jsonFile = File('${entity.path}${sep}project.json');
          if (!await jsonFile.exists()) continue;
          final decoded = jsonDecode(await jsonFile.readAsString());
          if (decoded is! Map) continue;
          final data = Map<String, dynamic>.from(decoded);
          final cels = <String, Uint8List>{};
          final celsDir = Directory('${entity.path}${sep}cels');
          if (await celsDir.exists()) {
            await for (final f in celsDir.list(followLinks: false)) {
              if (f is! File || !f.path.endsWith('.rgba')) continue;
              final base = f.path.split(sep).last;
              cels[base.substring(0, base.length - 5)] = await f.readAsBytes();
            }
          }
          final project = SpriteProject.fromJson(data, cels);
          if (project == null) continue;
          Uint8List? thumb;
          final thumbFile = File('${entity.path}${sep}thumb.png');
          if (await thumbFile.exists()) {
            thumb = await thumbFile.readAsBytes();
          }
          result.add(LoadedProject(project, thumb));
        } catch (_) {
          continue;
        }
      }
    } catch (_) {
      return result;
    }
    return result;
  }

  @override
  Future<void> save(SpriteProject project, Uint8List? thumbPng) async {
    final root = _root;
    if (root == null) return;
    final sep = Platform.pathSeparator;
    final dir = Directory('${root.path}$sep${project.id}');
    final celsDir = Directory('${dir.path}${sep}cels');
    await celsDir.create(recursive: true);
    final keep = project.cels.keys.map((k) => '$k.rgba').toSet();
    await for (final f in celsDir.list(followLinks: false)) {
      if (f is File && !keep.contains(f.path.split(sep).last)) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
    for (final entry in project.cels.entries) {
      await File('${celsDir.path}$sep${entry.key}.rgba')
          .writeAsBytes(entry.value, flush: false);
    }
    final jsonFile = File('${dir.path}${sep}project.json');
    final tmp = File('${dir.path}${sep}project.json.tmp');
    await tmp.writeAsString(jsonEncode(project.toJson()), flush: false);
    await tmp.rename(jsonFile.path);
    if (thumbPng != null) {
      await File('${dir.path}${sep}thumb.png')
          .writeAsBytes(thumbPng, flush: false);
    }
  }

  @override
  Future<void> delete(String id) async {
    final root = _root;
    if (root == null) return;
    final dir = Directory('${root.path}${Platform.pathSeparator}$id');
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

ProjectStorage createProjectStorage() => IoProjectStorage();
