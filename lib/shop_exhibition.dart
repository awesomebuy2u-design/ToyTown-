import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dimensional_toy.dart';
import 'shop_pet_performance.dart';
import 'shop_guest_order.dart';

enum _ExhibitStyle {
  studio(
      'Фотокуток',
      Icons.photo_camera_outlined,
      Color(0xffc2ece3),
      ['Згори: видно всі фішки', 'Під кутом: видно коробку й фішки'],
      ['Виставка в деталях', 'Іграшки в об’єктиві']),
  gallery(
      'Тематична полиця',
      Icons.dashboard_customize_outlined,
      Color(0xffe3d0ff),
      ['Космос і пригоди', 'Ігри для двох'],
      ['Космос на полиці', 'Разом цікавіше']);

  const _ExhibitStyle(
      this.title, this.icon, this.paper, this.options, this.names);
  final String title;
  final IconData icon;
  final Color paper;
  final List<String> options, names;
}

const _boxes = [
  (
    name: 'Маршрут',
    details: '2 гравці · 4 хв на правила · бракує фішки',
    feedback: 'Гра швидка й на двох, але без фішки комплект неповний.',
    color: Color(0xffd8915c),
    icon: Icons.route_rounded
  ),
  (
    name: 'Команда',
    details: '4 гравці · 3 хв на правила · комплект повний',
    feedback: 'Комплект повний, але для цієї гри треба четверо.',
    color: Color(0xff57ac8d),
    icon: Icons.groups_rounded
  ),
  (
    name: 'Орбіта',
    details: '2 гравці · 4 хв на правила · комплект повний',
    feedback: 'Підходить: двоє гравців, швидкі правила й усі деталі.',
    color: Color(0xffa38ae0),
    icon: Icons.public_rounded
  ),
];

String shopExhibitionKey(String scope) => 'toytown.shop.exhibition.v1.$scope';

class _ExhibitSave {
  const _ExhibitSave(
      {this.commission = false, this.style, this.design, this.open = false});
  final bool commission, open;
  final _ExhibitStyle? style;
  final int? design;

  static _ExhibitSave decode(String? raw) {
    if (raw == null) return const _ExhibitSave();
    try {
      final value = jsonDecode(raw);
      if (value is! Map || value['commission'] != true)
        return const _ExhibitSave();
      final style = _ExhibitStyle.values.asNameMap()[value['style']];
      final pick = value['design'];
      final design = style != null &&
              pick is int &&
              pick >= 0 &&
              pick < style.options.length
          ? pick
          : null;
      return _ExhibitSave(
          commission: true,
          style: style,
          design: design,
          open: design != null && value['open'] == true);
    } on FormatException {
      return const _ExhibitSave();
    }
  }

  String encode() => jsonEncode({
        'commission': commission,
        'style': style?.name,
        'design': design,
        'open': open,
      });
}

/// Fictional stock and private, on-device progress. No listing or payment access.
class ShopExhibition extends StatefulWidget {
  const ShopExhibition(
      {super.key,
      required this.hero,
      required this.backdrop,
      required this.petName,
      required this.scope});

  final Widget hero, backdrop;
  final String petName, scope;

  @override
  State<ShopExhibition> createState() => _ShopExhibitionState();
}

class _ShopExhibitionState extends State<ShopExhibition> {
  final _storage = SharedPreferencesAsync();
  _ExhibitSave data = const _ExhibitSave();
  bool loading = true, writing = false, showNight = false;
  String? loadError, feedback;
  int? staged;
  int cue = 0;
  ShopPetMood mood = ShopPetMood.curious;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _storage.getString(shopExhibitionKey(widget.scope));
      if (mounted)
        setState(() {
          data = _ExhibitSave.decode(raw);
          loading = false;
          loadError = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          loadError = 'Не вдалося відкрити збережену виставку.';
        });
    }
  }

  Future<void> _save(_ExhibitSave next, ShopPetMood reaction) async {
    if (writing) return;
    setState(() {
      writing = true;
      feedback = null;
    });
    try {
      await _storage.setString(shopExhibitionKey(widget.scope), next.encode());
      if (mounted)
        setState(() {
          data = next;
          cue++;
          mood = reaction;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          feedback = 'Не вдалося зберегти. Спробуй ще раз.';
        });
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  String get step => !data.commission
      ? 'Обери гру для гостя'
      : !data.open
          ? 'Обери вигляд виставки'
          : data.style!.names[data.design!];

  void _chooseBox(int index) {
    if (index == 2) {
      _save(const _ExhibitSave(commission: true), ShopPetMood.proud);
    } else {
      setState(() {
        staged = index;
        feedback = _boxes[index].feedback;
        cue++;
        mood = ShopPetMood.thoughtful;
      });
    }
  }

  Widget _room() {
    final style = data.style;
    final selected = data.commission ? 2 : staged;
    final travel = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 490);
    return AspectRatio(
        aspectRatio: 1.36,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: LayoutBuilder(builder: (context, bounds) {
            final w = bounds.maxWidth;
            final h = bounds.maxHeight;
            return Stack(fit: StackFit.expand, children: [
              widget.backdrop,
              if (style != null)
                Positioned(
                  top: h * .11,
                  left: w * .15,
                  right: w * .15,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    decoration: BoxDecoration(
                        color: style.paper,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xff594365), width: 2),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x44523a66),
                              blurRadius: 14,
                              offset: Offset(0, 4))
                        ]),
                    child: Text(
                        data.design == null
                            ? style.title
                            : style.names[data.design!],
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xff2d213d),
                            fontWeight: FontWeight.w900)),
                  ),
                ),
              if (data.open)
                const Positioned.fill(
                    child: IgnorePointer(
                        child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: RadialGradient(
                          center: Alignment(0, -.2),
                          colors: [Color(0x77ffda88), Color(0x00ffdfaa)],
                          radius: .68)),
                ))),
              Positioned(
                left: w * .17,
                right: w * .17,
                bottom: h * .24,
                height: h * .21,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: style?.paper ?? const Color(0xffe2bf98),
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            style?.paper ?? const Color(0xffe2bf98),
                            style == _ExhibitStyle.gallery
                                ? const Color(0xff8365ad)
                                : const Color(0xff865c69)
                          ],
                          stops: const [
                            .22,
                            1
                          ]),
                      border:
                          Border.all(color: const Color(0xff624454), width: 2),
                      borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(14), bottom: Radius.circular(5)),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x55513051),
                            blurRadius: 12,
                            offset: Offset(0, 7))
                      ]),
                ),
              ),
              if (data.commission && selected != null)
                Positioned(
                  left: w * (data.design == 1 ? .49 : .29),
                  top: h * .33,
                  width: w * .21,
                  height: h * .24,
                  child: _sprite(selected, animate: true),
                ),
              if (style != null && data.design != null)
                Positioned(
                    left: w * (data.design == 1 ? .29 : .50),
                    top: h * .35,
                    width: w * .20,
                    height: h * .21,
                    child: style == _ExhibitStyle.studio
                        ? Icon(
                            data.design == 0
                                ? Icons.light_mode_rounded
                                : Icons.photo_camera_rounded,
                            color: const Color(0xff7a5468),
                            size: w * .12)
                        : data.design == 0
                            ? Icon(Icons.rocket_launch_rounded,
                                color: const Color(0xff583b86), size: w * .15)
                            : _sprite(0)),
              if ((data.commission, staged) case (false, final index?))
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(('pet-stages-box', index)),
                    tween:
                        Tween(begin: travel == Duration.zero ? 1 : 0, end: 1),
                    duration: travel,
                    curve: Curves.easeInOutCubic,
                    builder: (_, progress, pet) => Stack(children: [
                      Positioned(
                          left: w * (.08 + .53 * progress),
                          bottom: h * .045,
                          width: w * .26,
                          height: h * .34,
                          child: pet!),
                      Positioned(
                          left: w * (.25 + .09 * progress),
                          top: h * (.65 - .32 * progress),
                          width: w * .21,
                          height: h * .24,
                          child: _sprite(index)),
                    ]),
                    child: ShopPetPerformance(
                        child: widget.hero, mood: mood, cue: cue),
                  ),
                )
              else
                AnimatedAlign(
                  alignment: Alignment(
                      data.open
                          ? .75
                          : data.commission
                              ? .52
                              : -.63,
                      .94),
                  duration: travel,
                  curve: Curves.easeInOutCubic,
                  child: SizedBox(
                      width: w * .26,
                      height: h * .34,
                      child: ShopPetPerformance(
                          child: widget.hero, mood: mood, cue: cue)),
                ),
            ]);
          }),
        ));
  }

  Widget _sprite(int index, {bool animate = false}) => DimensionalToy(
        key: ValueKey('exhibit-sprite-$index'),
        icon: _boxes[index].icon,
        color: _boxes[index].color,
        animated: animate,
        label: _boxes[index].name,
      );

  @override
  Widget build(BuildContext context) {
    if (showNight && data.open) {
      return ShopGuestOrder(
        scope: widget.scope,
        hero: widget.hero,
        backdrop: widget.backdrop,
        petName: widget.petName,
        onReturn: () => setState(() => showNight = false),
      );
    }
    return Scaffold(
      appBar: AppBar(
          title: const Text('Перша виставка'),
          backgroundColor: const Color(0xffe7d8fa),
          foregroundColor: const Color(0xff332148)),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : loadError != null
                ? Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(loadError!),
                    TextButton(
                        onPressed: () {
                          setState(() => loading = true);
                          _load();
                        },
                        child: const Text('Спробувати знову')),
                  ])
                : ListView(
                    key: PageStorageKey(('first-exhibition', widget.scope)),
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
                    children: [
                        Text(
                            data.open
                                ? 'Виставку відкрито!'
                                : !data.commission
                                    ? 'Крок 1 із 2'
                                    : 'Крок 2 із 2',
                            style: const TextStyle(
                                color: Color(0xff612e8f),
                                fontWeight: FontWeight.w800)),
                        Text(step,
                            key: const ValueKey('exhibit-step'),
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        if (data.open) _room(),
                        if (!data.commission) ...[
                          const Text(
                              'Гостю потрібна гра для двох: повний комплект і до 5 хв на правила.'),
                          const SizedBox(height: 6),
                          for (var i = 0; i < _boxes.length; i++)
                            Card(
                              child: ListTile(
                                key: ValueKey('exhibit-box-$i'),
                                leading: Icon(_boxes[i].icon,
                                    color: const Color(0xff603899)),
                                title: Text(_boxes[i].name),
                                subtitle: Text(_boxes[i].details),
                                onTap: writing ? null : () => _chooseBox(i),
                              ),
                            ),
                        ] else if (!data.open) ...[
                          const Text(
                              'Гість задоволений! Обери стиль, і виставка відкриється.'),
                          const SizedBox(height: 6),
                          for (final option in _ExhibitStyle.values)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: FilledButton.tonalIcon(
                                key: ValueKey('exhibit-branch-${option.name}'),
                                onPressed: writing
                                    ? null
                                    : () => _save(
                                        _ExhibitSave(
                                            commission: true,
                                            style: option,
                                            design: data.style == option
                                                ? data.design ?? 0
                                                : 0,
                                            open: true),
                                        ShopPetMood.excited),
                                icon: Icon(option.icon),
                                label: Text(option.title),
                                style: FilledButton.styleFrom(
                                    backgroundColor: option.paper,
                                    foregroundColor: const Color(0xff2d213d)),
                              ),
                            ),
                        ] else ...[
                          const Text(
                              'Твоя виставка збережена. Можеш зайти й подивитися її знову.'),
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            key: const ValueKey('exhibit-night-order'),
                            onPressed: () => setState(() => showNight = true),
                            icon: const Icon(Icons.nights_stay_outlined),
                            label: const Text('Наступна місія: Ніч музеїв'),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('exhibit-back'),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.storefront_outlined),
                            label: const Text('Повернутися до крамнички'),
                          ),
                        ],
                        if (feedback case final hint?)
                          Semantics(
                              liveRegion: true,
                              child: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(hint))),
                        const SizedBox(height: 10),
                        if (!data.open) _room(),
                        if (writing) const LinearProgressIndicator(),
                        const SizedBox(height: 8),
                        const Text(
                            'Це ігрова виставка, не оголошення на ярмарку.'),
                      ]),
      ))),
    );
  }
}

class ShopExhibitionEntry extends StatefulWidget {
  const ShopExhibitionEntry(
      {super.key, required this.scope, required this.onOpen});
  final String scope;
  final Future<void> Function() onOpen;

  @override
  State<ShopExhibitionEntry> createState() => _ShopExhibitionEntryState();
}

class _ShopExhibitionEntryState extends State<ShopExhibitionEntry> {
  late Future<String?> saved = _read();
  bool entering = false;
  Future<String?> _read() =>
      SharedPreferencesAsync().getString(shopExhibitionKey(widget.scope));

  @override
  void didUpdateWidget(covariant ShopExhibitionEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope) saved = _read();
  }

  Future<void> _open() async {
    if (entering) return;
    setState(() => entering = true);
    try {
      await widget.onOpen();
    } finally {
      if (mounted)
        setState(() {
          entering = false;
          saved = _read();
        });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
        future: saved,
        builder: (context, snapshot) {
          final data = _ExhibitSave.decode(snapshot.data);
          final title = data.open
              ? 'Переглянути виставку'
              : snapshot.data != null
                  ? 'Продовжити виставку'
                  : 'Перша виставка';
          final subtitle = data.open
              ? data.style!.names[data.design!]
              : !data.commission
                  ? 'Розгадай запит гостя й облаштуй кімнату'
                  : 'Далі: обери вигляд виставки';
          return Card(
            color: const Color(0xffefe4ff),
            child: ListTile(
              leading: const Icon(Icons.auto_awesome_mosaic_outlined,
                  color: Color(0xff603899)),
              title: Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: entering ? null : _open,
            ),
          );
        },
      );
}
