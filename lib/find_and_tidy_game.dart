import 'package:flutter/material.dart';

enum _ToyHome {
  plush('М’які друзі', '🧸', Color(0xFFF6D7E5)),
  vehicles('Машинки й потяги', '🚗', Color(0xFFD8EAF8)),
  creative('Творчість', '🎨', Color(0xFFFFE8B8));

  const _ToyHome(this.label, this.emoji, this.tint);
  final String label, emoji;
  final Color tint;
}

class _RoomToy {
  const _RoomToy(this.name, this.emoji, this.home);
  final String name, emoji;
  final _ToyHome home;
}

const _roomToys = <_RoomToy>[
  _RoomToy('Ведмедик', '🧸', _ToyHome.plush),
  _RoomToy('Зайчик', '🐰', _ToyHome.plush),
  _RoomToy('Динозаврик', '🦖', _ToyHome.plush),
  _RoomToy('Машинка', '🚙', _ToyHome.vehicles),
  _RoomToy('Потяг', '🚂', _ToyHome.vehicles),
  _RoomToy('Літак', '✈️', _ToyHome.vehicles),
  _RoomToy('Кубики', '🧩', _ToyHome.creative),
  _RoomToy('Фарби', '🖍️', _ToyHome.creative),
  _RoomToy('М’яч', '⚽', _ToyHome.creative),
];

/// Find the scattered toys and return them to their homes before preparing
/// the family toy shelf. This activity never publishes a marketplace listing.
class FindAndTidyGame extends StatefulWidget {
  const FindAndTidyGame({super.key, this.onFinish});
  final VoidCallback? onFinish;

  @override
  State<FindAndTidyGame> createState() => _FindAndTidyGameState();
}

class _FindAndTidyGameState extends State<FindAndTidyGame> {
  final Set<int> _putAway = <int>{};
  int? _selected;
  bool _wrongPlace = false;
  bool _finished = false;

  void _place(int index, _ToyHome home) {
    if (_finished || _putAway.contains(index)) return;
    final toy = _roomToys[index];
    if (toy.home != home) {
      setState(() { _selected = index; _wrongPlace = true; });
      return;
    }
    setState(() {
      _putAway.add(index);
      _selected = null;
      _wrongPlace = false;
      _finished = _putAway.length == _roomToys.length;
    });
    if (_finished) widget.onFinish?.call();
  }

  void _restart() => setState(() {
    _putAway.clear();
    _selected = null;
    _wrongPlace = false;
    _finished = false;
  });

  @override
  Widget build(BuildContext context) {
    final progress = _putAway.length / _roomToys.length;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF5E8),
      appBar: AppBar(title: const Text('Знайди речі й наведи порядок')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFFE3B9), Color(0xFFFFF0D8)]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(children: [
              const Text('🪟  ✨  🪴', style: TextStyle(fontSize: 30)),
              const SizedBox(height: 6),
              Text(_finished ? 'Яка охайна кімната!' : 'Допоможи Тойку прибрати кімнату',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(_finished
                ? 'Усі 9 іграшок знайшли свої місця.'
                : 'Знайди іграшки серед безладу та перетягни їх у правильні кошики. Можна також торкнутися іграшки, а потім кошика.',
                textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ClipRRect(borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(value: progress, minHeight: 10,
                  backgroundColor: Colors.white, color: const Color(0xFF55A88A))),
              const SizedBox(height: 5),
              Text('Знайдено й розкладено: ${_putAway.length} із ${_roomToys.length}',
                key: const ValueKey('tidy-room-progress')),
            ]),
          ),
          const SizedBox(height: 16),
          Text(_finished ? 'Кімната готова до нового життя!' : '🔎 Знайди всі речі',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE9D9C7),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFD0AD87), width: 3),
            ),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _roomToys.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: .92),
              itemBuilder: (context, index) {
                final toy = _roomToys[index];
                final done = _putAway.contains(index);
                final selected = _selected == index;
                final tile = Material(
                  color: done ? const Color(0xFFD6EBDD) : selected ? const Color(0xFFFFE49A) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    key: ValueKey('tidy-toy-$index'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: done ? null : () => setState(() { _selected = index; _wrongPlace = false; }),
                    child: Opacity(opacity: done ? .35 : 1,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(done ? '✓' : toy.emoji, style: const TextStyle(fontSize: 34)),
                        const SizedBox(height: 4),
                        Text(done ? 'На місці' : toy.name, textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ]),
                    ),
                  ),
                );
                if (done) return tile;
                return Draggable<int>(
                  data: index,
                  feedback: Material(color: Colors.transparent,
                    child: SizedBox(width: 94, height: 94, child: tile)),
                  childWhenDragging: Opacity(opacity: .25, child: tile),
                  child: tile,
                );
              },
            ),
          ),
          if (_wrongPlace && !_finished)
            const Padding(padding: EdgeInsets.only(top: 8),
              child: Text('Ця річ хоче до іншого кошика. Спробуй ще раз!',
                key: ValueKey('tidy-room-hint'), textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF9B542D), fontWeight: FontWeight.w700))),
          const SizedBox(height: 16),
          Text('🧺 Куди покласти?', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final home in _ToyHome.values)
            Padding(padding: const EdgeInsets.only(bottom: 9),
              child: DragTarget<int>(
                onWillAcceptWithDetails: (details) => !_finished && !_putAway.contains(details.data),
                onAcceptWithDetails: (details) => _place(details.data, home),
                builder: (context, candidates, rejected) {
                  final count = _putAway.where((i) => _roomToys[i].home == home).length;
                  return OutlinedButton(
                    key: ValueKey('tidy-home-${home.name}'),
                    onPressed: _selected == null || _finished ? null : () => _place(_selected!, home),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      backgroundColor: candidates.isNotEmpty ? home.tint : Colors.white,
                      side: BorderSide(color: candidates.isNotEmpty ? const Color(0xFF4D9A7D) : const Color(0xFFD7BDA1), width: 2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Row(children: [
                      Text(home.emoji, style: const TextStyle(fontSize: 26)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(home.label, style: const TextStyle(fontWeight: FontWeight.w800))),
                      Text('$count/3', style: const TextStyle(fontWeight: FontWeight.w900)),
                    ]),
                  );
                },
              )),
          if (_finished) ...[
            const SizedBox(height: 10),
            const Card(color: Color(0xFFDDF1E3), child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(children: [
                Text('🏆 Чудова робота!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                SizedBox(height: 6),
                Text('Тепер можна оглянути іграшки, обрати ті, якими вже не граєш, і разом із дорослими підготувати їх до сімейної вітрини.',
                  textAlign: TextAlign.center),
              ]),
            )),
            FilledButton.icon(
              key: const ValueKey('tidy-room-finish'),
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.storefront_rounded),
              label: const Text('До крамнички'),
            ),
            TextButton(onPressed: _restart, child: const Text('Зіграти ще раз')),
          ],
        ]),
      ))),
    );
  }
}
