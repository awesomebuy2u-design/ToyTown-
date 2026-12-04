import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/playroom.dart';

void main() {
  final ball = find.byKey(const ValueKey('playroom-floor-ball'));
  final train = find.byKey(const ValueKey('playroom-floor-train'));
  final chest = find.byKey(const ValueKey('playroom-chest'));
  final floor = find.byKey(const ValueKey('playroom-floor'));

  testWidgets(
    'multiple floor toys can be dragged, tap-moved, saved and stored',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.binding.setSurfaceSize(const Size(360, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const screen = MaterialApp(home: PlayroomScreen(pet: Icon(Icons.pets)));

      Future<void> reopen() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await tester.pumpWidget(screen);
        await tester.pumpAndSettle();
      }

      await reopen();
      await tester.tap(find.text('Грати'));
      await tester.pumpAndSettle();
      await tester.tap(chest);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'М’яч'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Потяг'));
      await tester.pumpAndSettle();
      expect(ball, findsOneWidget);
      expect(train, findsOneWidget);
      final start = tester.getCenter(ball);
      await tester.drag(ball, const Offset(-32, 20));
      await tester.pumpAndSettle();
      final dragged = tester.getCenter(ball);
      expect(dragged.dx, lessThan(start.dx - 15));

      await tester.tap(find.text('Облаштувати'));
      await tester.pumpAndSettle();
      await tester.tap(train);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(floor);
      final tapPoint =
          bounds.topLeft + Offset(bounds.width * .87, bounds.height * .74);
      await tester.tapAt(tapPoint);
      await tester.pumpAndSettle();
      expect((tester.getCenter(train) - tapPoint).distance, lessThan(1));

      await reopen();
      expect(tester.getCenter(ball), dragged);
      expect((tester.getCenter(train) - tapPoint).distance, lessThan(1));
      await tester.tap(ball);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Прибрати в скриню'));
      await tester.pumpAndSettle();
      expect(ball, findsNothing);
      expect(train, findsOneWidget);
      await reopen();
      expect(ball, findsNothing);
      expect(train, findsOneWidget);
    },
  );

  testWidgets('older single-toy saves still load and play with the pet', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'toytown.playroom.v1': '{"toy":"train"}',
    });
    var played = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: PlayroomScreen(
          pet: const Icon(Icons.pets),
          onPlayWithToy: () => played++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(train, findsOneWidget);
    expect(ball, findsNothing);
    expect(find.byKey(const ValueKey('playroom-carpet-toy')), findsOneWidget);
    await tester.tap(find.text('Грати'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Підкотити до улюбленця'));
    await tester.pumpAndSettle();
    expect(played, 1);
  });
}
