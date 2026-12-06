import 'dart:async';

import 'package:flutter/material.dart';

import 'town_home_design.dart';
import 'visible_listings_refresh.dart';

typedef ParentCounts = ({int listings, int exchanges});

ParentCounts parseParentCounts(Object? value) {
  if (value is! Map) throw const FormatException('Missing parent counts');
  final listings = value['listings'];
  final exchanges = value['exchanges'];
  if (listings is! int || listings < 0 || exchanges is! int || exchanges < 0) {
    throw const FormatException('Invalid parent counts');
  }
  return (listings: listings, exchanges: exchanges);
}

/// Only two aggregates ever reach this locked portion of the app.
class ParentInbox extends StatefulWidget {
  const ParentInbox({
    super.key,
    this.load,
    this.openReview,
    this.openAgreements,
  });

  final Future<ParentCounts> Function()? load;
  final VoidCallback? openReview;
  final VoidCallback? openAgreements;

  @override
  State<ParentInbox> createState() => _ParentInboxState();
}

class _ParentInboxState extends State<ParentInbox>
    with WidgetsBindingObserver, VisibleListingsRefresh<ParentInbox> {
  ParentCounts? counts;
  bool unavailable = false;
  int request = 0;

  @override
  bool get refreshVisibleListings => widget.load != null;

  @override
  void initState() {
    super.initState();
    unawaited(refreshListingVisibility());
  }

  @override
  Future<void> refreshListingVisibility() async {
    final load = widget.load;
    if (load == null) return;
    final revision = ++request;
    try {
      final result = await load().timeout(const Duration(seconds: 8));
      if (!mounted || revision != request) return;
      setState(() {
        counts = result;
        unavailable = false;
      });
    } catch (_) {
      if (!mounted || revision != request) return;
      setState(() {
        counts = null;
        unavailable = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.openReview != null)
        TownHomeLink(
          key: const ValueKey('family-approvals'),
          title: 'Погодити оголошення',
          icon: Icons.fact_check_outlined,
          tint: const Color(0xffded0f6),
          pendingCount: counts?.listings,
          onTap: widget.openReview,
        ),
      if (widget.openAgreements != null)
        TownHomeLink(
          key: const ValueKey('family-agreements'),
          title: 'Погодити обмін',
          icon: Icons.handshake_outlined,
          tint: const Color(0xffbce3d4),
          pendingCount: counts?.exchanges,
          onTap: widget.openAgreements,
        ),
      if (unavailable)
        TextButton.icon(
          onPressed: refreshListingVisibility,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Оновити лічильники'),
        ),
    ],
  );
}
