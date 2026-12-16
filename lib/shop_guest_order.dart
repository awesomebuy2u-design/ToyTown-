import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dimensional_toy.dart';
import 'shop_pet_performance.dart';

String shopGuestOrderKey(String scope) => 'toytown.shop.night-museum.v1.$scope';

enum _Exhibit {
  rover(
      'Ровер', 'Рухається', 3, Icons.directions_car_rounded, Color(0xff65bda5)),
  train('Паровоз', 'Рухається', 4, Icons.train_rounded, Color(0xfff0ac6f)),
  comet('Комета', 'Світиться', 2, Icons.auto_awesome, Color(0xffaa96ed)),
  lighthouse(
      'Маяк', 'Світиться', 3, Icons.lightbulb_rounded, Color(0xffffcf72));

  const _Exhibit(this.title, this.trait, this.size, this.icon, this.color);
  final String title, trait;
  final int size;
  final IconData icon;
  final Color color;
}

String? _problem(List<_Exhibit> pair) {
  if (pair.length != 2) return 'Обери два експонати.';
  if (pair[0].trait == pair[1].trait) {
    return 'Потрібен один експонат, що рухається, і один, що світиться.';
  }
  final used = pair.fold(0, (total, item) => total + item.size);
  if (used > 5) {
    return 'Разом потрібно $used місць, а на полиці лише 5. Спробуй менший експонат.';
  }
  return null;
}

class _Progress {
  const _Progress([this.selected = const [], this.open = false]);
  final List<_Exhibit> selected;
  final bool open;

  factory _Progress.decode(String? raw) {
    if (raw == null) return const _Progress();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['items'] is! List)
        return const _Progress();
      final selected = {
        for (final key in decoded['items'] as List)
          if (_Exhibit.values.asNameMap()[key] case final item?) item,
      }.take(2).toList(growable: false);
      return _Progress(
          selected, decoded['open'] == true && _problem(selected) == null);
    } on FormatException {
      return const _Progress();
    }
  }

  String encode() => jsonEncode({
        'items': selected.map((item) => item.name).toList(),
        'open': open,
      });
}

/// A private game mission. No account writes, real photos or ads.
class ShopGuestOrder extends StatefulWidget {
  const ShopGuestOrder({
    super.key,
    required this.scope,
    required this.hero,
    required this.backdrop,
    required this.petName,
    required this.onReturn,
  });

  final String scope, petName;
  final Widget hero, backdrop;
  final VoidCallback onReturn;

  @override
  State<ShopGuestOrder> createState() => _ShopGuestOrderState();
}

class _ShopGuestOrderState extends State<ShopGuestOrder> {
  final _storage = SharedPreferencesAsync();
  final _scroll = ScrollController(keepScrollOffset: false);
  late final _key = shopGuestOrderKey(widget.scope);
  _Progress _progress = const _Progress();
  bool _loading = true,
      _loadFailed = false,
      _writing = false,
      _celebrate = false;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final value = _Progress.decode(await _storage.getString(_key));
      if (mounted)
        setState(() {
          _progress = value;
          _loading = false;
          _loadFailed = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
    }
  }

  Future<void> _save(_Progress next) async {
    if (_writing) return;
    setState(() {
      _writing = true;
      _feedback = null;
    });
    try {
      await _storage.setString(_key, next.encode());
      if (mounted && next.open && _scroll.hasClients) _scroll.jumpTo(0);
      if (mounted)
        setState(() {
          _progress = next;
          _celebrate = next.open;
        });
    } catch (_) {
      if (mounted)
        setState(() => _feedback = 'Не вдалося зберегти. Спробуй ще раз.');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  void _toggle(_Exhibit item) {
    if (_writing || _progress.open) return;
    final items = List.of(_progress.selected);
    if (!items.remove(item)) {
      if (items.length == 2) {
        setState(() => _feedback = 'Спочатку зніми один з обраних експонатів.');
        return;
      }
      items.add(item);
    }
    _save(_Progress(items));
  }

  void _check() {
    final hint = _problem(_progress.selected);
    if (hint != null) {
      setState(() => _feedback = hint);
    } else {
      _save(_Progress(_progress.selected, true));
    }
  }

  Widget _display() {
    final animate = _celebrate && !MediaQuery.disableAnimationsOf(context);
    return AspectRatio(
      aspectRatio: 1.48,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          return Stack(fit: StackFit.expand, children: [
            widget.backdrop,
            const DecoratedBox(
                decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x99231758), Color(0x00825dde)]),
            )),
            Positioned(
                left: w * .16,
                right: w * .16,
                bottom: h * .30,
                height: h * .15,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                  color: const Color(0xff685095),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: const Color(0xffeed2a5), width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x8843196c), blurRadius: 12)
                  ],
                ))),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: animate ? 0 : 1, end: 1),
              duration:
                  animate ? const Duration(milliseconds: 740) : Duration.zero,
              curve: Curves.easeInOutCubic,
              builder: (_, position, hero) => Stack(children: [
                for (var i = 0; i < _progress.selected.length; i++)
                  Positioned(
                    left: w * (i == 0 ? .28 : .53) - w * .12 * (1 - position),
                    bottom: h * (.13 + .29 * position),
                    width: w * .19,
                    height: h * .27,
                    child: DimensionalToy(
                      icon: _progress.selected[i].icon,
                      color: _progress.selected[i].color,
                      label: _progress.selected[i].title,
                      animated: false,
                    ),
                  ),
                Positioned(
                    left: w * (.05 + .65 * position),
                    bottom: h * .035,
                    width: w * .24,
                    height: h * .36,
                    child: hero!),
              ]),
              child: ShopPetPerformance(
                  mood: ShopPetMood.proud,
                  cue: _celebrate ? 1 : 0,
                  child: widget.hero),
            ),
          ]);
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _progress.selected;
    final used = current.fold(0, (total, item) => total + item.size);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_writing) widget.onReturn();
      },
      child: Scaffold(
        backgroundColor: const Color(0xfffbf5ff),
        appBar: AppBar(
            leading: BackButton(onPressed: () {
              if (!_writing) widget.onReturn();
            }),
            title: const Text('Ніч музеїв'),
            backgroundColor: const Color(0xffe7d8fa)),
        body: SafeArea(
          child: Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _loadFailed
                    ? Center(
                        child: TextButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          _load();
                        },
                        child: const Text(
                            'Не вдалося відкрити місію. Спробувати знову'),
                      ))
                    : SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_progress.open) ...[
                                Text('Вітрина «Ніч музеїв» готова!',
                                    key: const ValueKey('night-complete'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall),
                                const SizedBox(height: 8),
                                _display(),
                                const SizedBox(height: 8),
                                Text(
                                    '${widget.petName} розставив експонати: ${current.map((e) => e.title).join(' і ')}.'),
                                const Text(
                                    'Вітрина збережена. До неї можна повернутися з першої виставки.'),
                              ] else ...[
                                Text('Два експонати, п’ять місць',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall),
                                const Text(
                                    'Гостям потрібні два експонати: один рухається, інший світиться. Вони мають разом уміститися на полиці.'),
                                const SizedBox(height: 8),
                                Text('Зайнято місць: $used із 5',
                                    key: const ValueKey('night-capacity')),
                                for (final option in _Exhibit.values)
                                  Card(
                                    child: CheckboxListTile(
                                      key:
                                          ValueKey('night-item-${option.name}'),
                                      secondary: Icon(option.icon,
                                          color: const Color(0xff603899)),
                                      title: Text(option.title),
                                      subtitle: Text(
                                          '${option.trait} · місця: ${option.size}'),
                                      value: current.contains(option),
                                      onChanged: _writing
                                          ? null
                                          : (_) => _toggle(option),
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                const SizedBox(height: 8),
                                if (_feedback case final feedback?)
                                  Semantics(
                                      liveRegion: true, child: Text(feedback)),
                                FilledButton.icon(
                                  key: const ValueKey('night-check'),
                                  icon: const Icon(Icons.auto_awesome),
                                  onPressed: _writing || current.length != 2
                                      ? null
                                      : _check,
                                  label: const Text('Поставити на полицю'),
                                ),
                              ],
                              if (_writing) const LinearProgressIndicator(),
                              const SizedBox(height: 8),
                              const Text('Це ігрові експонати, не оголошення.'),
                            ])),
          )),
        ),
      ),
    );
  }
}
