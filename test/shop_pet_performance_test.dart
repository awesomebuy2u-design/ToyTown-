import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/shop_pet_performance.dart';

const _portrait = ValueKey('test-portrait');
const _reaction = ValueKey('shop-pet-reaction');

Widget _view(int cue, ShopPetMood mood, {bool reduced = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Center(
      child: SizedBox(
        width: 80,
        height: 80,
        child: ShopPetPerformance(
          mood: mood,
          cue: cue,
          child: const ColoredBox(key: _portrait, color: Colors.orange),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('reactions are finite, move the portrait and retrigger',
      (tester) async {
    await tester.pumpWidget(_view(0, ShopPetMood.curious));
    final portrait = find.byKey(_portrait);
    final reaction = find.byKey(_reaction);
    final initialY = tester.getCenter(portrait).dy;
    expect(reaction, findsNothing);

    await tester.pumpWidget(_view(1, ShopPetMood.excited));
    await tester.pump(const Duration(milliseconds: 405));
    expect(reaction, findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
    expect(tester.getCenter(portrait).dy, lessThan(initialY));
    await tester.pumpAndSettle();
    expect(reaction, findsNothing);
    expect(tester.getCenter(portrait).dy, initialY);

    await tester.pumpWidget(_view(2, ShopPetMood.excited));
    await tester.pump(const Duration(milliseconds: 300));
    expect(reaction, findsOneWidget);
    await tester.pumpAndSettle();
    expect(reaction, findsNothing);
  });

  testWidgets('reduced motion keeps the original portrait still',
      (tester) async {
    await tester.pumpWidget(_view(0, ShopPetMood.curious, reduced: true));
    final initial = tester.getRect(find.byKey(_portrait));
    await tester.pumpWidget(_view(1, ShopPetMood.proud, reduced: true));
    await tester.pump(const Duration(milliseconds: 260));
    expect(tester.getRect(find.byKey(_portrait)), initial);
    expect(find.byKey(_reaction), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
