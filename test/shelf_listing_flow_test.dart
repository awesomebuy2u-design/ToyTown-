import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/family_shops.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/listing_photo_viewer.dart';
import 'package:toytown/main.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/shelf_listing_menu.dart';
import 'package:toytown/shop_photo_miniature.dart';
import 'package:toytown/shop_shelves.dart';

Listing toy(String id, {String status = 'approved', int shelf = 0}) =>
    Listing.fromMap({
      'id': id,
      'title': 'Іграшка $id',
      'description': 'Опис $id',
      'status': status,
      'preferred_shelf': shelf,
    });

class _Store extends FamilyShopsRepository {
  _Store(this.items, [this.layout = const ShopShelfLayout()]);
  final ShopShelfLayout layout;
  @override
  Future<ShopShelfLayout> shelfLayout(String shopId) async => layout;
  final List<Listing> items;
  @override
  Future<List<PublicFamilyShop>> browse(String term, int offset) async => [];
  @override
  Future<List<Listing>> listings(String shopId, int offset) async => items;
}

void main() {
  final store = PublicFamilyShop.fromMap({
    'shop_id': 'family',
    'shop_name': 'Ярмарок',
    'listing_count': 2,
  });
  Widget details(Listing item) =>
      ListingDetails(item: item, canContact: false, readOnly: true);
  testWidgets('visitor opens the full listing from the shelf with one tap', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FamilyShopScreen(
          shop: store,
          repository: _Store([toy('авто')]),
          listingBuilder: (_) => const Text('Список'),
          detailsBuilder: details,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Полиця 1'));
    await tester.pumpAndSettle();
    expect(find.byType(ListingDetails), findsOneWidget);
    expect(find.text('Опис авто'), findsOneWidget);
  });

  testWidgets(
    'visitor chooses which listing to open when toys share the shelf',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FamilyShopScreen(
            shop: store,
            repository: _Store([toy('авто'), toy('потяг')]),
            listingBuilder: (_) => const Text('Список'),
            detailsBuilder: details,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Полиця 1'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('choose-shelf-listing-потяг')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Опис потяг'), findsOneWidget);
    },
  );

  testWidgets(
    'room shelf opens the labeled photo form, reflects the draft and opens its details',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
        'toytown.shop.adventure.v1.guest': ['1', '0', '.59', '0'],
      });
      final items = <Listing>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ShopAdventure(
              hero: const Icon(Icons.pets),
              name: 'Дружок',
              loadInventory: () async =>
                  (List.of(items), const ShopShelfLayout()),
              onOpenListing: (item) async => Navigator.of(
                context,
              ).push<void>(MaterialPageRoute(builder: (_) => details(item))),
              onAddListing: (shelf, label, deal) async {
                expect(
                  (shelf, label, deal),
                  (1, 'Продам', ShelfListingDeal.sale),
                );
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => AddListingScreen(
                      shelf: shelf,
                      shelfLabel: label,
                      shelfDeal: deal,
                      childEntry: true,
                    ),
                  ),
                );
                // Simulate the server returning the newly submitted pending draft.
                items.add(toy('ведмедик', status: 'pending', shelf: shelf));
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey(key));
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('shop-edit-room');
      await tap('shop-room-more-shelves');
      await tap('shop-room-choice-1-Продам');
      await tap('shop-room-save');
      await tap('shop-mode-listings');
      expect(find.text('Друге життя іграшки'), findsOneWidget);
      await tap('shop-adventure-shelf-1');
      expect(find.byType(AddListingScreen), findsNothing);
      expect(find.text('Додати оголошення'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('shelf-listing-exchange')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('shelf-listing-gift')), findsNothing);
      await tap('shelf-listing-sale');
      expect(find.text('Полиця 2 · Продам'), findsOneWidget);
      expect(find.byKey(const ValueKey('toy-photo-camera')), findsOneWidget);
      expect(find.text('Ціна, грн'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(ShopPhotoMiniature), findsOneWidget);
      await tap('room-listing-ведмедик');
      expect(find.text('Опис ведмедик'), findsOneWidget);
      expect(find.text('На перевірці'), findsOneWidget);
    },
  );

  testWidgets(
    'unlabeled shelf offers all types and cancel does not start a draft',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var calls = 0;
      ShelfListingDeal? picked;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  final deal = await chooseShelfListingDeal(
                    context,
                    0,
                    'Мої іграшки',
                  );
                  if (deal != null) {
                    calls++;
                    picked = deal;
                  }
                },
                child: const Text('Відкрити полицю'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Відкрити полицю'));
      for (final deal in ShelfListingDeal.values) {
        expect(
          find.byKey(ValueKey('shelf-listing-${deal.name}')),
          findsOneWidget,
        );
      }
      await tap(find.text('Скасувати'));
      expect(calls, 0);
      await tap(find.text('Відкрити полицю'));
      await tap(find.byKey(const ValueKey('shelf-listing-exchange')));
      expect(calls, 1);
      expect(picked, ShelfListingDeal.exchange);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cleared shelf stays unlabeled privately after reopening',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'toytown.shop.adventure.v1.family-a': ['1', '0', '.59', '0'],
    });
    const visitorLayout = ShopShelfLayout(shelfCount: 1, labels: ['Обмін']);
    final original = Listing.fromMap({
      'id': 'first',
      'title': 'Гра',
      'status': 'approved',
      'deal_type': 'exchange',
      'preferred_shelf': 0,
    });
    final requests = <(int, String, ShelfListingDeal)>[];
    final publicationRequests = <List<String>>[];
    Widget room() => MaterialApp(
            home: ShopAdventure(
          hero: const Icon(Icons.pets),
          name: 'Дружок',
          scope: 'family-a',
          loadInventory: () async => ([original], visitorLayout),
          onOpenListing: (_) async {},
          onPublishLabels: (labels) async => publicationRequests.add(labels),
          onAddListing: (shelf, label, deal) async =>
              requests.add((shelf, label, deal)),
        ));
    Future<void> tapKey(String key) async {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Finder shelfName(String name) => find.descendant(
          of: find.byKey(const ValueKey('shop-adventure-shelf')),
          matching: find.text(name),
        );

    await tester.pumpWidget(room());
    await tester.pumpAndSettle();
    await tapKey('shop-mode-listings');
    expect(shelfName('Обмін'), findsOneWidget);
    await tapKey('shop-edit-room');
    final label = find.byKey(const ValueKey('shop-room-label-0'));
    expect(tester.widget<TextField>(label).controller!.text, 'Обмін');
    await tapKey('shop-room-save');
    expect(shelfName('Обмін'), findsOneWidget); // Unchanged still inherits.
    await tapKey('shop-edit-room');
    await tapKey('shop-room-clear-label-0');
    await tapKey('shop-room-save');
    expect(shelfName('Обмін'), findsNothing);
    expect(publicationRequests, isEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(room());
    await tester.pumpAndSettle();
    await tapKey('shop-mode-listings');
    expect(shelfName('Обмін'), findsNothing);
    final shelf = find.byKey(const ValueKey('shop-adventure-shelf'));
    await tester.ensureVisible(shelf);
    await tester.pumpAndSettle();
    final bounds = tester.getRect(shelf);
    // Tap above the photo, which has its own detail action.
    await tester
        .tapAt(Offset(bounds.center.dx, bounds.top + bounds.height * .23));
    await tester.pumpAndSettle();
    for (final deal in ShelfListingDeal.values) {
      expect(
          find.byKey(ValueKey('shelf-listing-${deal.name}')), findsOneWidget);
    }
    await tapKey('shelf-listing-gift');
    expect(requests, [(0, '', ShelfListingDeal.gift)]);
    expect(original.dealType, 'exchange');
    expect(publicationRequests, isEmpty);

    await tester.pumpWidget(MaterialApp(
        home: FamilyShopScreen(
      shop: store,
      repository: _Store([original], visitorLayout),
      listingBuilder: (_) => const Text('Список'),
      detailsBuilder: details,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Полиця 1 · Обмін'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ordinary shop shelf and camera button open the real child form',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'toytown.shop.adventure.v1.guest': ['1', '0', '.59', '0'],
    });
    await tester.pumpWidget(const ToyTownApp());
    await tester.pumpAndSettle();
    Finder key(String name) => find.byKey(ValueKey(name));
    Future<void> tap(String name) async {
      final finder = key(name);
      if (finder.evaluate().isEmpty)
        await tester.scrollUntilVisible(finder, 90);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap('world-open-games');
    await tap('game-shop-style');
    await tap('shop-open-adventure');
    expect(find.text('2 · Розклади іграшки'), findsOneWidget);
    await tap('shop-adventure-shelf');
    expect(find.text('Додати оголошення'), findsOneWidget);
    await tester.tap(find.text('Скасувати'));
    await tester.pumpAndSettle();

    // Game placement on the same shelf keeps priority when carrying a toy.
    await tap('shop-adventure-toy-0');
    expect(key('shelf-add-listing-0'), findsNothing);
    await tap('shop-adventure-shelf');
    expect(find.text('На вітрині: 1 із 3'), findsOneWidget);
    expect(find.byType(AddListingScreen), findsNothing);

    await tap('shelf-add-listing-0');
    await tap('shelf-listing-exchange');
    final form = tester.widget<AddListingScreen>(find.byType(AddListingScreen));
    expect(form.shelf, 0);
    expect(form.shelfDeal, ShelfListingDeal.exchange);
    expect(find.text('Ціна, грн'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'switching to own photos and adding a toy hides game sketches without changing progress',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'toytown.shop.adventure.v1.guest': ['1', '1', '.59', '0'],
    });
    final draft = toy('photo', status: 'pending');
    var items = <Listing>[];
    await tester.pumpWidget(MaterialApp(
      home: ShopAdventure(
        name: 'Дружок',
        hero: const Icon(Icons.pets),
        loadInventory: () async => (items, const ShopShelfLayout()),
        onAddListing: (shelf, _, deal) async {
          expect(shelf, 0);
          expect(deal, ShelfListingDeal.gift);
          items = [draft];
        },
        onOpenListing: (_) async {},
      ),
    ));
    await tester.pumpAndSettle();
    Finder key(String name) => find.byKey(ValueKey(name));
    Future<void> tap(String name) async {
      await tester.ensureVisible(key(name));
      await tester.pumpAndSettle();
      await tester.tap(key(name));
      await tester.pumpAndSettle();
    }

    expect(key('shop-shelf-toy-0'), findsOneWidget);
    await tap('shop-mode-listings');
    expect(key('shop-shelf-toy-0'), findsNothing);
    expect(
        find.text('На цих полицях будуть лише твої іграшки.'), findsOneWidget);
    await tap('shop-mode-play');
    expect(key('shop-shelf-toy-0'), findsOneWidget);
    await tap('shelf-add-listing-0');
    await tap('shelf-listing-gift');
    expect(key('shop-shelf-toy-0'), findsNothing);
    expect(key('room-listing-photo'), findsOneWidget);
    await tap('shop-mode-play');
    expect(key('shop-shelf-toy-0'), findsOneWidget);
    expect(find.text('На вітрині: 1 із 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'shelf labels recognize section names and the original label presets',
    () {
      for (final (label, deal) in [
        (' ПРОДАЖ ', ShelfListingDeal.sale),
        ('Продам', ShelfListingDeal.sale),
        ('Обмін', ShelfListingDeal.exchange),
        ('Обміняю', ShelfListingDeal.exchange),
        ('Дарування', ShelfListingDeal.gift),
        ('Дарую', ShelfListingDeal.gift),
      ]) {
        expect(ShelfListingDeal.forLabel(label), deal);
      }
      expect(ShelfListingDeal.forLabel('Машинки'), isNull);
      expect(ShelfListingDeal.forLabel(null), isNull);
    },
  );

  testWidgets('full photo viewer supports a two-finger zoom', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ListingPhotoViewer(
          title: 'Іграшка',
          photo: ColoredBox(color: Colors.red),
        ),
      ),
    );
    final target = find.byType(InteractiveViewer);
    final center = tester.getCenter(target);
    final a = await tester.startGesture(
      center - const Offset(45, 0),
      pointer: 1,
    );
    final b = await tester.startGesture(
      center + const Offset(45, 0),
      pointer: 2,
    );
    await a.moveBy(const Offset(-95, 0));
    await b.moveBy(const Offset(95, 0));
    await tester.pump();
    final content = tester.widget<Transform>(
      find.descendant(of: target, matching: find.byType(Transform)).first,
    );
    expect(content.transform.getMaxScaleOnAxis(), greaterThan(1.5));
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  });
}
