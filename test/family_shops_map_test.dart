import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:toytown/family_shops.dart';
import 'package:toytown/family_shops_map.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart' show CatalogScreen;
import 'package:toytown/settlements.dart';

PublicFamilyShop shop(String id, {String city = 'Полтава'}) =>
    PublicFamilyShop.fromMap({
      'shop_id': id,
      'shop_name': 'Крамничка $id',
      'cities': [city],
      'listing_count': 1,
    });

class MapShops extends FamilyShopsRepository {
  Future<List<PublicFamilyShop>> Function(String, int) handler =
      (_, __) async => [];
  final calls = <(String, int)>[];
  final visits = <String>[];
  @override
  Future<List<PublicFamilyShop>> browse(String term, int offset) {
    calls.add((term, offset));
    return handler(term, offset);
  }

  @override
  Future<List<Listing>> listings(String id, int offset) async {
    visits.add(id);
    return [
      Listing.fromMap({'id': id, 'title': 'Іграшка $id'})
    ];
  }
}

Future<SettlementIndex> places() async => SettlementIndex.fromRows([
      [
        696643,
        49.58925,
        34.55367,
        0,
        ['Полтава']
      ],
      [
        703448,
        50.45466,
        30.5238,
        0,
        ['Київ']
      ],
    ]);

Widget screen(MapShops repo,
        {double scale = 1,
        bool withCatalog = false,
        String accountId = 'family-a'}) =>
    MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                disableAnimations: true, textScaler: TextScaler.linear(scale)),
            child: child!),
        home: Builder(
            builder: (context) => Scaffold(
                body: FamilyShopsMapScreen(
                    accountId: accountId,
                    openCityListings: withCatalog
                        ? (city) => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                  builder: (_) => Scaffold(
                                        body: CatalogScreen(
                                          readOnly: true,
                                          city: city,
                                          loadListings: () async => [
                                            Listing.fromMap({
                                              'id': 'A',
                                              'title': 'Конструктор',
                                              'city': 'м. Полтава'
                                            }),
                                            Listing.fromMap({
                                              'id': 'B',
                                              'title': 'Потяг',
                                              'city': 'Полтава'
                                            }),
                                            Listing.fromMap({
                                              'id': 'C',
                                              'title': 'Лялька',
                                              'city': 'Київ'
                                            }),
                                          ],
                                        ),
                                      )),
                            )
                        : null,
                    repository: repo,
                    loadSettlements: places,
                    showTiles: false,
                    listingBuilder: (item) => Text(item.title)))));

Future<void> show(WidgetTester tester, Finder finder,
    {bool reverse = false}) async {
  // The map consumes drag gestures. Move the outer list directly so these
  // navigation tests don't accidentally pan the map or the text field.
  final mapList = find.byKey(const ValueKey('map-shop-list'));
  final scrollable = mapList.evaluate().isEmpty
      ? find.byType(Scrollable).first
      : find.descendant(of: mapList, matching: find.byType(Scrollable)).first;
  for (var attempt = 0; finder.evaluate().isEmpty && attempt < 60; attempt++) {
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo((position.pixels + (reverse ? -450 : 450))
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble());
    await tester.pumpAndSettle();
  }
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
      'recent city survives reopening, is private to the account and can be cleared',
      (tester) async {
    final repo = MapShops();
    Future<void> reopen(String account) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen(repo, accountId: account));
      await tester.pumpAndSettle();
    }

    await reopen('family-a');
    final field = find.byKey(const ValueKey('map-search'));
    for (final query in ['Полтава', 'Київ', 'Крамничка A']) {
      await tester.enterText(field, query);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }

    await reopen('family-b');
    final poltava = find.byKey(const ValueKey('recent-city-Полтава'));
    final kyiv = find.byKey(const ValueKey('recent-city-Київ'));
    expect(poltava, findsNothing);
    expect(kyiv, findsNothing);
    await reopen('family-a');
    expect(kyiv, findsOneWidget);
    expect(find.byKey(const ValueKey('recent-city-Крамничка A')), findsNothing);
    await tester.tap(poltava);
    await tester.pumpAndSettle();
    expect(repo.calls.last, ('Полтава', 0));

    await tester.tap(find.byTooltip('Очистити пошук'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(poltava).dx, lessThan(tester.getTopLeft(kyiv).dx));
    await tester.tap(find.byTooltip('Очистити історію міст'));
    await tester.pumpAndSettle();
    await reopen('family-a');
    expect(find.text('Нещодавні міста'), findsNothing);
  });

  testWidgets(
      'map groups real shops, filters by city and opens that family shop',
      (tester) async {
    final repo = MapShops()
      ..handler =
          (_, __) async => [shop('A'), shop('B'), shop('C', city: 'Київ')];
    await tester.pumpWidget(screen(repo));
    await tester.pumpAndSettle();
    expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.length, 2);
    final poltava = find.byKey(const ValueKey('map-city-choice-696643'));
    await show(tester, poltava);
    await tester.tap(poltava);
    await tester.pumpAndSettle();
    expect(find.text('Крамничка C'), findsNothing);
    final visit = find.byKey(const ValueKey('map-visit-shop-B'));
    await show(tester, visit);
    await tester.tap(visit);
    await tester.pumpAndSettle();
    expect(repo.visits, ['B']);
    await show(tester, find.text('Іграшка B'));
    expect(find.text('Іграшка A'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a searched city opens a catalog scoped to that city',
      (tester) async {
    final repo = MapShops();
    await tester.pumpWidget(screen(repo, withCatalog: true));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('map-search')), 'Полтава');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Іграшки · Полтава'));
    await tester.pumpAndSettle();
    expect(find.text('Конструктор'), findsOneWidget);
    expect(find.text('Потяг'), findsOneWidget);
    expect(find.text('Лялька'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Потяг');
    await tester.pumpAndSettle();
    expect(find.text('Конструктор'), findsNothing);
    expect(find.text('Лялька'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Полтава'), findsOneWidget);
  });

  testWidgets(
      'map zoom buttons, list switch and country reset keep navigation predictable',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = MapShops()
      ..handler = (_, __) async => [shop('A'), shop('B', city: 'Київ')];
    await tester.pumpWidget(screen(repo));
    await tester.pumpAndSettle();

    MapCamera camera() => MapCamera.of(
          tester.element(find.byTooltip('Збільшити мапу')),
        );
    final original = camera().zoom;
    final originalCentre = camera().center;
    await tester.tap(find.byTooltip('Збільшити мапу'));
    await tester.pumpAndSettle();
    expect(camera().zoom, closeTo(original + 1, .01));
    await tester.tap(find.byTooltip('Зменшити мапу'));
    await tester.pumpAndSettle();
    expect(camera().zoom, closeTo(original, .01));
    await tester.tap(find.byTooltip('Збільшити мапу'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Список'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.text('Крамничка A').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Мапа'));
    await tester.pumpAndSettle();
    expect(camera().zoom, closeTo(original + 1, .01));
    expect(camera().center.latitude, closeTo(originalCentre.latitude, .001));
    expect(camera().center.longitude, closeTo(originalCentre.longitude, .001));
    await tester.tap(find.byTooltip('Уся Україна'));
    await tester.pumpAndSettle();
    expect(camera().zoom, closeTo(original, .01));
    expect(repo.calls, [('', 0)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a marker fetches the city again and excludes other cities',
      (tester) async {
    final repo = MapShops()
      ..handler = (term, _) async => term.isEmpty
          ? [shop('A'), shop('B', city: 'Київ')]
          : [shop('CITY-PAGE'), shop('OTHER', city: 'Київ')];
    await tester.pumpWidget(screen(repo));
    await tester.pumpAndSettle();
    final marker = find.byKey(const ValueKey('map-city-696643'));
    await show(tester, marker);
    await tester.tap(marker);
    await tester.pumpAndSettle();
    expect(repo.calls, [('', 0), ('Полтава', 0)]);
    expect(find.text('Крамнички: Полтава'), findsOneWidget);
    expect(find.text('Крамничка CITY-PAGE'), findsOneWidget);
    expect(find.text('Крамничка OTHER'), findsNothing);
    await tester.tap(find.byTooltip('Очистити пошук'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, ('', 0));
    expect(find.byType(FlutterMap), findsOneWidget);
  });

  testWidgets('late search response cannot overwrite the current map',
      (tester) async {
    final old = Completer<List<PublicFamilyShop>>(),
        current = Completer<List<PublicFamilyShop>>();
    final repo = MapShops()
      ..handler = (term, _) => term.isEmpty ? old.future : current.future;
    await tester.pumpWidget(screen(repo));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('map-search')), 'Київ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    current.complete([shop('NEW', city: 'Київ')]);
    await tester.pumpAndSettle();
    old.complete([shop('OLD')]);
    await tester.pumpAndSettle();
    await show(tester, find.text('Крамничка NEW'));
    expect(find.text('Крамничка NEW'), findsOneWidget);
    expect(find.text('Крамничка OLD'), findsNothing);
    await tester.tap(find.text('Мапа'));
    await tester.pumpAndSettle();
    final markers =
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;
    expect(markers.length, 1);
    expect(markers.single.point.latitude, closeTo(50.45466, 0.001));
  });

  testWidgets('typing searches once and puts shops within reach',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = MapShops()
      ..handler =
          (term, _) async => term.isEmpty ? [shop('OLD')] : [shop('NEW')];
    await tester.pumpWidget(screen(repo));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('map-search'));
    await tester.enterText(field, 'По');
    await tester.pump(const Duration(milliseconds: 150));
    await tester.enterText(field, 'Пол');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.calls, [('', 0), ('Пол', 0)]);
    expect(field.hitTestable(), findsOneWidget);
    expect(find.text('Крамничка NEW').hitTestable(), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);
    await tester.tap(find.widgetWithText(ActionChip, 'Полтава'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, ('Полтава', 0));
    await tester.tap(find.text('Мапа'));
    await tester.pumpAndSettle();
    final camera = tester.widget<FlutterMap>(find.byType(FlutterMap)).options;
    expect(camera.initialCenter.latitude, closeTo(49.58925, 0.001));
    expect(camera.initialZoom, 9);
    await tester.tap(find.byTooltip('Очистити пошук'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, ('', 0));
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'pagination retries the same page and keeps applied search and shops',
      (tester) async {
    var fail = true;
    final repo = MapShops()
      ..handler = (term, offset) async {
        if (offset == 0) return [for (var i = 0; i < 24; i++) shop('P$i')];
        if (fail) throw StateError('offline');
        return [shop('P0'), shop('LAST')];
      };
    await tester.pumpWidget(screen(repo));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('map-search')), 'Полтава');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final more = find.byKey(const ValueKey('map-more-shops'));
    await show(tester, more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(repo.calls.last, ('Полтава', 24));
    final retry = find.text('Повторити');
    await show(tester, retry, reverse: true);
    fail = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(repo.calls.last, ('Полтава', 24));
    await show(tester, find.byKey(const ValueKey('map-visit-shop-LAST')));
    expect(find.byKey(const ValueKey('map-more-shops')), findsNothing);
    await show(tester, find.text('Результати для «Полтава»'), reverse: true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty and failed searches show no fabricated pins and can retry',
      (tester) async {
    var fail = true;
    final repo = MapShops()
      ..handler = (_, __) async {
        if (fail) throw StateError('offline');
        return [];
      };
    await tester.pumpWidget(screen(repo));
    await tester.pumpAndSettle();
    expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers, isEmpty);
    final retry = find.text('Повторити');
    await show(tester, retry);
    fail = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    await show(tester,
        find.textContaining('Крамничок з опублікованими іграшками поки немає'));
    await show(tester, find.byType(FlutterMap), reverse: true);
    expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers, isEmpty);
  });

  testWidgets(
      'unmapped settlements remain visitable on a narrow phone with large text',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = MapShops()
      ..handler = (_, __) async => [shop('UNKNOWN', city: 'Невідоме село')];
    await tester.pumpWidget(screen(repo, scale: 2));
    await tester.pumpAndSettle();
    await show(tester, find.byType(FlutterMap));
    expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers, isEmpty);
    final visit = find.byKey(const ValueKey('map-visit-shop-UNKNOWN'));
    await show(tester, visit);
    await tester.tap(visit);
    await tester.pumpAndSettle();
    expect(repo.visits, ['UNKNOWN']);
    await show(tester, find.text('Іграшка UNKNOWN'));
    expect(tester.takeException(), isNull);
  });
}
