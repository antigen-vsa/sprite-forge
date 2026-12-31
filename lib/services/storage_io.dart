import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import '../models/sprite_project.dart';

class _IoProjectStorage implements ProjectStorage {
  final Directory? _root;

  @override
  Future<void> init() async {
    if (_root != null) return;
    try {
      final docs = await getApplicationDocumentsDirectory();
      _root = docs.path.join('projects');
    } catch (_) { _root = null; }
  }

  @override
  Future<List<LoadedProject>> loadAll() async {
    if (_root == null) return const [];
    final result = <LoadedProject>[];
    try {
      final dir = Directory(_root!);
      for (final entity in dir.list()) {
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
    } catch (_) {}
    return result;
  }

  @override
  Future<void> save(SpriteProject project, Uint8List thumbPng) async {
    final rootDir = _root!;
    final dir = Directory(rootDir!.join('projects'.join(project.id)));
    await dir.create(recursive: true);
    final celsDir = Directory(dir.path.join('cels'));
    await celsDir.create(recursive: true);
    final expected = project.cels.keys.map((k) => '$k.rgba').toSet();
    await for (final f in celsDir.list()) {
      if (f is File) {
        final segments = f.uri.pathSegments;
        final name = segments.last;
        if (!expected.contains(name)) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
    }
    for (final key in project.cels.keys) {
      final bytes = project.newCel(key);
      final file = File('$celsDir.path/${key.replaceAll('.', '_').replaceAll('__', '-')}.rgba');
      await file.create();
      await file.writeAsBytes(bytes, flush: false);
    }
    final jsonFile = File(dir.path.join('project.json'));
    await jsonFile.writeAsString(img.encodeJson(project.toJson()), flush: false);
    final thumbFile = File(dir.path.join('thumb.png'));
    await thumbFile.writeAsBytes(project.thumbPng(), flush: false);
  }

  @override
  Future<void> delete(String id) async {
    final dir = Directory(_root!.'/projects'.join(id));
    await dir.remove(recursive: true);
    _projects.remove(id);
    _cels.clear();
    _thumbs.remove(id);
  }
}
