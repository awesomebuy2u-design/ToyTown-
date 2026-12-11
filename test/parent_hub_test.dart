import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart' show CatalogScreen;
import 'package:toytown/parent_hub.dart';

const publish = ValueKey('parent-listing-publish');
const field = ValueKey('parent-listing-title');
const city = ValueKey('parent-listing-city');
const price = ValueKey('parent-listing-price');

Widget fixture(
        Future<ParentPublishResult> Function(ParentListingInput) submit) =>
    MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                  body: ParentHub(
                      addListing: () => Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                                builder: (_) => ParentListingForm(
                                      prefillCity: () async => 'Полтава',
                                      validCity: (value) async =>
                                          value == 'Полтава',
                                      publish: submit,
                                    )),
                          ),
                      open: (_) {},
                      more: () {}),
                )));

Future<void> press(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'a narrow parent dashboard opens a quick sale with a prefilled city',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final seen = <ParentListingInput>[];
    await tester.pumpWidget(fixture((input) async {
      seen.add(input);
      return ParentPublishResult.published;
    }));
    expect(find.text('Додати оголошення').hitTestable(), findsOneWidget);
    await press(tester, find.byKey(const ValueKey('parent-add-listing')));
    await press(tester, find.byKey(const ValueKey('parent-deal-sale')));
    expect(
        tester.widget<TextField>(find.byKey(city)).controller!.text, 'Полтава');
    await tester.enterText(find.byKey(field), 'Конструктор');
    await press(tester, find.byKey(publish));
    expect(seen, isEmpty);
    expect(find.text('Вкажіть додатну ціну в цілих гривнях.'), findsOneWidget);
    await tester.enterText(find.byKey(price), '240');
    await press(tester, find.byKey(publish));
    final saved = seen.single.draft('id', 'family');
    expect(saved['price'], 240);
    expect(saved['status'], 'pending');
    expect(saved['city'], 'Полтава');
    expect(find.byKey(const ValueKey('parent-hub')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'other goods can be exchanged and retries reuse exactly one draft',
      (tester) async {
    final seen = <ParentListingInput>[];
    await tester.pumpWidget(fixture((input) async {
      seen.add(input);
      return seen.length == 1
          ? ParentPublishResult.pending
          : ParentPublishResult.published;
    }));
    await press(tester, find.byKey(const ValueKey('parent-add-listing')));
    await press(tester, find.byKey(const ValueKey('parent-deal-exchange')));
    expect(find.byKey(price), findsNothing);
    await tester.enterText(find.byKey(field), 'Дитячі ковзани');
    await press(tester, find.text('Інші іграшки'));
    await press(tester, find.text(otherPropertyCategory).last);
    await press(tester, find.byKey(publish));
    expect(find.textContaining('Вона не опублікована.'), findsOneWidget);
    await press(tester, find.byKey(publish));
    expect(seen.length, 2);
    expect(identical(seen[0], seen[1]), isTrue);
    expect(seen.first.draft('id', 'family')['category'], otherPropertyCategory);
    expect(seen.first.draft('id', 'family')['price'], isNull);
  });

  testWidgets(
      'gifts require only the title and a settlement, not a street address',
      (tester) async {
    final seen = <ParentListingInput>[];
    await tester.pumpWidget(fixture((input) async {
      seen.add(input);
      return ParentPublishResult.published;
    }));
    await press(tester, find.byKey(const ValueKey('parent-add-listing')));
    await press(tester, find.byKey(const ValueKey('parent-deal-gift')));
    await tester.enterText(find.byKey(field), 'Лялька');
    await tester.enterText(find.byKey(city), 'Полтава, вул. Тестова 10');
    await press(tester, find.byKey(publish));
    expect(seen, isEmpty);
    expect(find.text('Укажіть населений пункт України без адреси.'),
        findsOneWidget);
    await tester.enterText(find.byKey(city), 'Полтава');
    await press(tester, find.byKey(publish));
    expect(seen.single.deal, ParentDeal.gift);
  });

  testWidgets('adult approvals are first and each card opens its type of toy', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 690));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final steps = <int>[];
    final deals = <ParentDeal>[];
    final items = [
      for (final (kind, title) in const [('gift', 'Пазл'), ('sale', 'Машинка'), ('exchange', 'Потяг')])
        Listing.fromMap({'id': kind, 'title': title, 'deal_type': kind, 'price': 100}),
    ];
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.35)),
        child: child!,
      ),
      home: Builder(builder: (context) => Scaffold(body: ParentHub(
        addListing: () {}, open: steps.add, more: () {},
        browseDeal: (deal) {
          deals.add(deal);
          Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => Scaffold(
            appBar: AppBar(), body: CatalogScreen(readOnly: true, initialDealType: deal.code, loadListings: () async => items),
          )));
        },
      ))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('parent-section-2')));
    await tester.tap(find.byKey(const ValueKey('parent-section-6')));
    expect(steps, [2, 6]);
    for (final (deal, title) in const [(ParentDeal.exchange, 'Потяг'),
        (ParentDeal.gift, 'Пазл'), (ParentDeal.sale, 'Машинка')]) {
      final tile = find.byKey(ValueKey('parent-browse-${deal.code}'));
      if (tile.evaluate().isEmpty) {
        await tester.scrollUntilVisible(tile, 100, scrollable: find.byType(Scrollable).first);
      }
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(deals.last, deal);
      for (final other in items) {
        expect(find.text(other.title), other.title == title ? findsOneWidget : findsNothing);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('non-toys stay out of the child-facing toy catalog',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CatalogScreen(
      readOnly: true,
      loadListings: () async => [
        Listing.fromMap({'id': '1', 'title': 'Дерев’яний потяг'}),
        Listing.fromMap(
            {'id': '2', 'title': 'Ковзани', 'category': otherPropertyCategory}),
      ],
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Дерев’яний потяг'), findsOneWidget);
    expect(find.text('Ковзани'), findsNothing);
  });
}
