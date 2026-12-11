import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/family_shops.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/listing_photo_viewer.dart';
import 'package:toytown/main.dart';
import 'package:toytown/shop_adventure.dart';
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
  _Store(this.items);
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
              onAddListing: (shelf, label) async {
                expect((shelf, label), (1, 'Продам'));
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) =>
                        AddListingScreen(shelf: shelf, shelfLabel: label, childEntry: true),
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
      expect(find.text('Полиця 2 · Продам'), findsOneWidget);
      expect(find.text('Сфотографувати іграшку'), findsOneWidget);
      expect(find.text('Ціна, грн'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(ShopPhotoMiniature), findsOneWidget);
      await tap('room-listing-ведмедик');
      expect(find.text('Опис ведмедик'), findsOneWidget);
      expect(find.text('На перевірці'), findsOneWidget);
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
