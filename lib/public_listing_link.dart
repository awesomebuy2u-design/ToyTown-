import 'package:flutter/material.dart';

import 'visible_listings_refresh.dart';

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// Android's Flutter embedding supplies the scheme URI on cold launch, but
/// Flutter's Navigator integration supplies its path on a running app.
String? publicListingIdFromRoute(String? route) {
  final uri = route == null ? null : Uri.tryParse(route);
  if (uri == null ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.pathSegments.length != 1 ||
      uri.path.endsWith('/')) {
    return null;
  }
  final supported =
      uri.scheme == 'toytown' &&
      uri.host == 'listing' &&
      uri.userInfo.isEmpty &&
      !uri.hasPort;
  final pathOnly =
      !uri.hasScheme && !uri.hasAuthority && uri.path.startsWith('/');
  if (!supported && !pathOnly) return null;
  final id = uri.pathSegments.single;
  return _uuid.hasMatch(id) && uri.path == '/$id' ? id.toLowerCase() : null;
}

/// An allowlisted projection. No raw marketplace row is needed for this
/// screen, even once the viewer has logged into the app.
class PublicLinkedToy {
  const PublicLinkedToy({
    required this.id,
    required this.title,
    required this.price,
  });
  final String id, title;
  final int price;

  static PublicLinkedToy? fromRpc(Object? result, String expectedId) {
    if (result is! List || result.length != 1 || result.single is! Map) {
      return null;
    }
    final row = result.single as Map;
    final amount = row['price'];
    final title = row['title'];
    if (row['id'] != expectedId ||
        row['condition'] != 'used' ||
        title is! String ||
        title.trim().isEmpty ||
        title.characters.length > 80 ||
        amount is! num ||
        !amount.isFinite ||
        amount <= 0 ||
        amount > 2147483647 ||
        amount.toInt() != amount) {
      return null;
    }
    return PublicLinkedToy(id: expectedId, title: title, price: amount.toInt());
  }
}

class PublicListingLinkScreen extends StatefulWidget {
  const PublicListingLinkScreen({
    super.key,
    required this.load,
    required this.onContact,
    this.close,
    this.adult = false,
    this.autoRefresh = false,
  });

  final Future<PublicLinkedToy?> Function() load;
  final ValueChanged<PublicLinkedToy> onContact;
  final VoidCallback? close;
  final bool adult, autoRefresh;

  @override
  State<PublicListingLinkScreen> createState() =>
      _PublicListingLinkScreenState();
}

class _PublicListingLinkScreenState extends State<PublicListingLinkScreen>
    with WidgetsBindingObserver, VisibleListingsRefresh<PublicListingLinkScreen> {
  late Future<PublicLinkedToy?> _toy = widget.load();

  @override
  bool get refreshVisibleListings => widget.autoRefresh;
  @override
  Future<void> refreshListingVisibility() async {
    final update = widget.load();
    setState(() => _toy = update);
    try { await update; } catch (_) { /* The screen shows its retry state. */ }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: widget.close == null
          ? null
          : BackButton(onPressed: widget.close),
      title: const Text('Іграшка з вебпошуку'),
    ),
    body: SafeArea(
      child: FutureBuilder<PublicLinkedToy?>(
        future: _toy,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final item = snapshot.data;
          if (snapshot.hasError || item == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snapshot.hasError
                          ? 'Не вдалося завантажити оголошення.'
                          : 'Це оголошення більше недоступне у вебпошуку.',
                    ),
                    if (snapshot.hasError)
                      TextButton(
                        onPressed: () => setState(() => _toy = widget.load()),
                        child: const Text('Спробувати знову'),
                      ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                item.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text('${item.price} грн · Вживана (б/у)'),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const ValueKey('public-toy-contact'),
                onPressed: () => widget.onContact(item),
                icon: Icon(
                  widget.adult
                      ? Icons.chat_bubble_outline
                      : Icons.family_restroom,
                ),
                label: Text(
                  widget.adult
                      ? 'Написати родині'
                      : 'Попросити дорослого домовитися',
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
