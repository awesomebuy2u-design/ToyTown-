import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/playroom.dart';
import 'package:toytown/toytown_world.dart';
import 'package:toytown/world_art.dart';

void main() {
  testWidgets('capybara stays selected after dressing and reopening',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final app = MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    );

    Future<void> press(Finder target) async {
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, 145,
            scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> openPlay() async =>
        press(find.byKey(const ValueKey('world-open-games')));
    Future<void> openPet() async =>
        press(find.byKey(const ValueKey('game-pet')));
    Finder species(String name) => find.widgetWithText(ChoiceChip, name);
    bool selected(String name) =>
        tester.widget<ChoiceChip>(species(name)).selected;

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await openPlay();
    await openPet();
    await press(find.widgetWithText(ChoiceChip, 'Капібара'));
    expect(selected('Капібара'), isTrue);
    await press(find.text('Кораловий одяг'));
    final wardrobe = find.byKey(const ValueKey('wardrobe-preview'));
    expect(tester.widget<PetPortrait>(wardrobe).kind, 'capybara');
    expect(tester.widget<PetPortrait>(wardrobe).outfit, 'coral');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await openPlay();
    await press(find.byKey(const ValueKey('world-open-playroom')));
    expect(find.byType(PlayroomScreen), findsOneWidget);
    final pet = find.descendant(
      of: find.byKey(const ValueKey('playroom-pet')),
      matching: find.byType(PetPortrait),
    );
    expect(tester.widget<PetPortrait>(pet).kind, 'capybara');
    expect(tester.widget<PetPortrait>(pet).outfit, 'coral');
    expect(find.byType(PetFloorContact), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await openPet();
    await press(find.widgetWithText(ChoiceChip, '🐱 Котик'));
    expect(selected('🐱 Котик'), isTrue);
    await press(find.widgetWithText(ChoiceChip, 'Капібара'));
    expect(selected('Капібара'), isTrue);
    expect(tester.takeException(), isNull);
  });
}
