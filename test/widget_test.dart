import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/main.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/toytown_world.dart';
import 'package:toytown/world_art.dart';
import 'package:toytown/pet_wardrobe.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('opens town and online setup', (tester) async {
    await tester.pumpWidget(const ToyTownApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-family')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Кабінет батьків'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Кабінет батьків'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Кабінет батьків'));
    await tester.pumpAndSettle();
    expect(find.textContaining('додайте URL'), findsOneWidget);
  });

  testWidgets('town opens the fair with the exchange filter selected', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      return ToyTownWorld(
        openListings: () {},
        openParent: () {},
        openExchanges: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => Scaffold(
            body: CatalogScreen(
              readOnly: true,
              exchangeFirst: true,
              loadListings: () async => [
                Listing.fromMap({'id': 'exchange', 'title': 'Потяг', 'deal_type': 'exchange'}),
                Listing.fromMap({'id': 'sale', 'title': 'Лялька', 'deal_type': 'sale'}),
              ],
            ),
          )),
        ),
      );
    })));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-family')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Додатково'));
    await tester.pumpAndSettle();
    final exchange = find.byKey(const ValueKey('world-open-exchanges'));
    await tester.scrollUntilVisible(exchange, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(exchange);
    await tester.pumpAndSettle();
    await tester.tap(exchange);
    await tester.pumpAndSettle();
    expect(find.text('Потяг'), findsOneWidget);
    expect(find.text('Лялька'), findsNothing);
    await tester.tap(find.text('Скинути'));
    await tester.pumpAndSettle();
    expect(find.text('Лялька'), findsOneWidget);
  });

  testWidgets('village connects catalog, shop, pet and game and resets page scroll', (tester) async {
    var catalogVisits = 0, shopVisits = 0;
    await tester.pumpWidget(MaterialApp(home: ToyTownWorld(
      openListings: () => catalogVisits++, openParent: () {}, openShops: () => shopVisits++)));
    await tester.pumpAndSettle();
    final games = find.byKey(const ValueKey('world-open-games'));
    Future<void> hit(Finder target) async {
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, 160, scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    Future<void> visit(String destination) async {
      await hit(find.byKey(const ValueKey('game-map')));
      await hit(find.byKey(ValueKey('village-door-$destination')));
    }
    await hit(find.byKey(const ValueKey('home-family')));
    await hit(find.text('Додатково'));
    await hit(find.text('Крамнички інших родин'));
    expect(shopVisits, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await hit(games);
    await visit('toys');
    expect(catalogVisits, 1);
    await visit('shop');
    expect(find.byKey(const ValueKey('world-shop-heading')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await visit('pet');
    expect(find.text('Мій улюбленець'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await visit('games');
    expect(find.byKey(const ValueKey('world-tab-3')), findsOneWidget);
    await hit(find.byKey(const ValueKey('game-mini')));
    await hit(find.byKey(const ValueKey('world-play-memory')));
    expect(find.text('Знайди пару'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await hit(find.byKey(const ValueKey('game-map')));
    await hit(find.byKey(const ValueKey('village-link-shop')));
    expect(find.byKey(const ValueKey('world-shop-heading')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey('world-shop-heading'))).dy, lessThan(300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('guest can sort the toys, recover from a mistake and replay', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('world-open-games')));
    await tester.pumpAndSettle();

    Future<void> press(Finder finder) async {
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(finder, 150);
      }
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await press(find.byKey(const ValueKey('game-mini')));
    await press(find.byKey(const ValueKey('world-play-sorting')));
    final currentToy = find.byKey(const ValueKey('sort-current-toy'));
    const categories = {
      'Песик': 'animals', 'Зайчик': 'animals', 'Автівка': 'vehicles',
      'Потяг': 'vehicles', 'Піаніно': 'music', 'Гітара': 'music',
    };
    final first = tester.widget<Text>(currentToy).data;
    final wrong = categories[first] == 'animals' ? 'music' : 'animals';
    await press(find.byKey(ValueKey('sort-$wrong')));
    expect(find.text('Спробуй інший кошик.'), findsOneWidget);
    expect(find.text('Розкладено: 0 із 6'), findsOneWidget);
    expect(tester.widget<Text>(currentToy).data, first);

    final seen = <String>{};
    for (var count = 0; count < categories.length; count++) {
      final toy = tester.widget<Text>(currentToy).data!;
      expect(seen.add(toy), isTrue);
      await press(find.byKey(ValueKey('sort-${categories[toy]}')));
    }
    expect(find.text('Усі іграшки на місцях!'), findsOneWidget);
    await press(find.text('Грати ще'));
    expect(find.text('Розкладено: 0 із 6'), findsOneWidget);
    expect(currentToy, findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(currentToy, findsNothing);
    expect(find.byKey(const ValueKey('world-tab-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('world-play-sorting')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('world-tab-3')), findsOneWidget);
  });

  testWidgets('guest keeps their named pet, room and outfit after reopening', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({
      'toytown.world.legacyFamily': 'family-a',
      'toytown.world.progress': jsonEncode({'stars': 9, 'careCount': 3, 'petOutfit': 'mint'}),
    });

    Widget world() => MaterialApp(
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    );

    Future<void> openPet() async {
      await tester.tap(find.byKey(const ValueKey('world-open-games')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('game-pet')));
      await tester.pumpAndSettle();
    }

    Future<void> press(String label) async {
      final target = find.text(label);
      await tester.scrollUntilVisible(target, 160, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(world());
    await tester.pumpAndSettle();
    await openPet();
    expect(tester.widget<PetScene>(find.byType(PetScene)).kind, 'dog');
    await press('🐱 Котик');
    await press('Змінити ім’я');
    await tester.enterText(find.byType(TextFormField), 'Мурчик');
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();
    await press('Зоряна кімната');
    await tester.drag(find.byType(ListView).first, const Offset(0, 650));
    await tester.pumpAndSettle();
    expect(tester.widget<PetScene>(find.byType(PetScene)).room, PetRoom.stars);
    final preview = find.byKey(const ValueKey('wardrobe-preview'));
    await tester.scrollUntilVisible(preview, 160, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<PetPortrait>(preview).outfit, 'none');
    await press('Кораловий одяг');
    await press('Панамка');
    await press('Подбати про улюбленця · +3 ⭐');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(world());
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('world-star-count'))).data, '3');
    await openPet();
    final restored = tester.widget<PetScene>(find.byType(PetScene));
    expect(restored.name, 'Мурчик');
    expect(restored.room, PetRoom.stars);
    await tester.scrollUntilVisible(preview, 160, scrollable: find.byType(Scrollable).first);
    final saved = tester.widget<PetPortrait>(preview);
    expect(saved.kind, 'cat');
    expect(saved.outfit, 'coral');
    expect(saved.hat, isTrue);
    await press('Тепла прогулянка');
    await press('Кепка');
    final mixed = tester.widget<PetPortrait>(preview);
    expect(mixed.outfit, 'knit');
    expect(mixed.headwear, PetHeadwear.cap);
    expect(mixed.neckwear, PetNeckwear.scarf);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(world());
    await tester.pumpAndSettle();
    await openPet();
    final layer = tester.widget<PetScene>(find.byType(PetScene));
    expect((layer.kind, layer.outfit, layer.headwear, layer.neckwear),
      ('cat', 'knit', PetHeadwear.cap, PetNeckwear.scarf));
    Future<PetScene> readScene() async {
      tester.state<ScrollableState>(find.byType(Scrollable).first)
        .position.jumpTo(0);
      await tester.pumpAndSettle();
      return tester.widget<PetScene>(find.byType(PetScene));
    }
    await press('🐶 Песик');
    expect((await readScene()).outfit, 'none');
    await press('🐱 Котик');
    expect((await readScene()).outfit, 'knit');
    await press('Повернути попередній образ');
    final reset = await readScene();
    expect(reset.outfit, 'none');
    expect(reset.headwear, PetHeadwear.none);
    expect(tester.takeException(), isNull);
  });

  testWidgets('my outfits save, wear and delete without changing the outfit worn', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget world() => MaterialApp(
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    );
    Future<void> openPet() async {
      await tester.pumpWidget(world());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('world-open-games')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('game-pet')));
      await tester.pumpAndSettle();
    }
    Future<void> top() async {
      tester.state<ScrollableState>(find.byType(Scrollable).first)
        .position.jumpTo(0);
      await tester.pumpAndSettle();
    }
    Future<void> press(Finder target) async {
      await tester.scrollUntilVisible(target, 150, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final save = find.byKey(const ValueKey('saved-look-save-1'));
    final wear = find.byKey(const ValueKey('saved-look-wear-1'));
    final remove = find.byKey(const ValueKey('saved-look-delete-1'));
    await openPet();
    await press(find.text('Джинсовий день'));
    await press(save);
    expect(wear, findsOneWidget);
    expect(tester.widget<FilledButton>(wear).onPressed, isNull);
    await top();
    await press(find.text('Після дощу'));
    await press(save);
    await tester.tap(find.text('Скасувати'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await openPet();
    expect(tester.widget<PetScene>(find.byType(PetScene)).outfit, 'raincoat');
    await press(wear);
    await top();
    expect(tester.widget<PetScene>(find.byType(PetScene)).outfit, 'denim');
    await press(remove);
    await tester.tap(find.text('Прибрати'));
    await tester.pumpAndSettle();
    expect(wear, findsNothing);
    await top();
    expect(tester.widget<PetScene>(find.byType(PetScene)).outfit, 'denim');
    expect(tester.takeException(), isNull);
  });

  testWidgets('guest care tasks restore today and discard yesterday', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({
      'toytown.world.progress': jsonEncode({
        'guestTaskDay': 0,
        'dailyTasks': {'brush': true},
        'stars': 3,
      }),
    });
    Widget world() => MaterialApp(
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    );

    Future<void> findTasks() async {
      await tester.tap(find.byKey(const ValueKey('world-open-games')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('game-pet')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('daily-feed')), 160, scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(world());
    await tester.pumpAndSettle();
    await findTasks();
    expect(find.text('Виконано 0 із 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('daily-feed')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(world());
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('world-star-count'))).data, '3');
    await findTasks();
    expect(find.text('Виконано 1 із 3'), findsOneWidget);
    expect(find.text('Нагодувати друга · виконано'), findsOneWidget);
    expect(find.text('Причесати друга · виконано'), findsNothing);
  });

  testWidgets('assigned legacy progress does not appear in guest mode', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({
      'toytown.world.legacyFamily': 'family-a',
      'toytown.world.progress': jsonEncode({'stars': 9, 'careCount': 3, 'decorated': false}),
    });
    await tester.pumpWidget(MaterialApp(home: ToyTownWorld(openListings: () {}, openParent: () {})));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('world-star-count'))).data, '0');
    await tester.tap(find.byKey(const ValueKey('home-family')));
    await tester.pumpAndSettle();
    final guestStatus = find.textContaining('Гостьовий прогрес');
    await tester.scrollUntilVisible(guestStatus, 190, scrollable: find.byType(Scrollable).first);
    expect(guestStatus, findsOneWidget);
  });
}
