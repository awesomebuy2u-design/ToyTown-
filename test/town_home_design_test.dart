import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/toytown_world.dart';

void main() {
  testWidgets('on a small phone play, search and parent actions are separate',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var searches = 0, reviews = 0, agreements = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: const TextScaler.linear(1.45),
        ),
        child: child!,
      ),
      home: ToyTownWorld(
        openListings: () => searches++,
        openParent: () {},
        openReview: () async {
          reviews++;
        },
        openAgreements: () => agreements++,
      ),
    ));
    await tester.pumpAndSettle();
    Finder key(String value) => find.byKey(ValueKey(value));
    Future<void> tap(String value) async {
      expect(key(value).hitTestable(), findsOneWidget);
      await tester.tap(key(value));
      await tester.pumpAndSettle();
    }

    for (final id in ['world-open-games', 'home-search', 'home-family']) {
      expect(key(id).hitTestable(), findsOneWidget);
    }
    expect(find.byType(NavigationBar), findsNothing);
    expect(key('family-agreements'), findsNothing);
    await tap('home-search');
    expect(searches, 1);
    await tap('world-open-games');
    expect(key('world-games-heading'), findsOneWidget);
    expect(key('family-agreements'), findsNothing);
    await tap('home-open-adventure');
    expect(find.byType(ShopAdventure), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(key('world-games-heading'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap('home-family');
    await tap('family-agreements');
    await tap('family-approvals');
    expect(agreements, 1);
    expect(reviews, 1);
    expect(key('home-open-adventure'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
