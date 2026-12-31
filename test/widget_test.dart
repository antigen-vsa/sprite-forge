import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sprite_forge/editor_screen.dart';
import 'package:sprite_forge/main.dart';
import 'package:sprite_forge/services/storage_base.dart';
import 'package:sprite_forge/widgets/canvas_view.dart';

void main() {
  testWidgets('home screen shows brand, search and quick start', (tester) async {
    final storage = MemoryProjectStorage();
    await tester.pumpWidget(SpriteForgeApp(storage: storage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Sprite Forge'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('32 × 32'), findsOneWidget);
    expect(find.text('Your canvas is waiting'), findsOneWidget);
    expect(find.text('New sprite'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('creates a sprite, draws, undoes and returns home', (tester) async {
    final storage = MemoryProjectStorage();
    await tester.pumpWidget(SpriteForgeApp(storage: storage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('32 × 32'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(EditorScreen), findsOneWidget);
    expect(find.byType(CanvasView), findsOneWidget);

    final canvas = find.byType(CanvasView);
    await tester.timedDragFrom(
      tester.getCenter(canvas),
      const Offset(30, 0),
      const Duration(milliseconds: 150),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    var stored = await storage.loadAll();
    expect(stored, hasLength(1));
    var project = stored.single.project;
    expect(project.cels.values.any((b) => b.any((v) => v != 0)), isTrue);
    expect(storage.saveCount, greaterThanOrEqualTo(2));

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    stored = await storage.loadAll();
    project = stored.single.project;
    expect(project.cels.values.every((b) => b.every((v) => v == 0)), isTrue);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(EditorScreen), findsNothing);
    expect(find.text('Untitled'), findsOneWidget);
    expect(find.text('Your canvas is waiting'), findsNothing);
    expect(find.text('1 sprite in your library'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('project menu can duplicate and delete a sprite', (tester) async {
    final storage = MemoryProjectStorage();
    await tester.pumpWidget(SpriteForgeApp(storage: storage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('16 × 16'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(EditorScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EditorScreen), findsNothing);

    await tester.tap(find.byTooltip('Sprite actions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Duplicate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Untitled copy'), findsOneWidget);
    expect(find.text('2 sprites in your library'), findsOneWidget);

    await tester.tap(find.byTooltip('Sprite actions').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Delete sprite?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('1 sprite in your library'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
