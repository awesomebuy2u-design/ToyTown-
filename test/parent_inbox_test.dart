import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/parent_inbox.dart';

void main() {
  test('parses exactly two typed totals', () {
    expect(parseParentCounts({'listings': 1, 'exchanges': 2}), (
      listings: 1,
      exchanges: 2,
    ));
    expect(() => parseParentCounts({'listings': 0}), throwsFormatException);
  });

  testWidgets('shows separate badges before opening either protected section', (
    tester,
  ) async {
    var count = (listings: 2, exchanges: 1);
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ParentInbox(
              load: () async => count,
              openReview: () {
                opened = true;
                Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const Text('PIN')),
                );
              },
              openAgreements: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final listing = find.byKey(const ValueKey('family-approvals'));
    final exchange = find.byKey(const ValueKey('family-agreements'));
    expect(
      find.descendant(of: listing, matching: find.text('2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: exchange, matching: find.text('1')),
      findsOneWidget,
    );
    expect(opened, isFalse);
    await tester.tap(listing);
    await tester.pumpAndSettle();
    expect(find.text('PIN'), findsOneWidget);
    count = (listings: 0, exchanges: 1);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: listing, matching: find.byType(Badge)),
      findsNothing,
    );
    expect(
      find.descendant(of: exchange, matching: find.byType(Badge)),
      findsOneWidget,
    );
  });
}
