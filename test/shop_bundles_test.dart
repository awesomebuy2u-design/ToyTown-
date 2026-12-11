import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';

void main() {
  testWidgets('two-toy bundles resume and never touch the marketplace',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final storage = SharedPreferencesAsync();
    const save = 'toytown.shop.adventure.v1.guest';
    await storage.setStringList(save, ['1', '7', '.59', '0', '{"visits":3}']);
    await tester.binding.setSurfaceSize(const Size(340, 835));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var listings = 0;
    Widget game() => MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!),
        home: ShopAdventure(
          hero: const Icon(Icons.pets),
          name: 'Дружок',
          onAddListing: (_, __, ___) async { listings++; },
        ));
    Finder key(String name) => find.byKey(ValueKey(name));
    Future<void> tap(String id) async {
      final target = key(id);
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, 120, scrollable: find.byType(Scrollable).first);
      }
      if (target.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    Future<void> pack(int index) async {
      await tap('shop-shelf-toy-$index');
      await tap('shop-adventure-bundle-basket');
    }
    Future<void> reopen() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(game());
      await tester.pumpAndSettle();
    }

    await reopen();
    await tap('shop-start-bundles');
    expect(find.text('Набір 1 із 3'), findsOneWidget);
    await tap('shop-shelf-toy-2');
    expect(find.textContaining('обери іншу іграшку'), findsOneWidget);
    await pack(1);
    expect(find.text('Набір 1 із 3'), findsOneWidget);
    await pack(0);
    expect(find.text('Набір 2 із 3'), findsOneWidget);
    final snapshot = (await storage.getStringList(save))!;
    expect(snapshot[1], '7');
    final saved = jsonDecode(snapshot.last) as Map;
    expect(saved['bundles'], 1);
    expect(saved['visits'], 3);
    await reopen();
    await tap('shop-mode-listings');
    expect(key('shop-start-bundles'), findsNothing);
    await tap('shop-mode-play');
    await tap('shop-start-bundles');
    expect(find.text('Набір 2 із 3'), findsOneWidget);
    await pack(2);
    await pack(1);
    await pack(0);
    await pack(2);
    expect(key('shop-bundle-sticker'), findsOneWidget);
    await reopen();
    expect(key('shop-bundle-sticker'), findsOneWidget);
    expect(key('shop-start-bundles'), findsNothing);
    expect(listings, 0);
    expect(tester.takeException(), isNull);
  });
}
