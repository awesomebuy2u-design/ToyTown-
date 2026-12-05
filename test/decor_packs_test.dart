import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/decor_packs.dart';
import 'package:toytown/decor_room_art.dart';
import 'package:toytown/playroom.dart';
import 'package:toytown/main.dart';

void main() {
  testWidgets('adult preview changes room and light without a checkout', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(home: DecorPacksScreen(close: () => closed++)),
    );
    expect(find.text('Підводний світ'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('decor-preview-forest')));
    await tester.pumpAndSettle();
    expect(find.text('Казковий ліс'), findsNWidgets(2));
    expect(
      find.text('Ліхтарики, папороть і м’який зелений килим'),
      findsOneWidget,
    );
    final light = find.byKey(const ValueKey('decor-preview-lights'));
    await tester.ensureVisible(light);
    await tester.pump();
    await tester.tap(light);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(light).value, isTrue);
    expect(
      find.textContaining('Оплата й покупки ще не підключені'),
      findsOneWidget,
    );
    expect(find.text('Купити'), findsNothing);
    await tester.tap(find.byType(BackButton));
    expect(closed, 1);
  });

  testWidgets('fitting uses the family room and does not write changes', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final storage = SharedPreferencesAsync();
    const saveKey = 'toytown.playroom.v1';
    const savedRoom =
        '{"walls":"space","toy":"train","floorToys":{"train":[0.24,0.78]}}';
    await storage.setString(saveKey, savedRoom);
    await tester.binding.setSurfaceSize(const Size(360, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const petKey = ValueKey('family-preview-pet');
    await tester.pumpWidget(
      MaterialApp(
        home: DecorPacksScreen(
          close: () {},
          pet: const Icon(Icons.pets, key: petKey),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('decor-preview-forest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('decor-open-fitting')));
    await tester.pumpAndSettle();

    final scene = find.byKey(const ValueKey('playroom-scene'));
    final train = find.byKey(const ValueKey('playroom-floor-train'));
    final lamp = find.byKey(const ValueKey('playroom-lamp'));
    expect(find.text('Примірка декору'), findsOneWidget);
    expect(find.byKey(petKey), findsOneWidget);
    expect(train, findsOneWidget);
    final trainStart = tester.getCenter(train);
    final lampStart = tester.getCenter(lamp);
    DecorRoomPainter artwork() =>
        tester.widget<CustomPaint>(scene).painter! as DecorRoomPainter;
    expect(artwork().pack, DecorPack.forest);

    await tester.tap(find.byKey(const ValueKey('fitting-evening')));
    await tester.pumpAndSettle();
    expect(artwork().lights, isTrue);
    await tester.tap(find.byKey(const ValueKey('fitting-ocean')));
    await tester.pumpAndSettle();
    expect(artwork().pack, DecorPack.ocean);
    expect(tester.getCenter(train), trainStart);
    await tester.tap(find.byKey(const ValueKey('fitting-original')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CustomPaint>(scene).painter,
      isNot(isA<DecorRoomPainter>()),
    );
    await tester.drag(lamp, const Offset(68, -13));
    await tester.pumpAndSettle();
    expect(tester.getCenter(lamp).dx, greaterThan(lampStart.dx + 30));
    expect(await storage.getString(saveKey), savedRoom);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('decor-open-fitting')));
    await tester.pumpAndSettle();
    expect(tester.getCenter(lamp), lampStart);
    expect(tester.getCenter(train), trainStart);
    expect(artwork().pack, DecorPack.forest);
    expect(
      tester.widget<PlayroomScreen>(find.byType(PlayroomScreen)).onPlayWithToy,
      isNull,
    );
    expect(find.text('Купити'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the family entry does not show the adult gallery before sign-in',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const WorldScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-family')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Додатково'));
      await tester.pumpAndSettle();
      final entry = find.byKey(const ValueKey('world-decor-packs'));
      await tester.scrollUntilVisible(
        entry,
        170,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
      expect(find.byType(DecorPacksScreen), findsNothing);
    },
  );
}
