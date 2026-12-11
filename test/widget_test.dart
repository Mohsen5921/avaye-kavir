import 'package:flutter_test/flutter_test.dart';
import 'package:avaye_kavir/main.dart';

void main() {
  testWidgets('Avaye Kavir app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const AvayeKavirApp());
    await tester.pump();
    expect(find.text('مراسمات آوای کویر'), findsOneWidget);
  });
}
