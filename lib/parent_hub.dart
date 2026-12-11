import 'package:flutter/material.dart';

import 'listing.dart';

class ParentHub extends StatelessWidget {
  const ParentHub({super.key, required this.addListing, required this.open,
    required this.more, this.browseDeal});

  final VoidCallback addListing, more;
  final ValueChanged<int> open;
  final ValueChanged<ParentDeal>? browseDeal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final browse = browseDeal;
    return ListView(
      key: const ValueKey('parent-hub'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text('Потрібна ваша згода', style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        const Text('Дитина готує оголошення. Ви підтверджуєте публікацію та угоди.'),
        const SizedBox(height: 10),
        _approvalCard(2, 'Підтвердити публікацію', 'Оголошення на перевірці',
          Icons.fact_check_outlined, const Color(0xffffedd1), const Color(0xff472d10)),
        const SizedBox(height: 8),
        _approvalCard(6, 'Угоди й обміни', 'Пропозиції та підтвердження передачі',
          Icons.handshake_outlined, const Color(0xffe5e0fa), const Color(0xff382060)),
        if (browse != null) ...[
          const SizedBox(height: 20),
          Text('Знайти іграшку', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (context, constraints) {
            final compact = constraints.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 265;
            const options = [
              (ParentDeal.exchange, 'Обмін', Icons.swap_horiz_rounded,
                Color(0xffe2dafc), Color(0xff382060)),
              (ParentDeal.gift, 'Дарування', Icons.redeem_rounded,
                Color(0xffc8f0dd), Color(0xff113f34)),
              (ParentDeal.sale, 'Купівля', Icons.shopping_bag_outlined,
                Color(0xffccecff), Color(0xff113b5f)),
            ];
            return Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (deal, label, icon, surface, ink) in options)
                SizedBox(width: compact ? constraints.maxWidth : (constraints.maxWidth - 12) / 3,
                  child: Material(color: surface, borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(key: ValueKey('parent-browse-${deal.code}'),
                      onTap: () => browse(deal),
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 11),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          ExcludeSemantics(child: Icon(icon, color: ink)),
                          const SizedBox(height: 3),
                          Text(label, textAlign: TextAlign.center,
                            style: theme.textTheme.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w800)),
                        ])),
                    ),
                  ),
                ),
            ]);
          }),
        ],
        const SizedBox(height: 12),
        Align(alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(key: const ValueKey('parent-add-listing'),
            onPressed: addListing, icon: const Icon(Icons.add), label: const Text('Додати оголошення'))),
        ExpansionTile(key: const ValueKey('parent-manage'), tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.folder_open_outlined), title: const Text('Оголошення й повідомлення'),
          children: [
            for (final (index, label, icon) in const [
              (1, 'Мої оголошення', Icons.inventory_2_outlined),
              (5, 'Повідомлення', Icons.chat_bubble_outline),
            ])
              ListTile(key: ValueKey('parent-section-$index'), leading: Icon(icon),
                title: Text(label), trailing: const Icon(Icons.chevron_right), onTap: () => open(index)),
          ]),
        ListTile(key: const ValueKey('parent-more'), contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.more_horiz), title: const Text('Інші розділи'),
          trailing: const Icon(Icons.chevron_right), onTap: more),
      ],
    );
  }

  Widget _approvalCard(int index, String title, String subtitle, IconData icon, Color surface, Color ink) =>
    Material(color: surface, borderRadius: BorderRadius.circular(16), clipBehavior: Clip.antiAlias,
      child: ListTile(key: ValueKey('parent-section-$index'), leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right),
        textColor: ink, iconColor: ink, onTap: () => open(index)));
}

enum ParentDeal {
  sale('sale', 'Продаж'),
  exchange('exchange', 'Обмін'),
  gift('gift', 'Дарування');

  const ParentDeal(this.code, this.label);
  final String code, label;
}

const otherPropertyCategory = 'Інші речі';

class ParentListingInput {
  const ParentListingInput({
    required this.title,
    required this.city,
    required this.category,
    required this.deal,
    required this.price,
    required this.description,
    required this.condition,
  });
  final String title, city, category, description, condition;
  final ParentDeal deal;
  final int? price;

  Map<String, Object?> draft(String id, String familyId) => {
        'id': id,
        'family_id': familyId,
        'title': title,
        'city': city,
        'category': category,
        'description': description,
        'condition': condition,
        'deal_type': deal.code,
        'price': deal == ParentDeal.sale ? price : null,
        'status': 'pending',
      };
}

/// A draft is confirmed only by the separately authenticated parent endpoint.
/// On a failed confirmation the caller can retry the same draft, not create another.
enum ParentPublishResult { published, pending }

class ParentListingForm extends StatefulWidget {
  const ParentListingForm({
    super.key,
    required this.prefillCity,
    required this.validCity,
    required this.publish,
  });

  final Future<String?> Function() prefillCity;
  final Future<bool> Function(String) validCity;
  final Future<ParentPublishResult> Function(ParentListingInput) publish;

  @override
  State<ParentListingForm> createState() => _ParentListingFormState();
}

class _ParentListingFormState extends State<ParentListingForm> {
  final title = TextEditingController(), city = TextEditingController();
  final price = TextEditingController(), description = TextEditingController();
  ParentDeal? deal;
  String category = 'Інше', condition = 'used';
  bool busy = false, pending = false, more = false, cityEdited = false;
  String? error;
  ParentListingInput? attempted;

  @override
  void initState() {
    super.initState();
    prefill();
  }

  Future<void> prefill() async {
    try {
      final value = await widget.prefillCity();
      if (mounted &&
          !cityEdited &&
          !busy &&
          attempted == null &&
          value != null) {
        city.text = value;
      }
    } catch (_) {
      // The parent can type the settlement if profile prefill fails.
    }
  }

  Future<void> submit() async {
    if (busy) return;
    final selected = deal;
    final headline = title.text.trim();
    final settlement = city.text.trim();
    final amount =
        selected == ParentDeal.sale ? parseToySalePrice(price.text) : null;
    String? validation;
    if (selected == null) {
      validation = 'Оберіть продаж, обмін або дарування.';
    } else if (headline.length < 2) {
      validation = 'Вкажіть назву речі.';
    } else if (settlement.isEmpty) {
      validation = 'Вкажіть місто або село.';
    } else if (selected == ParentDeal.sale && amount == null) {
      validation = 'Вкажіть додатну ціну в цілих гривнях.';
    }
    if (validation != null || selected == null) {
      setState(() => error = validation);
      return;
    }
    final input = attempted ??
        ParentListingInput(
          title: headline,
          city: settlement,
          category: category,
          deal: selected,
          price: amount,
          description: description.text.trim(),
          condition: condition,
        );
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (attempted == null && !await widget.validCity(input.city)) {
        if (mounted)
          setState(() => error = 'Укажіть населений пункт України без адреси.');
        return;
      }
      if (!mounted) return;
      attempted = input;
      final result = await widget.publish(input);
      if (!mounted) return;
      if (result == ParentPublishResult.published) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        pending = true;
        error =
            'Чернетку збережено. Вона не опублікована. Повторіть підтвердження або відкрийте «На перевірці».';
      });
    } on FormatException catch (invalid) {
      if (mounted)
        setState(() {
          error = invalid.message;
          attempted = null;
        });
    } catch (_) {
      if (mounted)
        setState(() => error =
            'Не вдалося завершити публікацію. Перевірте інтернет і повторіть.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    for (final controller in [title, city, price, description]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editable = !busy && attempted == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Нове оголошення')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Wrap(spacing: 8, children: [
            for (final option in ParentDeal.values)
              ChoiceChip(
                key: ValueKey('parent-deal-${option.code}'),
                label: Text(option.label),
                selected: deal == option,
                onSelected:
                    editable ? (_) => setState(() => deal = option) : null,
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('parent-listing-title'),
            controller: title,
            enabled: editable,
            maxLength: 80,
            decoration: const InputDecoration(
                labelText: 'Назва речі',
                border: OutlineInputBorder(),
                counterText: ''),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: category,
            decoration: const InputDecoration(
                labelText: 'Категорія', border: OutlineInputBorder()),
            items: [
              for (final value in [...toyCategories, otherPropertyCategory])
                DropdownMenuItem(
                    value: value,
                    child: Text(value == 'Інше' ? 'Інші іграшки' : value)),
            ],
            onChanged: editable
                ? (value) {
                    if (value != null) setState(() => category = value);
                  }
                : null,
          ),
          if (deal == ParentDeal.sale) ...[
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('parent-listing-price'),
              controller: price,
              enabled: editable,
              keyboardType: TextInputType.number,
              maxLength: 10,
              decoration: const InputDecoration(
                  labelText: 'Ціна, грн',
                  border: OutlineInputBorder(),
                  counterText: ''),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('parent-listing-city'),
            controller: city,
            enabled: editable,
            onChanged: (_) => cityEdited = true,
            maxLength: 100,
            decoration: const InputDecoration(
                labelText: 'Місто або село',
                border: OutlineInputBorder(),
                counterText: ''),
          ),
          TextButton.icon(
            onPressed: () => setState(() => more = !more),
            icon: Icon(more ? Icons.expand_less : Icons.expand_more),
            label: const Text('Опис і стан (необов’язково)'),
          ),
          if (more) ...[
            TextField(
              controller: description,
              enabled: editable,
              maxLines: 3,
              maxLength: 1000,
              decoration: const InputDecoration(
                  labelText: 'Опис', border: OutlineInputBorder()),
            ),
            DropdownButtonFormField<String>(
              initialValue: condition,
              decoration: const InputDecoration(labelText: 'Стан'),
              items: const [
                DropdownMenuItem(value: 'used', child: Text('Вживана річ')),
                DropdownMenuItem(value: 'new', child: Text('Нова річ')),
              ],
              onChanged: editable
                  ? (value) {
                      if (value != null) setState(() => condition = value);
                    }
                  : null,
            ),
            const SizedBox(height: 10),
          ],
          const Text('Не вказуйте адресу, контакти або дані дитини.'),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                  liveRegion: true,
                  child: Text(error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
            ),
          const SizedBox(height: 10),
          FilledButton(
            key: const ValueKey('parent-listing-publish'),
            onPressed: busy ? null : submit,
            child: Text(busy
                ? 'Зачекайте…'
                : pending
                    ? 'Повторити підтвердження'
                    : 'Опублікувати'),
          ),
        ],
      ),
    );
  }
}
