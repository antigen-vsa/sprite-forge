import 'package:flutter_test/flutter_test.dart';

import 'package:app/main.dart';

void main() {
  testWidgets('renders the starter home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    expect(find.text('{{APP_NAME}}'), findsWidgets);
  });
}
