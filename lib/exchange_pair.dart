import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'listing.dart';

typedef ExchangePhotoLoader = Future<String> Function(String);

class ExchangePair {
  const ExchangePair({required this.wanted, required this.offered});

  final Listing wanted, offered;

  String get note => [
        'Хочу отримати: ${exchangeTitle(wanted.title)}',
        'Пропоную натомість: ${exchangeTitle(offered.title)}',
        'ID запропонованого оголошення: ${offered.id}',
      ].join('\n');
}

String exchangeTitle(String title) => String.fromCharCodes(
    title.trim().replaceAll(RegExp(r'\s+'), ' ').runes.take(90));

class ExchangePairDialog extends StatefulWidget {
  const ExchangePairDialog({
    super.key,
    required this.wanted,
    required this.loadOwnToys,
    required this.signPhoto,
  });

  final Listing wanted;
  final Future<List<Listing>> Function() loadOwnToys;
  final ExchangePhotoLoader signPhoto;

  @override
  State<ExchangePairDialog> createState() => _ExchangePairDialogState();
}

class _ExchangePairDialogState extends State<ExchangePairDialog> {
  Listing? offered;
  late Future<List<Listing>> own = widget.loadOwnToys();
  String filter = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        title: const Text('Запропонувати обмін'),
        content: SizedBox(
          width: 460,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ExchangePairPreview(
              wanted: widget.wanted,
              offered: offered,
              signPhoto: widget.signPhoto,
            ),
            const SizedBox(height: 14),
            const Text('Обери свою іграшку'),
            const SizedBox(height: 6),
            FutureBuilder<List<Listing>>(
              future: own,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator(
                      key: ValueKey('swap-loading'));
                }
                if (snapshot.hasError) {
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Не вдалося завантажити твої іграшки.'),
                        TextButton(
                            onPressed: () => setState(() {
                                  offered = null;
                                  own = widget.loadOwnToys();
                                }),
                            child: const Text('Повторити')),
                      ]);
                }
                final toys = (snapshot.data ?? const <Listing>[])
                    .where((item) =>
                        item.id != widget.wanted.id &&
                        item.status == 'approved')
                    .toList(growable: false);
                if (toys.isEmpty) {
                  return const Text(
                      'Поки немає опублікованих іграшок. Додай іграшку й дочекайся схвалення дорослого.');
                }
                final matches = toys
                    .where((item) => item.title.toLowerCase().contains(filter))
                    .toList(growable: false);
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (toys.length > 4)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: TextField(
                            key: const ValueKey('swap-find-my-toy'),
                            onChanged: (text) => setState(
                                () => filter = text.trim().toLowerCase()),
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search_rounded),
                              labelText: 'Знайти серед своїх',
                            ),
                          ),
                        ),
                      if (matches.isEmpty)
                        const Text('За цією назвою нічого не знайдено.')
                      else
                        SizedBox(
                          height: math.min(204, matches.length * 62.0),
                          child: ListView.builder(
                            primary: false,
                            itemExtent: 62,
                            itemCount: matches.length,
                            itemBuilder: (context, index) {
                              final item = matches[index];
                              final selected = item.id == offered?.id;
                              return ListTile(
                                key: ValueKey('swap-own-${item.id}'),
                                selected: selected,
                                contentPadding:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                leading: SizedBox.square(
                                    dimension: 44,
                                    child: _SwapPhoto(
                                        key: ValueKey(item.id),
                                        item: item,
                                        signPhoto: widget.signPhoto)),
                                title: Text(item.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                trailing: Icon(selected
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked),
                                onTap: () => setState(() => offered = item),
                              );
                            },
                          ),
                        ),
                    ]);
              },
            ),
            const SizedBox(height: 6),
            const Text('Пропозицію може надіслати лише дорослий після PIN.'),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Назад')),
          FilledButton(
            key: const ValueKey('swap-continue'),
            onPressed: offered == null
                ? null
                : () => Navigator.pop(context,
                    ExchangePair(wanted: widget.wanted, offered: offered!)),
            child: const Text('Показати дорослому'),
          ),
        ],
      );
}

/// The cards always stay in the same order: wanted left, offered right.
/// Only the exchange cue moves, so a child cannot mistake which toy is theirs.
class ExchangePairPreview extends StatelessWidget {
  const ExchangePairPreview({
    super.key,
    required this.wanted,
    required this.offered,
    required this.signPhoto,
    this.wantedHeading = 'Хочу отримати',
    this.offeredHeading = 'Віддаю',
    this.animate = true,
  });

  final Listing wanted;
  final Listing? offered;
  final ExchangePhotoLoader signPhoto;
  final String wantedHeading, offeredHeading;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final reduce = !animate || MediaQuery.disableAnimationsOf(context);
    final palette = Theme.of(context).colorScheme;
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
          child: _SwapCard(
              key: const ValueKey('swap-wanted-card'),
              heading: wantedHeading,
              item: wanted,
              signPhoto: signPhoto)),
      const SizedBox(width: 5),
      Semantics(
        label: 'Обмін',
        child: TweenAnimationBuilder<double>(
          key: ValueKey('swap-motion-${offered?.id}-$reduce'),
          tween: Tween(begin: reduce || offered == null ? 1.0 : 0.0, end: 1.0),
          duration: reduce ? Duration.zero : const Duration(milliseconds: 650),
          child: ExcludeSemantics(
              child: CircleAvatar(
            radius: 18,
            backgroundColor: palette.primaryContainer,
            foregroundColor: palette.onPrimaryContainer,
            child: const Icon(Icons.swap_horiz_rounded, size: 24),
          )),
          builder: (context, t, child) => Transform.translate(
            key: const ValueKey('swap-motion-cue'),
            offset: Offset(math.sin(t * math.pi * 2) * 5, 0),
            child: Transform.scale(
                scale: 1 + math.sin(t * math.pi) * .18, child: child),
          ),
        ),
      ),
      const SizedBox(width: 5),
      Expanded(
          child: _SwapCard(
              key: const ValueKey('swap-offered-card'),
              heading: offeredHeading,
              item: offered,
              signPhoto: signPhoto)),
    ]);
  }
}

class _SwapCard extends StatelessWidget {
  const _SwapCard(
      {super.key,
      required this.heading,
      required this.item,
      required this.signPhoto});
  final String heading;
  final Listing? item;
  final ExchangePhotoLoader signPhoto;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(heading,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          SizedBox(
              height: 74,
              child: _SwapPhoto(
                  key: ValueKey((item?.id, item?.photoPath)),
                  item: item,
                  signPhoto: signPhoto)),
          const SizedBox(height: 4),
          Text(item?.title ?? 'Обери нижче',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ]),
      );
}

class _SwapPhoto extends StatefulWidget {
  const _SwapPhoto({super.key, required this.item, required this.signPhoto});
  final Listing? item;
  final ExchangePhotoLoader signPhoto;

  @override
  State<_SwapPhoto> createState() => _SwapPhotoState();
}

class _SwapPhotoState extends State<_SwapPhoto> {
  late final Future<String>? url = switch (widget.item?.photoPath) {
    final String path when path.isNotEmpty =>
      Future.sync(() => widget.signPhoto(path)),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
        child: Icon(widget.item == null
            ? Icons.add_a_photo_outlined
            : Icons.toys_outlined));
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: FutureBuilder<String>(
          future: url,
          builder: (context, snap) {
            if (!snap.hasData || snap.data!.isEmpty) return fallback;
            return Image.network(snap.data!,
                fit: BoxFit.contain,
                semanticLabel: 'Фото: ${widget.item!.title}',
                errorBuilder: (_, __, ___) => fallback);
          },
        ),
      ),
    );
  }
}

class ExchangePairReview extends StatefulWidget {
  const ExchangePairReview({
    super.key,
    required this.pair,
    required this.signPhoto,
    required this.send,
    required this.close,
  });

  final ExchangePair pair;
  final ExchangePhotoLoader signPhoto;
  final Future<void> Function() send;
  final VoidCallback close;

  @override
  State<ExchangePairReview> createState() => _ExchangePairReviewState();
}

class _ExchangePairReviewState extends State<ExchangePairReview> {
  bool busy = false, sent = false, failed = false;

  Future<void> submit() async {
    if (busy || sent) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await widget.send();
      if (mounted) setState(() => sent = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            leading: CloseButton(onPressed: widget.close),
            title: const Text('Перевірити обмін')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            ExchangePairPreview(
                wanted: widget.pair.wanted,
                offered: widget.pair.offered,
                signPhoto: widget.signPhoto),
            const SizedBox(height: 16),
            Text(sent
                ? 'Пропозицію надіслано. Інша родина побачить її в угодах.'
                : 'Перевірте обидві іграшки. Пропозицію буде надіслано лише після вашого підтвердження.'),
            if (failed)
              const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                      'Не вдалося підтвердити надсилання. Перевірте доступність іграшок і розділ «Угоди».')),
            const SizedBox(height: 14),
            if (sent)
              FilledButton(onPressed: widget.close, child: const Text('Готово'))
            else
              FilledButton(
                key: const ValueKey('swap-send-adult'),
                onPressed: busy || failed ? null : submit,
                child: Text(busy ? 'Надсилання…' : 'Надіслати пропозицію'),
              ),
          ]),
        ))),
      );
}
