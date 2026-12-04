import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/dimensional_toy.dart';
import 'package:toytown/toy_sort_game.dart';

void main() {
  testWidgets('toy motion settles and respects reduced-motion preferences', (
    tester,
  ) async {
    Widget screen({required bool reduced}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Scaffold(
          body: Center(
            child: SizedBox.square(
              dimension: 80,
              child: DimensionalToy(
                icon: Icons.sports_baseball_rounded,
                color: Colors.orange,
                animated: true,
                label: 'М’яч',
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(screen(reduced: false));
    final toy = find.byType(DimensionalToy);
    expect(
      find.descendant(of: toy, matching: find.byType(Transform)),
      findsNWidgets(2),
    );
    expect(find.bySemanticsLabel('М’яч'), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.pumpWidget(screen(reduced: true));
    expect(
      find.descendant(of: toy, matching: find.byType(Transform)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('sort game keeps the toy labels and basket controls', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ToySortGame()));
    await tester.pumpAndSettle();

    expect(find.byType(DimensionalToy), findsOneWidget);
    expect(find.byKey(const ValueKey('sort-current-toy')), findsOneWidget);
    for (final category in ['animals', 'vehicles', 'music']) {
      expect(find.byKey(ValueKey('sort-$category')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
