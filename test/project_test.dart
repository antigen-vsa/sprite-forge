import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sprite_forge/engine/exporter.dart';
import 'package:sprite_forge/engine/pixel_ops.dart';
import 'package:sprite_forge/models/sprite_project.dart';

void main() {
  group('SpriteProject', () {
    test('create sets up one layer, one frame and a blank cel', () {
      final project = SpriteProject.create(name: 'Hero', width: 8, height: 8);
      expect(project.name, 'Hero');
      expect(project.layers, hasLength(1));
      expect(project.frameIds, hasLength(1));
      expect(project.cels, hasLength(1));
      expect(project.celBytes, 8 * 8 * 4);
      final cel = project.ensureCel(project.layers.first.id, project.frameIds.first);
      expect(cel.every((b) => b == 0), isTrue);
      expect(
        identical(cel, project.ensureCel(project.layers.first.id, project.frameIds.first)),
        isTrue,
      );
    });

    test('clamps canvas size to the supported range', () {
      final small = SpriteProject.create(name: 'S', width: 0, height: -4);
      expect(small.width, SpriteProject.minCanvas);
      expect(small.height, SpriteProject.minCanvas);
      final big = SpriteProject.create(name: 'B', width: 9000, height: 999);
      expect(big.width, SpriteProject.maxCanvas);
      expect(big.height, SpriteProject.maxCanvas);
    });

    test('compositeFrame stacks visible layers only', () {
      final project = SpriteProject.create(name: 'Stack', width: 4, height: 4);
      final bottom = project.layers.first;
      final bottomCel = project.ensureCel(bottom.id, project.frameIds.first);
      drawRect(bottomCel, 4, 4, 0, 0, 3, 3, 0xFFFF0000, filled: true);

      final top = SpriteLayer(id: SpriteProject.newId('l'), name: 'Top');
      project.layers.add(top);
      final topCel = project.ensureCel(top.id, project.frameIds.first);
      writePixelExact(topCel, 0, 0xFF0000FF);

      final composite = project.compositeFrame(0);
      expect(composite[0], 0);
      expect(composite[1], 0);
      expect(composite[2], 255);
      expect(composite[4], 255);
      expect(composite[6], 0);

      top.visible = false;
      final hidden = project.compositeFrame(0);
      expect(hidden[2], 0);
      expect(hidden[4], 255);
    });

    test('duplicate produces an independent copy with new ids', () {
      final project = SpriteProject.create(name: 'Orig', width: 4, height: 4);
      final cel = project.ensureCel(project.layers.first.id, project.frameIds.first);
      writePixelExact(cel, 0, 0xFF00FF00);
      final copy = project.duplicate(newName: 'Orig copy');
      expect(copy.id, isNot(project.id));
      expect(copy.name, 'Orig copy');
      expect(copy.layers.first.id, isNot(project.layers.first.id));
      expect(copy.frameIds.first, isNot(project.frameIds.first));
      final copyCel = copy.ensureCel(copy.layers.first.id, copy.frameIds.first);
      expect(copyCel[1], 255);
      copyCel[1] = 0;
      expect(cel[1], 255);
    });

    test('json round trip keeps metadata, palette and pixels', () {
      final project = SpriteProject.create(
        name: 'Round',
        width: 4,
        height: 4,
        category: 'character',
        palette: [0xFFD42A5C, 0x80112233],
      )..fps = 12;
      writePixelExact(
        project.ensureCel(project.layers.first.id, project.frameIds.first),
        5,
        0xFFAABBCC,
      );
      final cels = <String, Uint8List>{
        for (final entry in project.cels.entries)
          entry.key: Uint8List.fromList(entry.value),
      };
      final restored = SpriteProject.fromJson(project.toJson(), cels);
      expect(restored, isNotNull);
      expect(restored!.id, project.id);
      expect(restored.name, 'Round');
      expect(restored.category, 'character');
      expect(restored.fps, 12);
      expect(restored.palette, [0xFFD42A5C, 0x80112233]);
      expect(restored.layers.single.id, project.layers.single.id);
      final cel = restored.cels.values.single;
      expect(cel.sublist(20, 24), [0xAA, 0xBB, 0xCC, 0xFF]);
    });

    test('fromJson drops cels with the wrong size', () {
      final project = SpriteProject.create(name: 'Bad', width: 4, height: 4);
      final restored = SpriteProject.fromJson(project.toJson(), {
        '${project.layers.first.id}__${project.frameIds.first}': Uint8List(3),
      });
      expect(restored, isNotNull);
      expect(restored!.cels, isEmpty);
    });

    test('fps is clamped when restoring', () {
      final project = SpriteProject.create(name: 'Fast', width: 2, height: 2)
        ..fps = 60;
      final restored =
          SpriteProject.fromJson(project.toJson(), <String, Uint8List>{});
      expect(restored!.fps, 24);
    });

    test('parsePaletteColor handles short and long hex', () {
      expect(SpriteProject.parsePaletteColor('#D42A5C'), 0xFFD42A5C);
      expect(SpriteProject.parsePaletteColor('#80FF0000'), 0x80FF0000);
      expect(SpriteProject.parsePaletteColor('zzz'), isNull);
    });

    test('category labels', () {
      expect(SpriteCategory.label('character'), 'Character');
      expect(SpriteCategory.label('fx'), 'FX');
      expect(SpriteCategory.label('unknown'), 'Other');
      expect(SpriteCategory.all, contains('tile'));
    });
  });

  group('Exporter', () {
    test('slugify produces safe file stems', () {
      expect(Exporter.slugify('My Cool Sprite!'), 'my-cool-sprite');
      expect(Exporter.slugify('  '), 'sprite');
      expect(Exporter.slugify('___'), 'sprite');
      expect(Exporter.slugify('Hero 01'), 'hero-01');
      expect(Exporter.slugify('a' * 80).length, 60);
    });

    test('framePng encodes a valid PNG', () {
      final project = SpriteProject.create(name: 'Png', width: 6, height: 4);
      final bytes = Exporter.framePng(project, 0);
      expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      final decoded = img.decodePng(bytes);
      expect(decoded, isNotNull);
      expect(decoded!.width, 6);
      expect(decoded.height, 4);
    });

    test('spritesheet lays frames out in a row and writes metadata', () {
      final project = SpriteProject.create(name: 'Sheet', width: 4, height: 4);
      project.addFrameForTest();
      project.addFrameForTest();
      final result = Exporter.spritesheet(project);
      final decoded = img.decodePng(result.png);
      expect(decoded!.width, 12);
      expect(decoded.height, 4);
      final meta = jsonDecode(result.metadata) as Map<String, dynamic>;
      expect((meta['frames'] as List), hasLength(3));
      final info = meta['meta'] as Map<String, dynamic>;
      expect(info['columns'], 3);
      expect(info['rows'], 1);
      expect(info['frameCount'], 3);
      expect(info['image'], 'sheet_sheet.png');
    });
  });
}

extension on SpriteProject {
  void addFrameForTest() {
    final id = SpriteProject.newId('f');
    frameIds.add(id);
    for (final layer in layers) {
      cels[SpriteProject.celKey(layer.id, id)] = Uint8List(celBytes);
    }
  }
}
