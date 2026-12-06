import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart';
import 'package:toytown/visible_listings_refresh.dart';

void main() {
  final item = Listing.fromMap({
    'id': 'sold-toy',
    'title': 'Дерев’яний потяг',
    'status': 'approved',
    'deal_type': 'sale',
    'condition': 'used',
    'price': 350,
  });

  testWidgets('a completed sale disappears from already open child details',
      (tester) async {
    var available = true;
    var checks = 0;
    await tester.pumpWidget(MaterialApp(
        home: ListingDetails(
      item: item,
      canContact: false,
      readOnly: true,
      checkAvailability: () async {
        checks++;
        return available;
      },
    )));
    await tester.pumpAndSettle();
    expect(find.text(item.title), findsWidgets);
    expect(checks, 1);
    available = false;
    await tester.pump(VisibleListingsRefresh.interval);
    await tester.pumpAndSettle();
    expect(checks, 2);
    expect(find.text(item.title), findsNothing);
    expect(find.text('Ця іграшка більше недоступна.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('returning from another route rechecks immediately',
      (tester) async {
    var available = true;
    var checks = 0;
    await tester.pumpWidget(MaterialApp(
        home: ListingDetails(
      item: item,
      canContact: false,
      readOnly: true,
      checkAvailability: () async {
        checks++;
        return available;
      },
    )));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(ListingDetails));
    Navigator.of(context).push<void>(
      MaterialPageRoute(
          builder: (_) =>
              Scaffold(appBar: AppBar(title: const Text('Інший екран')))),
    );
    await tester.pumpAndSettle();
    available = false;
    await tester.pump(VisibleListingsRefresh.interval * 2);
    expect(checks, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(checks, 2);
    expect(find.text('Ця іграшка більше недоступна.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
