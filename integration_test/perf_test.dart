import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sprite_forge/engine/exporter.dart';
import 'package:sprite_forge/main.dart';
import 'package:sprite_forge/models/sprite_project.dart';
import 'package:sprite_forge/services/storage_base.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('library grid scroll profiling', (tester) async {
    final storage = MemoryProjectStorage();
    await storage.init();
    const palette = <int>[0xFFFF5C8A, 0xFFD42A5C, 0xFFFFFFFF, 0xFF1A1A22];
    for (var i = 0; i < 60; i++) {
      final project = SpriteProject.create(
        name: 'Sprite ${i + 1}',
        width: 32,
        height: 32,
        category: SpriteCategory.all[i % SpriteCategory.all.length],
        palette: palette,
      );
      final cel = project.ensureCel(
        project.layers.first.id,
        project.frameIds.first,
      );
      for (var k = 0; k < 28; k++) {
        final x = (k * 5 + i) % project.width;
        final y = (k * 7 + i * 3) % project.height;
        final o = (y * project.width + x) * 4;
        cel[o] = (i * 37) & 0xFF;
        cel[o + 1] = (k * 31) & 0xFF;
        cel[o + 2] = 200;
        cel[o + 3] = 255;
      }
      await storage.save(project, Exporter.thumbnailPng(project));
    }

    await tester.pumpWidget(SpriteForgeApp(storage: storage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    await binding.traceAction(() async {
      final grid = find.byType(CustomScrollView);
      for (var i = 0; i < 10; i++) {
        await tester.fling(grid, const Offset(0, -720), 2600);
        await tester.pump(const Duration(milliseconds: 250));
      }
      await tester.pump(const Duration(milliseconds: 600));
    }, reportKey: 'scrolling_timeline');
  });
}
