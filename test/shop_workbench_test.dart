import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';

Finder key(String name) => find.byKey(ValueKey(name));

Future<void> tap(WidgetTester tester, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 120,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'the pet restores a train, carries it to shelf 2, and never posts a listing',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final storage = SharedPreferencesAsync();
    await storage.setStringList('toytown.shop.adventure.v1.guest', [
      '1',
      '7',
      '.59',
      '0',
      '{"hall":{"labels":["Ігри","Ретро"]},"placements":[0,0,0],"visits":1}',
    ]);
    await tester.binding.setSurfaceSize(const Size(340, 790));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final listings = <int>[];
    Widget game() => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: ShopAdventure(
            hero: const Icon(Icons.pets),
            name: 'Дружок',
            onAddListing: (shelf, _, __) async => listings.add(shelf),
          ),
        );
    Future<void> restart() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(game());
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tap(tester, 'shop-adventure-door');
    expect(key('shop-guide-workbench'), findsOneWidget);
    expect(key('workshop-paint-lilac'), findsNothing);
    await tap(tester, 'shop-adventure-workbench');
    expect(find.textContaining('прикріпи коліщатко'), findsOneWidget);

    await restart();
    await tap(tester, 'shop-adventure-door');
    expect(find.textContaining('прикріпи коліщатко'), findsOneWidget);
    await tap(tester, 'workshop-care');
    expect(find.textContaining('Обери колір потяга'), findsOneWidget);
    await tap(tester, 'workshop-paint-lilac');
    expect(tester.widget<ChoiceChip>(key('workshop-paint-lilac')).selected,
        isTrue);
    await tap(tester, 'workshop-take-train');
    expect(find.text('Потяг на вітрину'), findsOneWidget);
    expect(key('shop-guide-shelf-1'), findsOneWidget);
    await tap(tester, 'shop-adventure-shelf-1');
    final train = find.byTooltip('Потяг з майстерні');
    expect(find.descendant(of: key('shop-adventure-shelf-1'), matching: train),
        findsOneWidget);
    expect(listings, isEmpty);
    expect(key('shop-shelf-toy-0'), findsOneWidget);

    await tap(tester, 'shop-mode-listings');
    expect(train, findsNothing);
    expect(listings, isEmpty);
    await restart();
    expect(find.descendant(of: key('shop-adventure-shelf-1'), matching: train),
        findsOneWidget);
    expect(find.text('Зустріти наступного гостя'), findsOneWidget);
    await tap(tester, 'shop-edit-room');
    await tap(tester, 'shop-room-fewer-shelves');
    await tap(tester, 'shop-room-save');
    expect(find.descendant(of: key('shop-adventure-shelf'), matching: train),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
