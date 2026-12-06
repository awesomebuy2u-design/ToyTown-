import 'package:flutter/material.dart';

/// Separate, deliberately minimized title. Never copy the marketplace title
/// or description into a new public draft automatically.
class ListingSearchVisibilityScreen extends StatefulWidget {
  const ListingSearchVisibilityScreen({
    super.key,
    required this.load,
    required this.save,
  });

  final Future<String?> Function() load;
  final Future<void> Function(String? title) save;

  @override
  State<ListingSearchVisibilityScreen> createState() =>
      _ListingSearchVisibilityScreenState();
}

class _ListingSearchVisibilityScreenState
    extends State<ListingSearchVisibilityScreen> {
  final _editor = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _loading = true, _busy = false, _confirmed = false, _loaded = false;
  String? _current, _error;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loaded = await widget.load();
      if (!mounted) return;
      setState(() {
        _current = loaded;
        _loaded = true;
        _editor.text = loaded ?? '';
        _confirmed = false;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Налаштування публічного пошуку зараз недоступне. Нічого не змінено.';
          _loading = false;
        });
      }
    }
  }

  String _title(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  String? _validate(String? text) {
    final title = _title(text ?? '');
    if (title.characters.length < 3 || title.characters.length > 80) {
      return 'Введіть назву від 3 до 80 символів.';
    }
    if (RegExp(
      r'[@<>]|\b(?:https?|www)[:./]|(?:\d[\s()+-]*){7,}',
      caseSensitive: false,
    ).hasMatch(title)) {
      return 'Назва має бути без контактів і посилань.';
    }
    return null;
  }

  Future<void> _write({required bool remove}) async {
    if (_loading || _busy || (remove && _current == null)) return;
    if (!remove && (!_confirmed || _form.currentState?.validate() != true)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final title = remove ? null : _title(_editor.text);
      await widget.save(title);
      if (!mounted) return;
      setState(() {
        _current = title;
        _editor.text = title ?? '';
        _confirmed = false;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            remove
                ? 'Публічний показ вимкнено. Пошук може оновитися не одразу.'
                : 'Публічний показ увімкнено. Поява в Google не гарантується.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'Не вдалося зберегти. Перевірте назву й доступ дорослого та спробуйте ще раз.';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cannotLoad = !_loaded;
    return Scaffold(
      appBar: AppBar(title: const Text('Показ у вебпошуку')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Будь-хто зможе побачити окрему назву іграшки, ціну та позначку «б/у» без входу. Ім’я продавця, місто, фото й опис з оголошення не показуються.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Пишіть тільки про іграшку: без імен, адрес, контактів і посилань. Пошукові системи можуть зберігати копію сторінки деякий час після вимкнення.',
                  ),
                  const SizedBox(height: 16),
                  if (!cannotLoad) ...[
                    Text(
                      _current == null
                          ? 'Публічний показ вимкнено'
                          : 'Публічний показ увімкнено',
                    ),
                    const SizedBox(height: 8),
                    Form(
                      key: _form,
                      child: TextFormField(
                        key: const ValueKey('public-search-title'),
                        controller: _editor,
                        enabled: !_busy,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Окрема публічна назва іграшки',
                          hintText: 'Наприклад, дерев’яна залізниця',
                        ),
                        validator: _validate,
                      ),
                    ),
                    CheckboxListTile(
                      key: const ValueKey('public-search-consent'),
                      title: const Text(
                        'Погоджуюся на показ цих даних без входу',
                      ),
                      value: _confirmed,
                      contentPadding: EdgeInsets.zero,
                      onChanged: _busy
                          ? null
                          : (value) =>
                                setState(() => _confirmed = value == true),
                    ),
                    FilledButton(
                      key: const ValueKey('public-search-enable'),
                      onPressed: !_confirmed || _busy
                          ? null
                          : () => _write(remove: false),
                      child: Text(
                        _current == null
                            ? 'Увімкнути публічний показ'
                            : 'Оновити публічну назву',
                      ),
                    ),
                    if (_current != null)
                      OutlinedButton(
                        key: const ValueKey('public-search-disable'),
                        onPressed: _busy ? null : () => _write(remove: true),
                        child: const Text('Вимкнути публічний показ'),
                      ),
                  ],
                  if (_error case final error?) ...[
                    const SizedBox(height: 12),
                    Text(error, key: const ValueKey('public-search-error')),
                    if (cannotLoad)
                      TextButton(
                        onPressed: _read,
                        child: const Text('Спробувати знову'),
                      ),
                  ],
                ],
              ),
      ),
    );
  }
}
