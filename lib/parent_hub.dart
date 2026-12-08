import 'package:flutter/material.dart';

import 'listing.dart';

class ParentHub extends StatelessWidget {
  const ParentHub({
    super.key,
    required this.addListing,
    required this.open,
    required this.more,
  });

  final VoidCallback addListing;
  final ValueChanged<int> open;
  final VoidCallback more;

  @override
  Widget build(BuildContext context) => ListView(
        key: const ValueKey('parent-hub'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          FilledButton.icon(
            key: const ValueKey('parent-add-listing'),
            onPressed: addListing,
            icon: const Icon(Icons.add),
            label: const Text('Додати оголошення'),
          ),
          const SizedBox(height: 6),
          const Text('Продаж, обмін або дарування'),
          const SizedBox(height: 18),
          for (final section in const [
            (1, 'Мої оголошення', Icons.inventory_2_outlined),
            (2, 'На перевірці', Icons.fact_check_outlined),
            (5, 'Повідомлення', Icons.chat_bubble_outline),
            (6, 'Угоди й обміни', Icons.handshake_outlined),
          ])
            ListTile(
              key: ValueKey('parent-section-${section.$1}'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(section.$3),
              title: Text(section.$2),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(section.$1),
            ),
          const Divider(),
          ListTile(
            key: const ValueKey('parent-more'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.more_horiz),
            title: const Text('Інші розділи'),
            trailing: const Icon(Icons.chevron_right),
            onTap: more,
          ),
        ],
      );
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
