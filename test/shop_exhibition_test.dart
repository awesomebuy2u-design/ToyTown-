import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toytown/main.dart';
import 'package:toytown/shop_exhibition.dart';

void main() {
  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder key(String key) => find.byKey(ValueKey(key));

  testWidgets('from Play: inspect, explain, choose studio, open and reopen',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'toytown.shop.adventure.v1.guest': ['1', '0', '.59', '0']
    });
    await tester.binding.setSurfaceSize(const Size(345, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ToyTownApp());
    await tester.pumpAndSettle();
    await press(tester, key('world-open-games'));
    await press(tester, find.text('Перша виставка'));
    expect(find.text('Знайди гру для гостя'), findsOneWidget);
    await press(tester, key('exhibit-inspect-0'));
    expect(find.textContaining('бракує фішки'), findsOneWidget);
    await press(tester, key('exhibit-recommend'));
    expect(find.textContaining('комплект неповний'), findsOneWidget);
    await press(tester, key('exhibit-inspect-2'));
    await press(tester, key('exhibit-recommend'));
    await press(tester, key('exhibit-branch-studio'));
    expect(find.text('Підготуй експозицію'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await press(tester, find.text('Продовжити виставку'));
    expect(find.text('Підготуй експозицію'), findsOneWidget);
    expect(tester.widget<FilledButton>(key('exhibit-open')).onPressed, isNull);
    await press(tester, key('exhibit-design-1'));
    await press(tester, key('exhibit-open'));
    expect(find.text('Виставку відкрито!'), findsOneWidget);
    expect(find.text('Іграшки в об’єктиві'), findsWidgets);
    await press(tester, key('exhibit-back'));
    await press(tester, find.text('Переглянути виставку'));
    expect(find.text('Виставку відкрито!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'theme branch builds a different display and preserves other rooms',
      (tester) async {
    final storage = InMemorySharedPreferencesAsync.withData({
      shopExhibitionKey('custom'): '{"commission":true}',
      shopExhibitionKey('other'):
          '{"commission":true,"style":"studio","design":0,"open":true}',
      'toytown.shop.adventure.v1.custom': ['1', '3', '.59', '0'],
    });
    SharedPreferencesAsyncPlatform.instance = storage;
    await tester.binding.setSurfaceSize(const Size(320, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            disableAnimations: true, textScaler: const TextScaler.linear(1.35)),
        child: child!,
      ),
      home: const ShopExhibition(
          hero: Icon(Icons.pets_rounded),
          backdrop: ColoredBox(color: Colors.brown),
          petName: 'Фокс',
          scope: 'custom'),
    ));
    await tester.pumpAndSettle();
    await press(tester, key('exhibit-branch-gallery'));
    expect(find.textContaining('Обери тему'), findsOneWidget);
    await press(tester, key('exhibit-design-0'));
    await press(tester, key('exhibit-open'));
    expect(find.text('Космос на полиці'), findsWidgets);
    expect(find.text('Виставку відкрито!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final prefs = SharedPreferencesAsync();
    expect(await prefs.getString(shopExhibitionKey('other')),
        '{"commission":true,"style":"studio","design":0,"open":true}');
    expect(await prefs.getStringList('toytown.shop.adventure.v1.custom'),
        ['1', '3', '.59', '0']);
  });
}
