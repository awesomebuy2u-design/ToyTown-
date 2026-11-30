import 'package:flutter/material.dart';

enum _Toy {
  bear('Ведмедик', Icons.emoji_nature_rounded, Color(0xFFFFC882)),
  car('Автівка', Icons.directions_car_rounded, Color(0xFFB5D9FF)),
  blocks('Кубики', Icons.widgets_rounded, Color(0xFFE2C4FF));

  const _Toy(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

class ExchangeWorkshop extends StatefulWidget {
  const ExchangeWorkshop({
    super.key,
    required this.openDraft,
    required this.openExchange,
  });

  final VoidCallback openDraft, openExchange;

  @override
  State<ExchangeWorkshop> createState() => _ExchangeWorkshopState();
}

class _ExchangeWorkshopState extends State<ExchangeWorkshop> {
  _Toy? packedToy;

  void pack(_Toy toy) => setState(() => packedToy = toy);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final packed = packedToy;
    return Scaffold(
      appBar: AppBar(title: const Text('Майстерня обміну')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFFEDF8), Color(0xFFFFF3DD)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Збери пакунок', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  const Text('Торкнися іграшки або перетягни її в коробку.'),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final toy in _Toy.values)
                        if (toy != packed)
                          Draggable<_Toy>(
                            data: toy,
                            feedback: Material(
                              color: Colors.transparent,
                              child: _ToyTile(toy),
                            ),
                            childWhenDragging: Opacity(
                              opacity: .35,
                              child: _ToyTile(toy),
                            ),
                            child: _ToyTile(toy, onTap: () => pack(toy)),
                          ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  DragTarget<_Toy>(
                    onAcceptWithDetails: (details) => pack(details.data),
                    builder: (context, candidates, _) => AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: candidates.isEmpty
                            ? const Color(0xFFFFE4AA)
                            : const Color(0xFFFFCA66),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: packed == null
                            ? const Column(
                                children: [
                                  Icon(Icons.inventory_2_outlined, size: 40),
                                  Text('Порожня коробка'),
                                ],
                              )
                            : Column(
                                key: ValueKey(packed),
                                children: [
                                  Icon(packed.icon, size: 40),
                                  const Text('Пакунок готовий!'),
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => packedToy = null),
                                    child: const Text('Розпакувати'),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('Справжній обмін', style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            const Text(
                'Підготуй свою іграшку для ярмарку. Дорослі схвалять оголошення й домовляться про передачу.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: widget.openDraft,
              icon: const Icon(Icons.add_box_outlined),
              label: const Text('Підготувати свою іграшку'),
            ),
            OutlinedButton.icon(
              onPressed: widget.openExchange,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Знайти іграшку для обміну'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToyTile extends StatelessWidget {
  const _ToyTile(this.toy, {this.onTap});

  final _Toy toy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: toy.color,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(toy.icon, size: 38), Text(toy.label)],
            ),
          ),
        ),
      );
}
