import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/town_home_design.dart';
import 'package:toytown/town_section_colors.dart';
import 'package:toytown/toytown_world.dart';

void main() {
  test('each section has a unique surface and readable text and icon colors', () {
    double contrast(Color light, Color dark) =>
        (light.computeLuminance() + .05) / (dark.computeLuminance() + .05);
    expect(TownSection.values.map((s) => s.surface).toSet(),
        hasLength(TownSection.values.length));
    for (final section in TownSection.values) {
      expect(contrast(section.surface, section.ink), greaterThanOrEqualTo(4.5),
          reason: section.name);
      expect(contrast(Colors.white, section.accent), greaterThanOrEqualTo(3),
          reason: section.name);
    }
  });

  testWidgets('on a narrow screen the colorful cards still open familiar destinations',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var openedFair = false;
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => MediaQuery(
        data: MediaQuery.of(_).copyWith(textScaler: const TextScaler.linear(1.35),
          disableAnimations: true),
        child: child!,
      ),
      home: ToyTownWorld(openListings: () => openedFair = true, openParent: () {}),
    ));
    await tester.pumpAndSettle();
    final fair = find.byKey(const ValueKey('home-search'));
    final family = find.byKey(const ValueKey('home-family'));
    expect(tester.widget<TownHomeLink>(fair).section, TownSection.fair);
    expect(tester.widget<TownHomeLink>(family).section, TownSection.family);
    expect(find.text('Знайти іграшку'), findsOneWidget);
    await tester.tap(fair);
    expect(openedFair, isTrue);
    await tester.tap(find.byKey(const ValueKey('world-open-games')));
    await tester.pumpAndSettle();
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, TownSection.play.surface);
    expect(find.byType(ShopAdventureEntrance), findsOneWidget);
    final shop = find.byKey(const ValueKey('home-open-adventure'));
    await tester.ensureVisible(shop);
    await tester.pumpAndSettle();
    await tester.tap(shop);
    await tester.pumpAndSettle();
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, TownSection.shop.surface);
    expect(tester.takeException(), isNull);
  });
}
