import 'package:flutter_test/flutter_test.dart';
import 'package:souqna/main.dart';

void main() {
  testWidgets('home shows listings', (tester) async {
    await tester.pumpWidget(const SouqnaApp());
    expect(find.text('سوقنا'), findsWidgets);
    expect(find.text('آيفون 13 بحالة ممتازة'), findsOneWidget);
  });

  test('banned words filter blocks porn/profanity/drugs', () {
    expect(containsBannedWord('صور إباحية للبيع'), isTrue);
    expect(containsBannedWord('محتوى اباحي'), isTrue);
    expect(containsBannedWord('porn videos'), isTrue);
    expect(containsBannedWord('Sex Spielzeug'), isTrue);
    expect(containsBannedWord('حشيش أصلي'), isTrue);
    expect(containsBannedWord('Hurensohn'), isTrue);
  });

  test('banned words filter allows normal listings', () {
    expect(containsBannedWord('آيفون 13 بحالة ممتازة'), isFalse);
    expect(containsBannedWord('كنبة ثلاثية رمادية نظيفة'), isFalse);
    expect(containsBannedWord('Sexy Kleid Größe M'), isFalse);
    expect(containsBannedWord('Essex Fahrrad'), isFalse);
  });
}
