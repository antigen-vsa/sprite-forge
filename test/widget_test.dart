import 'package:flutter_test/flutter_test.dart';

import 'package:sprite_forge/main.dart';

void main() {
  testWidgets('renders the starter home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    expect(find.text('Sprite Forge'), findsWidgets);
  });
}
