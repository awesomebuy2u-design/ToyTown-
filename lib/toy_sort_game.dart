import 'package:flutter/material.dart';

import 'dimensional_toy.dart';

enum _Basket {
  animals('Звірята', Icons.pets_rounded, Color(0xff734b9e)),
  vehicles('Транспорт', Icons.toys_rounded, Color(0xff256e6a)),
  music('Музика', Icons.music_note_rounded, Color(0xffa04854));

  const _Basket(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

const _toys = [
  ('Песик', Icons.pets_rounded, _Basket.animals),
  ('Зайчик', Icons.cruelty_free_rounded, _Basket.animals),
  ('Автівка', Icons.directions_car_rounded, _Basket.vehicles),
  ('Потяг', Icons.train_rounded, _Basket.vehicles),
  ('Піаніно', Icons.piano_rounded, _Basket.music),
  ('Гітара', Icons.music_note_rounded, _Basket.music),
];

class ToySortGame extends StatefulWidget {
  const ToySortGame({
    super.key,
    this.onFinish,
    this.returnLabel = 'На галявину',
  });
  final VoidCallback? onFinish;
  final String returnLabel;

  @override
  State<ToySortGame> createState() => _ToySortGameState();
}

class _ToySortGameState extends State<ToySortGame> {
  final _round = [..._toys]..shuffle();
  int _sorted = 0;
  bool _tryAgain = false;

  void _sortInto(_Basket basket) {
    if (_sorted == _round.length) return;
    setState(() {
      _tryAgain = basket != _round[_sorted].$3;
      if (!_tryAgain) _sorted++;
    });
    if (_sorted == _round.length) widget.onFinish?.call();
  }

  void _restart() {
    setState(() {
      _round.shuffle();
      _sorted = 0;
      _tryAgain = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final complete = _sorted == _round.length;
    final toy = complete ? null : _round[_sorted];
    return Scaffold(
      backgroundColor: const Color(0xfffbf6ee),
      appBar: AppBar(title: const Text('Розклади іграшки')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'Розкладено: $_sorted із ${_round.length}',
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: _sorted / _round.length),
                const SizedBox(height: 20),
                if (toy != null) ...[
                  const Text(
                    'Обери кошик для цієї іграшки.',
                    textAlign: TextAlign.center,
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          SizedBox.square(
                            dimension: 90,
                            child: DimensionalToy(
                              key: ValueKey(toy.$1),
                              icon: toy.$2,
                              color: toy.$3.color,
                              animated: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            toy.$1,
                            key: const ValueKey('sort-current-toy'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_tryAgain)
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        'Спробуй інший кошик.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final basket in _Basket.values)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: OutlinedButton.icon(
                        key: ValueKey('sort-${basket.name}'),
                        onPressed: () => _sortInto(basket),
                        icon: Icon(basket.icon, color: basket.color),
                        label: Text(basket.label),
                      ),
                    ),
                ] else ...[
                  const Icon(
                    Icons.celebration_rounded,
                    size: 76,
                    color: Color(0xff734b9e),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Усі іграшки на місцях!',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _restart,
                    child: const Text('Грати ще'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(widget.returnLabel),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
