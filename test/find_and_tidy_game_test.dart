import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/find_and_tidy_game.dart';

void main() {
  testWidgets('find-and-tidy room sorts every toy and completes once', (tester) async {
    var completed = 0;
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: FindAndTidyGame(onFinish: () => completed++)));

    expect(find.text('Знайдено й розкладено: 0 із 9'), findsOneWidget);
    final firstToy = find.byKey(const ValueKey('tidy-toy-0'));
    await tester.ensureVisible(firstToy);
    await tester.tap(firstToy);
    await tester.pumpAndSettle();
    final plush = find.byKey(const ValueKey('tidy-home-plush'));
    await tester.ensureVisible(plush);
    await tester.tap(plush);
    await tester.pumpAndSettle();
    expect(find.text('Знайдено й розкладено: 1 із 9'), findsOneWidget);

    final secondToy = find.byKey(const ValueKey('tidy-toy-1'));
    await tester.ensureVisible(secondToy);
    await tester.tap(secondToy);
    await tester.pumpAndSettle();
    final vehicles = find.byKey(const ValueKey('tidy-home-vehicles'));
    await tester.ensureVisible(vehicles);
    await tester.tap(vehicles);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tidy-room-hint')), findsOneWidget);
    expect(find.text('Знайдено й розкладено: 1 із 9'), findsOneWidget);

    const groups = <String, List<int>>{
      'plush': [1, 2],
      'vehicles': [3, 4, 5],
      'creative': [6, 7, 8],
    };
    for (final entry in groups.entries) {
      for (final index in entry.value) {
        final toy = find.byKey(ValueKey('tidy-toy-$index'));
        await tester.ensureVisible(toy);
        await tester.tap(toy);
        await tester.pumpAndSettle();
        final basket = find.byKey(ValueKey('tidy-home-${entry.key}'));
        await tester.ensureVisible(basket);
        await tester.tap(basket);
        await tester.pumpAndSettle();
      }
    }
    expect(find.text('Знайдено й розкладено: 9 із 9'), findsOneWidget);
    final finish = find.byKey(const ValueKey('tidy-room-finish'));
    await tester.ensureVisible(finish);
    expect(finish, findsOneWidget);
    expect(completed, 1);
    expect(tester.takeException(), isNull);
  });
}
