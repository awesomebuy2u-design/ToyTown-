import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart';
import 'package:toytown/toytown_world.dart';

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
  testWidgets('home search shows the swap choice and keeps the search query',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final listings = [
      Listing.fromMap({
        'id': 'swap-train',
        'title': 'Потяг для обміну',
        'city': 'Київ',
        'deal_type': 'exchange',
      }),
      Listing.fromMap({
        'id': 'sale-train',
        'title': 'Потяг на продаж',
        'city': 'Київ',
        'deal_type': 'sale',
        'price': 200,
      }),
      Listing.fromMap({
        'id': 'other-swap',
        'title': 'Лялька',
        'city': 'Львів',
        'deal_type': 'exchange',
      }),
    ];
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: const TextScaler.linear(1.35),
        ),
        child: child!,
      ),
      home: Builder(
          builder: (context) => ToyTownWorld(
                openParent: () {},
                openListings: () =>
                    Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Знайти іграшку')),
                    body: CatalogScreen(
                        readOnly: true, loadListings: () async => listings),
                  ),
                )),
              )),
    ));
    await tester.pumpAndSettle();
    final homeSearch = find.byKey(const ValueKey('home-search'));
    await tester.tap(homeSearch);
    await tester.pumpAndSettle();
    final swap = find.byKey(const ValueKey('catalog-deal-swap'));
    expect(swap.hitTestable(), findsOneWidget);
    final search = find.byType(TextField);
    await tester.enterText(search, 'київ потяг');
    await tester.pumpAndSettle();
    await tester.tap(swap);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(swap).selected, isTrue);
    expect(tester.widget<TextField>(search).controller!.text, 'київ потяг');

    final result = find.byKey(const ValueKey('swap-train'));
    await tester.scrollUntilVisible(result, 120,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(result);
    await tester.pumpAndSettle();
    expect(result.hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('sale-train')), findsNothing);
    expect(find.byKey(const ValueKey('other-swap')), findsNothing);
    final details = find.descendant(
        of: result, matching: find.text('Переглянути оголошення'));
    await tester.ensureVisible(details);
    await tester.pumpAndSettle();
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.byType(ListingDetails), findsOneWidget);
    expect(
        tester.widget<ListingDetails>(find.byType(ListingDetails)).canContact,
        isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(result, findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(homeSearch.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
