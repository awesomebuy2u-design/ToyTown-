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
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _title.text = data['title'] as String;
      _format =
          ToyIdeaFormat.values.asNameMap()[data['format']] ??
          ToyIdeaFormat.gift;
    } catch (_) {
      if (mounted) _message = 'Не вдалося прочитати чернетку.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({bool continueToListing = false}) async {
    if (_busy || !_form.currentState!.validate()) return;
    final idea = ToyIdea(_title.text.trim(), _format);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _storage.setString(
        _storageKey,
        jsonEncode({'title': idea.title, 'format': idea.format.name}),
      );
      if (!mounted) return;
      _message = 'Чернетку збережено на цьому пристрої.';
      if (continueToListing) {
        if (!widget.isSignedIn()) {
          await widget.signIn();
        } else if (await widget.openListing(idea)) {
          if (!mounted) return;
          _title.clear();
          _format = ToyIdeaFormat.gift;
          _message = 'Оголошення очікує на схвалення дорослого.';
          await _storage.remove(_storageKey);
        }
      }
    } catch (_) {
      if (mounted) _message = 'Не вдалося завершити дію. Спробуйте ще раз.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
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
                if (_message != null)
                  Semantics(liveRegion: true, child: Text(_message!)),
              ],
            ),
          ),
  );
}
