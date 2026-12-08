import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/agreement_pair_summary.dart';
import 'package:toytown/exchange_pair.dart';
import 'package:toytown/listing.dart';

const wantedId = '00000000-0000-4000-8000-000000000031';
const offeredId = '00000000-0000-4000-8000-000000000032';
const receivingFamily = '00000000-0000-4000-8000-000000000041';
const proposingFamily = '00000000-0000-4000-8000-000000000042';

Listing toy(String id, String title, {String status = 'approved'}) =>
    Listing.fromMap(
        {'id': id, 'title': title, 'status': status, 'photo_path': '$id.png'});

final Map<String, dynamic> row = {
  'listing_id': wantedId,
  'proposer_family': proposingFamily,
  'receiver_family': receivingFamily,
  'note': ExchangePair(
    wanted: toy(wantedId, 'Потяг\nіз вагонами'),
    offered: toy(offeredId, 'Настільна гра'),
  ).note,
};

void main() {
  test('new summaries bind both family IDs, not arbitrary text', () {
    final ref = AgreementPairReference.fromRow(row)!;
    expect(ref.wanted,
        (id: wantedId, familyId: receivingFamily, title: 'Потяг із вагонами'));
    expect(ref.offered,
        (id: offeredId, familyId: proposingFamily, title: 'Настільна гра'));
    expect(
        AgreementPairReference.fromRow({...row, 'note': 'Стара домовленість'}),
        isNull);
    expect(
        AgreementPairReference.fromRow(
            {...row, 'note': '${row['note']}\nконтакт'}),
        isNull);
    expect(AgreementPairReference.fromRow({...row, 'listing_id': offeredId}),
        isNull);
  });

  testWidgets(
      'both families see the correct give and receive labels and photos',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final ref = AgreementPairReference.fromRow(row)!;
    final requests = <AgreementToy>[];
    final photos = <String>{};
    Widget screen(bool outgoing, {bool active = true}) => MaterialApp(
          home: Scaffold(
              body: Padding(
            padding: const EdgeInsets.all(16),
            child: AgreementPairSummary(
              reference: ref,
              outgoing: outgoing,
              showPhotos: active,
              loadToy: (toyRow) async {
                requests.add(toyRow);
                return toy(toyRow.id, toyRow.title);
              },
              signPhoto: (path) async {
                photos.add(path);
                return '';
              },
            ),
          )),
        );

    final receive = find.byKey(const ValueKey('swap-wanted-card'));
    final give = find.byKey(const ValueKey('swap-offered-card'));
    void expectTitle(Finder card, String text) => expect(
        find.descendant(of: card, matching: find.text(text)), findsOneWidget);

    await tester.pumpWidget(screen(false));
    await tester.pumpAndSettle();
    expectTitle(receive, 'Ви отримуєте');
    expectTitle(receive, 'Настільна гра');
    expectTitle(give, 'Ви віддаєте');
    expectTitle(give, 'Потяг із вагонами');
    expect(photos, {'$offeredId.png', '$wantedId.png'});
    expect(requests, [ref.wanted, ref.offered]);

    await tester.pumpWidget(screen(true));
    await tester.pumpAndSettle();
    expectTitle(receive, 'Потяг із вагонами');
    expectTitle(give, 'Настільна гра');

    photos.clear();
    requests.clear();
    await tester.pumpWidget(screen(true, active: false));
    await tester.pumpAndSettle();
    expectTitle(receive, 'Потяг із вагонами');
    expectTitle(give, 'Настільна гра');
    expect(photos, isEmpty);
    expect(requests, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a withdrawn or mismatched item never issues a signed-photo request',
      (tester) async {
    final ref = AgreementPairReference.fromRow(row)!;
    var signatures = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: AgreementPairSummary(
      reference: ref,
      outgoing: true,
      showPhotos: true,
      loadToy: (entry) async => entry.id == wantedId
          ? toy(wantedId, entry.title, status: 'archived')
          : toy(offeredId, 'Зовсім інша річ'),
      signPhoto: (_) async {
        signatures++;
        return '';
      },
    ))));
    await tester.pumpAndSettle();
    expect(signatures, 0);
    expect(find.text('Потяг із вагонами'), findsOneWidget);
    expect(find.text('Настільна гра'), findsOneWidget);
  });
}
