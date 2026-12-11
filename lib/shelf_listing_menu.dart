import 'package:flutter/material.dart';

enum ShelfListingDeal {
  sale('Продати', Icons.sell_outlined, Color(0xffeee0f5)),
  exchange('Обміняти', Icons.swap_horiz_rounded, Color(0xffd8f0e4)),
  gift('Подарувати', Icons.card_giftcard, Color(0xffffe7b2));

  const ShelfListingDeal(this.action, this.icon, this.color);

  final String action;
  final IconData icon;
  final Color color;

  static ShelfListingDeal? forLabel(String? label) =>
      switch (label?.trim().toLowerCase()) {
        'продам' || 'продаж' || 'продати' => sale,
        'обміняю' || 'обмін' || 'обміняти' => exchange,
        'дарую' || 'дарування' || 'подарую' || 'подарувати' => gift,
        _ => null,
      };
}

Future<ShelfListingDeal?> chooseShelfListingDeal(
  BuildContext context,
  int shelf,
  String label,
) {
  final preset = ShelfListingDeal.forLabel(label);
  return showModalBottomSheet<ShelfListingDeal>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('shelf-listing-menu'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label.trim().isEmpty
                  ? 'Полиця ${shelf + 1}'
                  : 'Полиця ${shelf + 1} · $label',
            ),
            const SizedBox(height: 4),
            Text(
              'Додати оголошення',
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (preset == null)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Що хочеш зробити з іграшкою?'),
              ),
            for (final deal
                in preset == null ? ShelfListingDeal.values : [preset])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: FilledButton.icon(
                  key: ValueKey('shelf-listing-${deal.name}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: deal.color,
                    foregroundColor: const Color(0xff292139),
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => Navigator.of(sheetContext).pop(deal),
                  icon: Icon(deal.icon),
                  label: Text(deal.action),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('Скасувати'),
            ),
          ],
        ),
      ),
    ),
  );
}
