import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/shop_shelves.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/toytown_world.dart';

const heroKey = ValueKey('my-shop-adventure-hero');
Finder object(String id) => find.byKey(ValueKey('shop-adventure-$id'));

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('inside the shop the pet stocks a movable shelf and opens the workshop', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 675));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget game([String scope = 'guest']) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: ShopAdventure(scope: scope, hero: const Icon(Icons.pets, key: heroKey), name: 'Дружок'),
    );
    Future<void> tap(String id) async {
      await tester.tap(object(id));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tap('door');
    expect(find.text('1 · Відкрий коробку'), findsOneWidget);
    final start = tester.getCenter(find.byKey(heroKey));
    await tap('box');
    expect(object('box'), findsNothing);
    expect(tester.getCenter(find.byKey(heroKey)).dx, lessThan(start.dx));

    final shelfBefore = tester.getCenter(object('shelf'));
    await tester.drag(object('shelf'), const Offset(-65, 0));
    await tester.pumpAndSettle();
    final shelfAfter = tester.getCenter(object('shelf'));
    expect(shelfAfter.dx, lessThan(shelfBefore.dx));

    for (var i = 0; i < 3; i++) {
      await tap('toy-$i');
      expect(find.text('На вітрині: $i із 3'), findsOneWidget);
      await tap('shelf');
      expect(find.text('На вітрині: ${i + 1} із 3'), findsOneWidget);
    }
    expect(find.text('Крамничку відкрито!'), findsOneWidget);
    await tap('door');
    expect(find.text('Майстерня'), findsOneWidget);
    await tester.tap(find.text('М’ятні стіни'));
    await tester.pumpAndSettle();
    await tap('back-room');
    expect(find.text('Крамничку відкрито!'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(find.text('На вітрині: 3 із 3'), findsOneWidget);
    expect(tester.getCenter(object('shelf')).dx, closeTo(shelfAfter.dx, 1));
    await tap('door');
    final mint = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'М’ятні стіни'));
    expect(mint.selected, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(game('different-account'));
    await tester.pumpAndSettle();
    expect(object('box'), findsOneWidget);
    expect(find.text('На вітрині: 0 із 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the pet walks then moves a loaded shelf; undo and reopen preserve the room', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 710));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget game() => MaterialApp(
      home: ShopAdventure(scope: 'shelf-move', name: 'Дружок',
        hero: const Icon(Icons.pets, key: heroKey),
        loadInventory: () async => (const <Listing>[], const ShopShelfLayout()),
        onAddListing: (_, __, ___) async => fail('Play must not change a listing'),
      ),
    );
    Finder key(String value) => find.byKey(ValueKey(value));
    Future<void> tap(Finder finder) async {
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(finder, 100,
          scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }
    double x(Finder finder) => tester.getCenter(finder).dx;
    final shelf = object('shelf');
    final toy = key('shop-shelf-toy-0');
    final rearrange = key('shop-rearrange-shelf');
    final left = key('shop-shelf-spot-left');
    final undo = key('shop-shelf-undo');

    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tap(object('door'));
    await tap(object('box'));
    await tap(object('toy-0'));
    await tap(shelf);
    final initialShelf = x(shelf);
    final initialToy = x(toy);

    await tap(rearrange);
    await tap(find.text('Скасувати'));
    expect(x(shelf), initialShelf);
    await tap(rearrange);
    await tester.ensureVisible(left);
    await tester.pumpAndSettle();
    await tester.tap(left);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 65));
    expect(x(shelf), initialShelf, reason: 'The pet reaches the shelf before it slides');
    expect(find.textContaining('Дружок пересуває'), findsOneWidget);
    await tester.pumpAndSettle();
    final moved = x(shelf);
    expect(moved, lessThan(initialShelf - 40));
    expect(x(toy) - initialToy, closeTo(moved - initialShelf, .5));
    expect(find.text('На вітрині: 1 із 3'), findsOneWidget);
    await tap(undo);
    expect(x(shelf), closeTo(initialShelf, .5));
    expect(undo, findsNothing);

    await tap(rearrange);
    await tap(left);
    await tap(key('shop-mode-listings'));
    expect(rearrange, findsNothing);
    expect(x(shelf), closeTo(initialShelf, .5), reason: 'Listing shelves are separate');
    expect(toy, findsNothing);
    await tap(key('shop-mode-play'));
    expect(x(shelf), closeTo(moved, .5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(x(shelf), closeTo(moved, .5));
    expect(toy, findsOneWidget);
    expect(tester.getRect(shelf).right, lessThan(tester.getRect(object('door')).left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('room width, labels, shelf count and toy placements survive reopening', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({
      'toytown.shop.adventure.v1.guest': ['1', '0', '.59', '0'],
    });
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget game() => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: const ShopAdventure(hero: Icon(Icons.pets), name: 'Дружок'),
    );
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    Finder key(String name) => find.byKey(ValueKey(name));
    final edit = key('shop-edit-room');
    final add = key('shop-room-more-shelves');

    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(object('shelf'), findsOneWidget);
    expect(find.text('На вітрині: 0 із 3'), findsOneWidget);
    await tap(edit);
    await tap(add);
    await tap(key('shop-room-choice-0-Дарую'));
    await tester.enterText(key('shop-room-label-1'), 'Моя колекція');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tap(key('shop-room-save'));
    expect(find.text('Дарую'), findsOneWidget);
    expect(find.text('Моя колекція'), findsOneWidget);
    await tap(object('toy-0'));
    await tap(object('shelf-1'));
    expect(find.text('На вітрині: 1 із 3'), findsOneWidget);
    await tap(edit);
    final slider = key('shop-room-width');
    await tester.drag(slider, const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('175%'), findsOneWidget);
    await tap(key('shop-room-save'));
    expect(key('shop-pan-hall'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(key('shop-pan-hall'), findsOneWidget);
    expect(find.text('Моя колекція'), findsOneWidget);
    expect(find.text('На вітрині: 1 із 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the play entrance leads to the real adventure without scrolling', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('world-open-games')));
    await tester.pumpAndSettle();
    final launch = find.byKey(const ValueKey('home-open-adventure'));
    expect(launch.hitTestable(), findsOneWidget);
    await tester.tap(launch);
    await tester.pumpAndSettle();
    expect(find.byType(ShopAdventure), findsOneWidget);
    expect(object('box').hitTestable(), findsOneWidget);
    await tester.tap(object('box'));
    await tester.pumpAndSettle();
    expect(object('shelf'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(launch.hitTestable(), findsOneWidget);
    await tester.tap(launch);
    await tester.pumpAndSettle();
    expect(object('shelf'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the shop tab opens the chapter and the pet walks to a tap', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ToyTownWorld(
      openListings: () {}, openParent: () {},
    )));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('world-open-games')));
    await tester.pumpAndSettle();
    final style = find.byKey(const ValueKey('game-shop-style'));
    if (style.evaluate().isEmpty) {
      await tester.scrollUntilVisible(style, 90, scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(style);
    await tester.pumpAndSettle();
    await tester.tap(style);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shop-open-adventure')));
    await tester.pumpAndSettle();
    expect(find.text('Відкрий свою крамничку'), findsOneWidget);
    await tester.tap(object('box'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(object('box'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(object('shelf'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
