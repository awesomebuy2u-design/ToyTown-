import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/find_and_tidy_game.dart';
import 'package:toytown/town_quests.dart';

void main() {
  test('tidy quest describes the actual nine-toy sorting activity', () {
    expect(TownQuest.tidy.task, contains('9 речей'));
    expect(TownQuest.tidy.task, contains('три правильні кошики'));
    expect(TownQuest.tidy.cassette, 'Касета «Майстер затишку»');
  });

  testWidgets('find-and-tidy room sorts all nine toys and completes once', (tester) async {
    var completed = 0;
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: FindAndTidyGame(onFinish: () => completed++),
    ));

    expect(find.text('Знайдено й розкладено: 0 із 9'), findsOneWidget);
    const homes = <int, String>{
      0: 'plush',
      1: 'plush',
      2: 'plush',
      3: 'vehicles',
      4: 'vehicles',
      5: 'vehicles',
      6: 'creative',
      7: 'creative',
      8: 'creative',
    };

    for (var index = 0; index < 9; index++) {
      final toy = find.byKey(ValueKey('tidy-toy-$index'));
      await tester.ensureVisible(toy);
      await tester.tap(toy);
      await tester.pumpAndSettle();

      final basket = find.byKey(ValueKey('tidy-home-${homes[index]}'));
      await tester.ensureVisible(basket);
      await tester.tap(basket);
      await tester.pumpAndSettle();

      expect(
        find.text('Знайдено й розкладено: ${index + 1} із 9'),
        findsOneWidget,
        reason: 'Toy $index should be placed in its matching basket.',
      );
    }

    expect(completed, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -1400));
    await tester.pumpAndSettle();
    final finish = find.byKey(const ValueKey('tidy-room-finish'));
    expect(finish, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wrong basket gives a hint without increasing progress', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: FindAndTidyGame()));

    final toy = find.byKey(const ValueKey('tidy-toy-0'));
    await tester.ensureVisible(toy);
    await tester.tap(toy);
    await tester.pumpAndSettle();

    final wrongBasket = find.byKey(const ValueKey('tidy-home-vehicles'));
    await tester.ensureVisible(wrongBasket);
    await tester.tap(wrongBasket);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('tidy-room-hint')), findsOneWidget);
    expect(find.text('Знайдено й розкладено: 0 із 9'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
