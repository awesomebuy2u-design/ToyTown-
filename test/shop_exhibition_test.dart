import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toytown/main.dart';
import 'package:toytown/shop_exhibition.dart';
import 'package:toytown/shop_guest_order.dart';

void main() {
  Future<void> press(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 110);
    }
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
    expect(find.text('Обери гру для гостя'), findsOneWidget);
    expect(key('exhibit-night-order'), findsNothing);
    expect(find.textContaining('бракує фішки'), findsOneWidget);
    await press(tester, key('exhibit-box-0'));
    expect(find.textContaining('комплект неповний'), findsOneWidget);
    await press(tester, key('exhibit-box-2'));
    expect(find.text('Обери вигляд виставки'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await press(tester, find.text('Продовжити виставку'));
    expect(find.text('Обери вигляд виставки'), findsOneWidget);
    await press(tester, key('exhibit-branch-studio'));
    expect(find.text('Виставку відкрито!'), findsOneWidget);
    expect(find.text('Виставка в деталях'), findsWidgets);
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
    expect(find.text('Космос на полиці'), findsWidgets);
    expect(find.text('Виставку відкрито!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final prefs = SharedPreferencesAsync();
    expect(await prefs.getString(shopExhibitionKey('other')),
        '{"commission":true,"style":"studio","design":0,"open":true}');
    expect(await prefs.getStringList('toytown.shop.adventure.v1.custom'),
        ['1', '3', '.59', '0']);
  });

  testWidgets(
      'second mission explains shelf limits, resumes and saves the display',
      (tester) async {
    const first = '{"commission":true,"style":"studio","design":0,"open":true}';
    const another = '{"items":["train"],"open":false}';
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      shopExhibitionKey('ours'): first,
      shopGuestOrderKey('another'): another,
    });
    await tester.binding.setSurfaceSize(const Size(320, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget exhibition() => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.35)),
            child: child!,
          ),
          home: const ShopExhibition(
            scope: 'ours',
            hero: Icon(Icons.pets),
            backdrop: ColoredBox(color: Colors.indigo),
            petName: 'Крапка',
          ),
        );

    await tester.pumpWidget(exhibition());
    await tester.pumpAndSettle();
    await press(tester, key('exhibit-night-order'));
    expect(find.text('Ніч музеїв'), findsOneWidget);
    expect(find.text('Зайнято місць: 0 із 5'), findsOneWidget);
    await press(tester, key('night-item-train'));
    await press(tester, key('night-item-comet'));
    await press(tester, key('night-check'));
    expect(find.textContaining('потрібно 6 місць'), findsOneWidget);
    expect(key('night-complete'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ShopGuestOrder), findsNothing);
    expect(key('exhibit-night-order'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(exhibition());
    await tester.pumpAndSettle();
    await press(tester, key('exhibit-night-order'));
    expect(
        tester.widget<CheckboxListTile>(key('night-item-train')).value, isTrue);
    expect(
        tester.widget<CheckboxListTile>(key('night-item-comet')).value, isTrue);
    await press(tester, key('night-item-train'));
    await press(tester, key('night-item-rover'));
    await press(tester, key('night-check'));
    expect(key('night-complete'), findsOneWidget);
    expect(find.textContaining('Комета і Ровер'), findsOneWidget);
    await press(tester, find.byType(BackButton));
    await press(tester, key('exhibit-night-order'));
    expect(key('night-complete'), findsOneWidget);
    expect(find.textContaining('Комета і Ровер'), findsOneWidget);
    final prefs = SharedPreferencesAsync();
    expect(await prefs.getString(shopExhibitionKey('ours')), first);
    expect(await prefs.getString(shopGuestOrderKey('another')), another);
    expect(tester.takeException(), isNull);
  });
}
