import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avaye_kavir/main.dart';

void main() {
  testWidgets('Avaye Kavir app configures its root widget', (WidgetTester tester) async {
    await tester.pumpWidget(const AvayeKavirApp());

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'مراسمات آوای کویر');
    expect(find.byType(Directionality), findsWidgets);
  });
}
