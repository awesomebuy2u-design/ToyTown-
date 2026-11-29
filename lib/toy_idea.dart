import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ToyIdeaFormat {
  gift('Подарувати'),
  exchange('Обміняти'),
  sale('Продати');

  const ToyIdeaFormat(this.label);
  final String label;
}

class ToyIdea {
  const ToyIdea(this.title, this.format);

  final String title;
  final ToyIdeaFormat format;

  factory ToyIdea.fromMap(Map<String, dynamic> data) => ToyIdea(
    data['title'] as String,
    ToyIdeaFormat.values.asNameMap()[data['format']] ?? ToyIdeaFormat.gift,
  );

  Map<String, String> toMap() => {'title': title, 'format': format.name};
}

class ToyIdeaScreen extends StatefulWidget {
  const ToyIdeaScreen({
    super.key,
    required this.isSignedIn,
    required this.signIn,
    required this.openListing,
  });

  final bool Function() isSignedIn;
  final Future<void> Function() signIn;
  final Future<bool> Function(ToyIdea) openListing;

  @override
  State<ToyIdeaScreen> createState() => _ToyIdeaScreenState();
}

class _ToyIdeaScreenState extends State<ToyIdeaScreen> {
  static const _storageKey = 'toytown.shop.toyIdea';
  final _storage = SharedPreferencesAsync();
  final _title = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  List<ToyIdea> _ideas = [];
  int? _selected;
  ToyIdeaFormat _format = ToyIdeaFormat.gift;
  bool _loading = true;
  bool _busy = false;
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
    _format = idea?.format ?? ToyIdeaFormat.gift;
    _message = null;
  }

  Future<void> _store(List<ToyIdea> ideas) => _storage.setString(
    _storageKey,
    jsonEncode(ideas.map((idea) => idea.toMap()).toList()),
  );

  Future<void> _save({bool continueToListing = false}) async {
    if (_busy || !_form.currentState!.validate()) return;
    final idea = ToyIdea(_title.text.trim(), _format);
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
          if (mounted) _message = 'Оголошення очікує на схвалення дорослого.';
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
                const Text(
                  'Запиши назву іграшки й обери, що хочеш із нею зробити.',
                ),
                const SizedBox(height: 16),
                TextFormField(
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
