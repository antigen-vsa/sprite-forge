// Performance harness — replace/extend with a trace of the real app's hottest screen.
// Run on a device or emulator in profile mode:
//   flutter drive --profile --no-dds --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart
// Results: build/scrolling_timeline.timeline_summary.json (plus the full trace).
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('scroll profiling (ListView.builder, 2000 items)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            itemCount: 2000,
            itemExtent: 56,
            itemBuilder: (context, i) => ListTile(
              title: Text('Item $i'),
              subtitle: const Text('perf harness — swap for the real screen'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await binding.traceAction(() async {
      final list = find.byType(Scrollable);
      for (var i = 0; i < 12; i++) {
        await tester.fling(list, const Offset(0, -800), 2500);
        await tester.pumpAndSettle();
      }
    }, reportKey: 'scrolling_timeline');
  });
}
