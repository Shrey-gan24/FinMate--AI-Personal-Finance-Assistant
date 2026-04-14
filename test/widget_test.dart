import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/main.dart';

void main() {
  testWidgets('App renders without error', (WidgetTester tester) async {
    await tester.pumpWidget(const FinMateApp());
    expect(find.byType(FinMateApp), findsOneWidget);
  });
}
