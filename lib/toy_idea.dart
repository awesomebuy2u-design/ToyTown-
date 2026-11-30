import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'listing.dart';

enum ToyIdeaFormat {
  gift('Подарувати'),
  exchange('Обміняти'),
  sale('Продати');

  const ToyIdeaFormat(this.label);
  final String label;
}

enum ToyIdeaCondition {
  used('Вживана'),
  newToy('Нова');

  const ToyIdeaCondition(this.label);
  final String label;

  String get listingValue => this == newToy ? 'new' : 'used';
}

class ToyIdea {
  const ToyIdea(
    this.title,
    this.format, {
    this.description = '',
    this.condition = ToyIdeaCondition.used,
    this.category,
    this.price,
  });

  final String title;
  final ToyIdeaFormat format;
  final String description;
  final ToyIdeaCondition condition;
  final String? category;
  final int? price;

  factory ToyIdea.fromMap(Map<String, dynamic> data) => ToyIdea(
    data['title'] as String,
    ToyIdeaFormat.values.asNameMap()[data['format']] ?? ToyIdeaFormat.gift,
    description: data['description'] as String? ?? '',
    condition: data['condition'] == 'new'
        ? ToyIdeaCondition.newToy
        : ToyIdeaCondition.used,
    category: toyCategories.contains(data['category'])
        ? data['category'] as String
        : null,
    price: data['format'] == 'sale' && data['price'] is int
        ? parseToySalePrice(data['price'].toString())
        : null,
  );

  Map<String, Object> toMap() => {
    'title': title,
    'format': format.name,
    'description': description,
    'condition': condition.listingValue,
    if (category != null) 'category': category!,
    if (format == ToyIdeaFormat.sale && price != null) 'price': price!,
  };
}

class ToyIdeaScreen extends StatefulWidget {
  const ToyIdeaScreen({
    super.key,
    required this.isSignedIn,
    required this.signIn,
    required this.openListing,
    this.openReview,
    this.initialFormat = ToyIdeaFormat.gift,
  });

  final bool Function() isSignedIn;
  final Future<void> Function() signIn;
  final Future<bool> Function(ToyIdea) openListing;
  final Future<void> Function()? openReview;
  final ToyIdeaFormat initialFormat;

  @override
  State<ToyIdeaScreen> createState() => _ToyIdeaScreenState();
}

class _ToyIdeaScreenState extends State<ToyIdeaScreen> {
  static const _storageKey = 'toytown.shop.toyIdea';
  final _storage = SharedPreferencesAsync();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  String? _category;
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  List<ToyIdea> _ideas = [];
  int? _selected;
  late ToyIdeaFormat _format = widget.initialFormat;
  ToyIdeaCondition _condition = ToyIdeaCondition.used;
  bool _loading = true;
  bool _busy = false;
  bool _submitted = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _storage.getString(_storageKey);
      if (!mounted || raw == null) return;
      final data = jsonDecode(raw);
      final entries = data is List ? data : [data];
      _ideas = entries
          .map((entry) => ToyIdea.fromMap(entry as Map<String, dynamic>))
          .toList();
    } catch (_) {
      if (mounted) _message = 'Не вдалося прочитати чернетку.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _edit(int? selection) {
    _form.currentState?.reset();
    _selected = selection;
    final idea = selection == null ? null : _ideas[selection];
    _title.text = idea?.title ?? '';
    _description.text = idea?.description ?? '';
    _price.text = idea?.price?.toString() ?? '';
    _category = idea?.category;
    _condition = idea?.condition ?? ToyIdeaCondition.used;
    _format = idea?.format ?? widget.initialFormat;
    _message = null;
    _submitted = false;
  }

  Future<void> _store(List<ToyIdea> ideas) => _storage.setString(
    _storageKey,
    jsonEncode(ideas.map((idea) => idea.toMap()).toList()),
  );

  Future<void> _save({bool continueToListing = false}) async {
    if (_busy) return;
    final valid = _form.currentState!.validate();
    final amount = _format == ToyIdeaFormat.sale
        ? parseToySalePrice(_price.text)
        : null;
    if (_title.text.trim().length < 2) {
      setState(() => _message = 'Вкажи назву іграшки.');
      return;
    }
    if (_format == ToyIdeaFormat.sale &&
        _price.text.trim().isNotEmpty &&
        amount == null) {
      setState(() => _message = 'Вкажи ціну в цілих гривнях.');
      return;
    }
    if (!valid) return;
    final idea = ToyIdea(
      _title.text.trim(),
      _format,
      description: _description.text.trim(),
      condition: _condition,
      category: _category,
      price: amount,
    );
    final index = _selected ?? _ideas.length;
    final updated = [..._ideas];
    if (_selected == null) {
      updated.add(idea);
    } else {
      updated[index] = idea;
    }
    setState(() {
      _busy = true;
      _message = null;
      _submitted = false;
    });
    try {
      await _store(updated);
      if (!mounted) return;
      _ideas = updated;
      _selected = index;
      _message = 'Чернетку збережено на цьому пристрої.';
      if (continueToListing) {
        if (!widget.isSignedIn()) {
          await widget.signIn();
        } else if (await widget.openListing(idea)) {
          if (!mounted) return;
          await _remove(index);
          if (mounted) {
            _submitted = true;
            _scroll.jumpTo(0);
          }
        }
      }
    } catch (_) {
      if (mounted) _message = 'Не вдалося завершити дію. Спробуйте ще раз.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(int index) async {
    final remaining = [..._ideas]..removeAt(index);
    await _store(remaining);
    if (!mounted) return;
    _ideas = remaining;
    _edit(null);
  }

  Future<void> _confirmRemove() async {
    final index = _selected;
    if (_busy || index == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Видалити цю чернетку?'),
        content: Text(_ideas[index].title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Назад'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Видалити'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _remove(index);
      if (mounted) _message = 'Чернетку видалено.';
    } catch (_) {
      if (mounted) _message = 'Не вдалося видалити чернетку.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Підготувати іграшку')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : Form(
            key: _form,
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(20),
              children: [
                if (_submitted) ...[
                  const Text('Оголошення очікує на схвалення дорослого.'),
                  if (widget.openReview != null)
                    TextButton.icon(
                      onPressed: _busy ? null : widget.openReview,
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Відкрити батьківську перевірку'),
                    ),
                  const SizedBox(height: 12),
                ],
                const Text(
                  'Запиши назву іграшки й обери, що хочеш із нею зробити.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('toy-idea-title'),
                  controller: _title,
                  enabled: !_busy,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Назва іграшки',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Вкажи назву іграшки.'
                      : null,
                ),
                TextFormField(
                  key: const ValueKey('toy-idea-description'),
                  controller: _description,
                  enabled: !_busy,
                  maxLength: 500,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Опис іграшки',
                    helperText:
                        'Лише про іграшку: комплектність або сліди використання.',
                    helperMaxLines: 2,
                    border: OutlineInputBorder(),
                  ),
                ),
                DropdownButtonFormField<String>(
                  key: ValueKey(('toy-idea-category', _selected)),
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Категорія'),
                  items: [
                    for (final category in toyCategories)
                      DropdownMenuItem(value: category, child: Text(category)),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _category = value),
                ),
                const SizedBox(height: 8),
                const Text('Стан іграшки'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final condition in ToyIdeaCondition.values)
                      ChoiceChip(
                        label: Text(condition.label),
                        selected: condition == _condition,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _condition = condition),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final format in ToyIdeaFormat.values)
                      ChoiceChip(
                        label: Text(format.label),
                        selected: format == _format,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _format = format),
                      ),
                  ],
                ),
                if (_format == ToyIdeaFormat.sale)
                  TextFormField(
                    key: const ValueKey('toy-idea-price'),
                    controller: _price,
                    enabled: !_busy,
                    maxLength: 10,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Ціна продажу, грн',
                    ),
                    validator: (value) =>
                        value != null &&
                            value.trim().isNotEmpty &&
                            parseToySalePrice(value) == null
                        ? 'Вкажи ціну в цілих гривнях.'
                        : null,
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Зберегти чернетку'),
                ),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _save(continueToListing: true),
                  child: Text(
                    widget.isSignedIn()
                        ? 'До оголошення'
                        : 'Увійти разом із дорослим',
                  ),
                ),
                if (_selected != null)
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _edit(null)),
                        child: const Text('Нова чернетка'),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _confirmRemove,
                        child: const Text('Видалити чернетку'),
                      ),
                    ],
                  ),
                if (_message != null)
                  Semantics(liveRegion: true, child: Text(_message!)),
                if (_ideas.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Чернетки',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (var index = 0; index < _ideas.length; index++)
                    ListTile(
                      key: ValueKey('toy-idea-$index'),
                      title: Text(_ideas[index].title),
                      subtitle: Text(_ideas[index].format.label),
                      selected: _selected == index,
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: _busy
                          ? null
                          : () {
                              setState(() => _edit(index));
                              _scroll.jumpTo(0);
                            },
                    ),
                ],
              ],
            ),
          ),
  );
}
