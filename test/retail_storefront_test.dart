import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/partner_catalog.dart';
import 'package:toytown/partner_comparison.dart';
import 'package:toytown/toytown_world.dart';

void main() {
  testWidgets('the new model uses its own photo and labeled partner link',
      (tester) async {
    final now = DateTime.utc(2026, 12, 4, 12);
    final offer = PartnerOffer(
        id: 'A',
        store: 'Перевірена мережа',
        title: 'Ракета',
        brand: 'Test',
        model: 'R-1',
        priceKopiykas: 89900,
        affiliateUrl: Uri.https('shop.example', '/toy'),
        imageUrl: Uri.https('image.example', '/rocket.png'),
        checkedAt: now,
        inStock: true);
    PartnerOffer? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: PartnerComparison(
      brand: 'Test',
      model: 'R-1',
      offers: [offer],
      allowedHosts: {'shop.example'},
      now: now,
      openOffer: (item) => selected = item,
    ))));
    expect(find.text('Така сама нова · від 899,00 грн'), findsOneWidget);
    expect(find.textContaining('може отримати комісію'), findsOneWidget);
    expect(find.byKey(const ValueKey('partner-offer-photo')), findsOneWidget);
    await tester.tap(find.text('Перевірена мережа'));
    expect(selected, same(offer));
  });

  testWidgets('the town has a separate route to network stores',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
        home: ToyTownWorld(
      openListings: () {},
      openParent: () {},
      openPartnerStores: () => opened++,
    )));
    await tester.tap(find.byKey(const ValueKey('home-family')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Додатково'));
    await tester.pumpAndSettle();
    final shops = find.byKey(const ValueKey('world-partner-stores'));
    await tester.scrollUntilVisible(shops, 180,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(shops);
    await tester.pump();
    await tester.tap(shops);
    expect(opened, 1);
  });
}
