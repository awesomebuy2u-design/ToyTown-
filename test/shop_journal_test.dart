import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';

Finder key(String name) => find.byKey(ValueKey(name));

Widget game() => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: ShopAdventure(
        hero: const Icon(Icons.pets),
        name: 'Дружок',
        onAddListing: (_, __, ___) async {},
      ),
    );

Future<void> tap(WidgetTester tester, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    final scrolls = find.byType(Scrollable);
    await tester.scrollUntilVisible(target, 120, scrollable: scrolls.last);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('journal follows shelf progress and starts the visitor task',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(340, 770));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tap(tester, 'shop-open-journal');
    expect(find.text('Виконано: 0 із 3'), findsOneWidget);
    expect(key('shop-trophy-choose-display'), findsNothing);
    expect(find.text('0 із 3 іграшок на полицях'), findsOneWidget);
    expect(find.text('До вітрини'), findsOneWidget);
    await tap(tester, 'shop-journal-next');
    expect(key('shop-guide-box'), findsOneWidget);

    await tap(tester, 'shop-adventure-box');
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'shop-adventure-toy-$i');
      await tap(tester, 'shop-adventure-shelf');
    }
    await tap(tester, 'shop-open-journal');
    expect(find.text('Виконано: 1 із 3'), findsOneWidget);
    expect(find.text('Зустріти гостя'), findsOneWidget);
    await tap(tester, 'shop-journal-next');
    expect(find.text('Гість 1 із 3'), findsOneWidget);

    await tap(tester, 'shop-mode-listings');
    expect(key('shop-open-journal'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'journal sends the pet to the workshop after guests and reads completed legacy saves',
      (tester) async {
    final storage = SharedPreferencesAsync();
    const saveKey = 'toytown.shop.adventure.v1.guest';
    await storage
        .setStringList(saveKey, ['1', '7', '.59', '0', '{"visits":3}']);
    await tester.binding.setSurfaceSize(const Size(320, 675));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tap(tester, 'shop-open-journal');
    expect(find.text('Виконано: 2 із 3'), findsOneWidget);
    expect(find.text('До майстерні'), findsOneWidget);
    await tap(tester, 'shop-journal-next');
    expect(key('shop-adventure-workbench'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    const finished = [
      '1',
      '7',
      '.59',
      '0',
      '{"visits":3,"bench":{"care":2,"paint":"honey","shelf":0}}'
    ];
    await storage.setStringList(saveKey, finished);
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tap(tester, 'shop-open-journal');
    expect(find.text('Виконано: 3 із 3'), findsOneWidget);
    expect(find.text('Майстер крамнички'), findsOneWidget);
    await tap(tester, 'shop-journal-next');
    expect(key('shop-open-journal'), findsOneWidget);
    expect(await storage.getStringList(saveKey), finished);
    expect(tester.takeException(), isNull);
  });
  testWidgets('earned trophy moves in the play hall, stays saved, and never appears on listings',
      (tester) async {
    final storage = SharedPreferencesAsync();
    const saveKey = 'toytown.shop.adventure.v1.guest';
    const initial = [
      '1', '7', '.59', '0',
      '{"visits":3,"bench":{"care":2,"paint":"honey","shelf":0}}',
    ];
    await storage.setStringList(saveKey, initial);
    await tester.binding.setSurfaceSize(const Size(340, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final trophy = key('shop-adventure-trophy');
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(trophy, findsNothing);
    await tap(tester, 'shop-open-journal');
    await tap(tester, 'shop-trophy-choose-display');
    expect(trophy, findsOneWidget);
    final firstX = tester.getCenter(trophy).dx;
    await tap(tester, 'shop-adventure-trophy');
    expect(find.text('Куди переставити трофей?'), findsOneWidget);
    await tap(tester, 'shop-trophy-choose-door');
    final doorX = tester.getCenter(trophy).dx;
    expect(doorX, greaterThan(firstX));
    final saved = jsonDecode((await storage.getStringList(saveKey))!.last) as Map;
    expect(saved['trophy'], 'door');
    expect(saved['visits'], 3);
    expect(saved['bench'], {'care': 2, 'paint': 'honey', 'shelf': 0});

    tester.state<ScrollableState>(find.byType(Scrollable).first)
        .position.jumpTo(0);
    await tester.pumpAndSettle();
    await tap(tester, 'shop-mode-listings');
    expect(trophy, findsNothing);
    await tap(tester, 'shop-mode-play');
    expect(trophy, findsOneWidget);
    await tap(tester, 'shop-adventure-door');
    expect(trophy, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(trophy, findsOneWidget);
    expect(tester.getCenter(trophy).dx, doorX);
    expect(tester.takeException(), isNull);
  });

}
