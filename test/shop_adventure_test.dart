import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';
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
    await tester.tap(find.byKey(const ValueKey('game-shop-style')));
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
