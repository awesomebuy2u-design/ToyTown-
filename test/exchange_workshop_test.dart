import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/exchange_proposal.dart';
import 'package:toytown/main.dart';
import 'package:toytown/listing.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding
            .instance.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('a guest can play and start a local exchange draft',
      (tester) async {
    await tester.pumpWidget(const ToyTownApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-family')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Підготувати іграшку до оголошення'));
    await tester.pumpAndSettle();
    final entry = find.byKey(const ValueKey('world-exchange-workshop'));
    await tester.scrollUntilVisible(entry, 150, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Автівка'));
    await tester.pumpAndSettle();
    expect(find.text('Пакунок готовий!'), findsOneWidget);
    await tester.tap(find.text('Розпакувати'));
    await tester.pumpAndSettle();
    expect(find.text('Порожня коробка'), findsOneWidget);

    final blocks = tester.getCenter(find.text('Кубики'));
    final box = tester.getCenter(find.text('Порожня коробка'));
    await tester.dragFrom(blocks, box - blocks);
    await tester.pumpAndSettle();
    expect(find.text('Пакунок готовий!'), findsOneWidget);

    final draftButton = find.text('Підготувати свою іграшку');
    await tester.ensureVisible(draftButton);
    await tester.tap(draftButton);
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsWidgets);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Обміняти'))
          .selected,
      isTrue,
    );
  });

  testWidgets(
      'exchange catalog forwards the selected listing to the adult gate',
      (tester) async {
    Listing? requested;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      body: CatalogScreen(
        readOnly: true,
        exchangeFirst: true,
        requestGuardianContact: (item) => requested = item,
        loadListings: () async => [
          Listing.fromMap(
              {'id': 'a', 'title': 'Потяг', 'deal_type': 'exchange'}),
          Listing.fromMap({'id': 'b', 'title': 'Кубики', 'deal_type': 'gift'}),
        ],
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Знайдено: 1'), findsOneWidget);
    expect(find.text('Кубики'), findsNothing);
    await tester.tap(find.text('Переглянути оголошення'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Попросити дорослого домовитися'));
    expect(requested?.id, 'a');
    expect(find.text('Обговорити обмін'), findsNothing);
  });

  testWidgets('proposal requires a second toy and a complete optional meeting',
      (
    tester,
  ) async {
    String? proposal;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
          builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async => proposal = await showDialog<String>(
                    context: context,
                    builder: (_) =>
                        const ExchangeProposalDialog(listingTitle: 'Потяг'),
                  ),
                  child: const Text('Відкрити'),
                ),
              )),
    ));
    await tester.tap(find.text('Відкрити'));
    await tester.pumpAndSettle();

    final submit = find.text('Надіслати пропозицію');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Заповніть це поле'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Конструктор');
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Виберіть майбутню дату й час.'), findsOneWidget);
    expect(proposal, isNull);

    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(proposal, contains('Іграшка з оголошення: Потяг'));
    expect(proposal, contains('Друга іграшка для обміну: Конструктор'));
  });
}
