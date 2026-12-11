import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/shop_shelves.dart';
import 'package:toytown/listing.dart';

void main() {
  testWidgets(
      'the highlighted target follows the game and never opens a listing',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final additions = <int>[];
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: ShopAdventure(
        hero: const Icon(Icons.pets),
        name: 'Дружок',
        onAddListing: (index, _, __) async => additions.add(index),
      ),
    ));
    await tester.pumpAndSettle();
    Finder key(String name) => find.byKey(ValueKey(name));
    Future<void> tap(String name) async {
      final target = key(name);
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, name == 'shop-mode-play' ? -90 : 90,
          scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(key('shop-guide-box'), findsOneWidget);
    await tap('shop-mode-listings');
    expect(find.text('Друге життя іграшки'), findsOneWidget);
    expect(key('shop-adventure-box'), findsNothing);
    // The listing shelf works before the game box is opened.
    await tap('shop-adventure-shelf');
    expect(additions, isEmpty);
    await tap('shelf-listing-gift');
    expect(additions, [0]);

    await tap('shop-mode-play');
    expect(key('shop-guide-box'), findsOneWidget);
    await tap('shop-adventure-box');
    expect(key('shop-guide-toy-0'), findsOneWidget);
    await tap('shop-adventure-toy-0');
    expect(key('shop-guide-shelf-0'), findsOneWidget);
    await tap('shop-adventure-shelf');
    expect(additions, [0]);
    expect(find.text('На вітрині: 1 із 3'), findsOneWidget);
    expect(key('shop-guide-toy-1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('real toys keep their fourth shelf even in a one-shelf game room',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(385, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? opened;
    final item = Listing.fromMap(
        {'id': 'rocket', 'title': 'Ракета', 'status': 'approved'});
    await tester.pumpWidget(MaterialApp(
        home: ShopAdventure(
      hero: const Icon(Icons.pets),
      name: 'Дружок',
      loadInventory: () async => (
        [item],
        const ShopShelfLayout(
            shelfCount: 4,
            placements: {'rocket': 3},
            labels: ['', '', '', 'Мої ракети'])
      ),
      onOpenListing: (item) async {
        opened = item.id;
      },
      onAddListing: (_, __, ___) async {},
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shop-mode-listings')));
    await tester.pumpAndSettle();
    final toy = find.byKey(const ValueKey('room-listing-rocket'));
    await tester.tap(toy);
    await tester.pumpAndSettle();
    final fourth = find.byKey(const ValueKey('shop-adventure-shelf-3'));
    expect(fourth, findsOneWidget);
    expect(find.descendant(of: fourth, matching: toy), findsOneWidget);
    expect(opened, 'rocket');
    expect(tester.takeException(), isNull);
  });
}
