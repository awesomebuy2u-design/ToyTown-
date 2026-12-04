import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/toytown_world.dart';

void main() {
  testWidgets(
      'at 320 px the illustrated first screen opens its three clear destinations',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var visits = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(1.4)),
          child: child!),
      home: ToyTownWorld(openListings: () => visits++, openParent: () {}),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-open-adventure')).hitTestable(),
        findsOneWidget);
    final fair = find.byKey(const ValueKey('home-trail-fair'));
    final shop = find.byKey(const ValueKey('home-trail-shop'));
    final games = find.byKey(const ValueKey('world-open-games'));
    for (final target in [fair, shop, games]) {
      expect(target.hitTestable(), findsOneWidget);
    }
    await tester.tap(fair);
    expect(visits, 1);
    await tester.tap(shop);
    await tester.pumpAndSettle();
    expect(find.byType(ShopAdventure), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(games);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('world-games-heading')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
