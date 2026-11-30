import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart';

void main() {
  testWidgets('fair combines search terms, sorts sales and resets all filters',
      (tester) async {
    final listings = [
      Listing.fromMap({
        'id': 'a',
        'title': 'М’який ведмідь',
        'city': 'Полтава',
        'deal_type': 'sale',
        'price': 400
      }),
      Listing.fromMap(
          {'id': 'b', 'title': 'Потяг', 'city': 'Київ', 'deal_type': 'gift'}),
      Listing.fromMap({
        'id': 'c',
        'title': 'М’який заєць',
        'city': 'Полтава',
        'deal_type': 'sale',
        'price': 120
      }),
    ];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CatalogScreen(
      readOnly: true,
      loadListings: () async => listings,
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Знайдено: 3'), findsOneWidget);

    await tester.enterText(find.byType(TextField), "полтава   м'який");
    await tester.pumpAndSettle();
    expect(find.text('Знайдено: 2'), findsOneWidget);
    expect(find.text('Потяг'), findsNothing);

    await tester.tap(find.byTooltip('Сортування оголошень'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Спочатку дешевші'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('М’який заєць')).dy,
        lessThan(tester.getTopLeft(find.text('М’який ведмідь')).dy));

    await tester.tap(find.text('Скинути'));
    await tester.pumpAndSettle();
    expect(find.text('Знайдено: 3'), findsOneWidget);
    expect(tester.getTopLeft(find.text('М’який ведмідь')).dy,
        lessThan(tester.getTopLeft(find.text('М’який заєць')).dy));
  });

  testWidgets('exchange search hands the selected listing to the adult', (tester) async {
    final exchange = Listing.fromMap({
      'id': 'exchange',
      'title': 'Іграшковий потяг',
      'deal_type': 'exchange',
    });
    final gift = Listing.fromMap({
      'id': 'gift',
      'title': 'Кубики',
      'deal_type': 'gift',
    });
    Listing? selection;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CatalogScreen(
          readOnly: true,
          exchangeOnly: true,
          loadListings: () async => [exchange, gift],
          onGuardianContact: (_, item) => selection = item,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Знайдено: 1'), findsOneWidget);
    expect(find.text('Кубики'), findsNothing);
    await tester.tap(find.text('Переглянути оголошення'));
    await tester.pumpAndSettle();
    expect(find.text('Написати родині'), findsNothing);
    await tester.tap(find.text('Покликати дорослого'));
    expect(selection, same(exchange));
  });

  testWidgets('failed catalog load can be retried', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CatalogScreen(
      readOnly: true,
      loadListings: () async {
        if (++attempts == 1) throw StateError('offline');
        return [];
      },
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Спробувати ще раз'));
    await tester.pumpAndSettle();
    expect(find.text('Знайдено: 0'), findsOneWidget);
    expect(attempts, 2);
  });
}
