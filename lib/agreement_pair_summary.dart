import 'package:flutter/material.dart';

import 'exchange_pair.dart';
import 'listing.dart';

typedef AgreementToy = ({String id, String familyId, String title});
typedef AgreementToyLoader = Future<Listing?> Function(AgreementToy toy);

/// Reads the structured note written by 1.0.85+. All older notes stay as text.
/// Family IDs always come from the protected agreement, never from the note.
class AgreementPairReference {
  const AgreementPairReference({required this.wanted, required this.offered});
  final AgreementToy wanted, offered;
  static final _id =
      RegExp(r'^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$');

  static AgreementPairReference? fromRow(Map<String, dynamic> row) {
    final note = row['note'];
    if (note is! String) return null;
    final lines = note.split('\n');
    const wantedLabel = 'Хочу отримати: ';
    const offeredLabel = 'Пропоную натомість: ';
    const idLabel = 'ID запропонованого оголошення: ';
    if (lines.length != 3 ||
        !lines[0].startsWith(wantedLabel) ||
        !lines[1].startsWith(offeredLabel) ||
        !lines[2].startsWith(idLabel)) {
      return null;
    }
    final offeredId = lines[2].substring(idLabel.length);
    final offeredTitle = lines[1].substring(offeredLabel.length).trim();
    final wantedTitle = lines[0].substring(wantedLabel.length).trim();
    final wantedId = row['listing_id'];
    final receiver = row['receiver_family'];
    final proposer = row['proposer_family'];
    if (wantedId is! String ||
        receiver is! String ||
        proposer is! String ||
        !_id.hasMatch(wantedId) ||
        !_id.hasMatch(offeredId) ||
        !_id.hasMatch(receiver) ||
        !_id.hasMatch(proposer) ||
        wantedId == offeredId ||
        receiver == proposer ||
        wantedTitle.isEmpty ||
        offeredTitle.isEmpty) return null;
    return AgreementPairReference(
      wanted: (id: wantedId, familyId: receiver, title: wantedTitle),
      offered: (id: offeredId, familyId: proposer, title: offeredTitle),
    );
  }
}

class AgreementPairSummary extends StatefulWidget {
  const AgreementPairSummary({
    super.key,
    required this.reference,
    required this.outgoing,
    required this.showPhotos,
    required this.loadToy,
    required this.signPhoto,
  });

  final AgreementPairReference reference;
  final bool outgoing, showPhotos;
  final AgreementToyLoader loadToy;
  final ExchangePhotoLoader signPhoto;

  @override
  State<AgreementPairSummary> createState() => _AgreementPairSummaryState();
}

class _AgreementPairSummaryState extends State<AgreementPairSummary> {
  late Future<ExchangePair>? photos = _load();

  @override
  void didUpdateWidget(covariant AgreementPairSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showPhotos != widget.showPhotos ||
        oldWidget.reference.wanted != widget.reference.wanted ||
        oldWidget.reference.offered != widget.reference.offered) {
      photos = _load();
    }
  }

  Future<ExchangePair> _load() async {
    final reference = widget.reference;
    if (!widget.showPhotos) return _fallback(reference);
    final resolved = await Future.wait([
      _get(reference.wanted),
      _get(reference.offered),
    ]);
    return ExchangePair(wanted: resolved[0], offered: resolved[1]);
  }

  Future<Listing> _get(AgreementToy toy) async {
    try {
      final current = await widget.loadToy(toy);
      if (current != null &&
          current.id == toy.id &&
          current.status == 'approved' &&
          exchangeTitle(current.title) == toy.title) return current;
    } catch (_) {
      // A hidden or withdrawn photo must not prevent review of the agreement.
    }
    return _label(toy);
  }

  Listing _label(AgreementToy toy) => Listing.fromMap({
        'id': toy.id,
        'title': toy.title,
      });

  ExchangePair _fallback(AgreementPairReference reference) => ExchangePair(
      wanted: _label(reference.wanted), offered: _label(reference.offered));

  @override
  Widget build(BuildContext context) {
    // A new future must not briefly reuse the old published photos when closing a deal.
    if (!widget.showPhotos)
      return _preview(context, _fallback(widget.reference));
    return FutureBuilder<ExchangePair>(
      future: photos,
      builder: (context, snap) => _preview(
          context,
          snap.connectionState == ConnectionState.done && snap.hasData
              ? snap.data!
              : _fallback(widget.reference)),
    );
  }

  Widget _preview(BuildContext context, ExchangePair pair) =>
      ExchangePairPreview(
        wanted: widget.outgoing ? pair.wanted : pair.offered,
        offered: widget.outgoing ? pair.offered : pair.wanted,
        wantedHeading: 'Ви отримуєте',
        offeredHeading: 'Ви віддаєте',
        signPhoto: widget.signPhoto,
        animate: false,
      );
}
