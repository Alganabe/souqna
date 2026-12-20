import 'package:flutter_test/flutter_test.dart';
import 'package:souqna/main.dart';
void main() {
  testWidgets('home shows listings', (tester) async {
    await tester.pumpWidget(const SouqnaApp());
    expect(find.text('سوقنا'), findsWidgets);
    expect(find.text('آيفون 13 بحالة ممتازة'), findsOneWidget);
  });
}
