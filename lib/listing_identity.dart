import 'package:flutter/material.dart';

typedef ToyIdentity = ({String brand, String model});

/// Suggest only an explicit LEGO set number in an unambiguous product title.
ToyIdentity? suggestToyIdentity(String title) {
  final value = title.trim().toLowerCase();
  if (!RegExp(r'^(?:конструктор\s+)?(?:lego|лего)(?:\s|®|$)').hasMatch(value) ||
      RegExp(
        r'аналог|сумісн|копі[яї]|підробк|compatible|реплік|у стилі|не lego|не лего|детал|інструкц|без набору',
      ).hasMatch(value)) {
    return null;
  }
  final patterns = [
    RegExp(r'\(\s*([0-9]{5})\s*\)'),
    RegExp(
      r'(?:артикул|арт\.?|модель|№)\s*[:#]?\s*([0-9]{5})(?![0-9a-zа-яіїєґ-])',
    ),
  ];
  final numbers = patterns
      .expand((pattern) => pattern.allMatches(value).map((m) => m[1]!))
      .toSet();
  return numbers.length == 1 ? (brand: 'LEGO', model: numbers.single) : null;
}

class ToyIdentityFields extends StatelessWidget {
  const ToyIdentityFields({
    super.key,
    required this.title,
    required this.brand,
    required this.model,
    this.enabled = true,
  });
  final ValueNotifier<TextEditingValue> title;
  final TextEditingController brand, model;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Шукай бренд і артикул на коробці або на етикетці іграшки. Не копіюй штрихкод чи код продавця. Якщо не знаєш, пропусти.',
      ),
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('listing-brand'),
        controller: brand,
        enabled: enabled,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Бренд',
          hintText: 'Наприклад, LEGO',
          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
        ),
      ),
      const SizedBox(height: 6),
      TextField(
        key: const ValueKey('listing-model'),
        controller: model,
        enabled: enabled,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Артикул виробника',
          hintText: 'Наприклад, 60312',
          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
        ),
      ),
      ListenableBuilder(
        listenable: Listenable.merge([title, brand, model]),
        builder: (context, _) {
          final suggestion = suggestToyIdentity(title.value.text);
          if (suggestion == null ||
              brand.text.trim().isNotEmpty ||
              model.text.trim().isNotEmpty) {
            return const SizedBox.shrink();
          }
          return Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const ValueKey('suggest-listing-identity'),
              onPressed: enabled
                  ? () {
                      brand.text = suggestion.brand;
                      model.text = suggestion.model;
                    }
                  : null,
              icon: const Icon(Icons.edit_outlined),
              label: Text(
                'Взяти з назви: ${suggestion.brand} ${suggestion.model}',
              ),
            ),
          );
        },
      ),
    ],
  );
}

class ToyIdentityEditor extends StatefulWidget {
  const ToyIdentityEditor({
    super.key,
    required this.title,
    required this.initial,
    required this.save,
  });
  final String title;
  final ToyIdentity initial;
  final Future<void> Function(ToyIdentity identity) save;

  @override
  State<ToyIdentityEditor> createState() => _ToyIdentityEditorState();
}

class _ToyIdentityEditorState extends State<ToyIdentityEditor> {
  late final title = ValueNotifier(TextEditingValue(text: widget.title));
  late final brand = TextEditingController(text: widget.initial.brand);
  late final model = TextEditingController(text: widget.initial.model);
  bool saving = false;
  bool failed = false;

  Future<void> submit() async {
    if (saving) return;
    final result = (brand: brand.text.trim(), model: model.text.trim());
    setState(() {
      saving = true;
      failed = false;
    });
    try {
      await widget.save(result);
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted)
        setState(() {
          saving = false;
          failed = true;
        });
    }
  }

  @override
  void dispose() {
    title.dispose();
    brand.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Бренд і артикул')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          ToyIdentityFields(
            title: title,
            brand: brand,
            model: model,
            enabled: !saving,
          ),
          const SizedBox(height: 8),
          if (failed)
            const Text(
              'Не вдалося зберегти. Перевір дані або відкрий кабінет батьків ще раз.',
            ),
          FilledButton(
            key: const ValueKey('save-listing-identity'),
            onPressed: saving ? null : submit,
            child: Text(saving ? 'Збереження…' : 'Зберегти бренд і артикул'),
          ),
        ],
      ),
    ),
  );
}
