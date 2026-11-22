import 'package:flutter_test/flutter_test.dart';
import 'package:velocimetro/main.dart';

void main() {
  testWidgets('Muestra el velocímetro', (tester) async {
    await tester.pumpWidget(const VelocimetroApp());
    expect(find.text('VELOCÍMETRO GPS'), findsOneWidget);
    expect(find.text('km/h'.toUpperCase()), findsOneWidget);
  });
}
