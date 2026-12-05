import 'package:flutter/material.dart';

import 'shop_trophy.dart';

typedef ShopJournalResult = ({ShopGoal? next, ShopTrophySpot? spot});

enum ShopGoal {
  shelves('Відкрий вітрину', Icons.storefront_rounded, Color(0xffffedc7), 3),
  guests('Допоможи гостям', Icons.favorite_rounded, Color(0xffe3f2df), 3),
  train('Віднови потяг', Icons.train_rounded, Color(0xffeee3fc), 4);

  const ShopGoal(this.title, this.icon, this.tint, this.target);
  final String title;
  final IconData icon;
  final Color tint;
  final int target;
}

/// Reads game progress and returns choices to the room that owns the save.
class ShopJournal extends StatelessWidget {
  const ShopJournal({
    super.key,
    required this.stocked,
    required this.greeted,
    required this.trainSteps,
    required this.next,
    required this.action,
    this.trophySpot,
  });

  final int stocked, greeted, trainSteps;
  final ShopGoal? next;
  final String action;
  final ShopTrophySpot? trophySpot;

  int steps(ShopGoal goal) => switch (goal) {
        ShopGoal.shelves => stocked,
        ShopGoal.guests => greeted,
        ShopGoal.train => trainSteps,
      };

  String detail(ShopGoal goal) => switch (goal) {
        ShopGoal.shelves => '$stocked із 3 іграшок на полицях',
        ShopGoal.guests => '$greeted із 3 гостей знайшли іграшки',
        ShopGoal.train => switch (trainSteps) {
            0 => 'Витри пил на верстаку',
            1 => 'Прикріпи коліщатко',
            2 => 'Обери колір потяга',
            3 => 'Віднеси потяг на полицю',
            _ => 'Потяг на ігровій вітрині',
          },
      };

  @override
  Widget build(BuildContext context) {
    final done =
        ShopGoal.values.where((goal) => steps(goal) == goal.target).length;
    final theme = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: .84,
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(
                  'Журнал крамнички',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                )),
                IconButton(
                  tooltip: 'Закрити журнал',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Text('Виконано: $done із 3',
                key: const ValueKey('shop-journal-count')),
            const SizedBox(height: 12),
            if (done == ShopGoal.values.length) ...[
              Card(
                color: const Color(0xffffe7a5),
                child: ListTile(
                  leading: const Icon(Icons.emoji_events_rounded,
                      color: Color(0xff855216)),
                  title: const Text('Майстер крамнички'),
                  subtitle: Text(trophySpot == null
                      ? 'Усі три цілі виконано!'
                      : 'Трофей у залі: ${trophySpot!.label.toLowerCase()}.'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trophySpot == null
                        ? 'Де виставити трофей?'
                        : 'Куди переставити трофей?'),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final spot in ShopTrophySpot.values)
                          ChoiceChip(
                            key: ValueKey('shop-trophy-choose-${spot.name}'),
                            label: Text(spot.label),
                            selected: trophySpot == spot,
                            onSelected: (_) => Navigator.of(context)
                                .pop<ShopJournalResult>((next: null, spot: spot)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            for (final goal in ShopGoal.values)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: goal.tint,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: const Color(0xfffffbef),
                        foregroundColor: const Color(0xff584564),
                        child: Icon(goal.icon),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(goal.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              )),
                          Text(detail(goal)),
                          if (steps(goal) < goal.target) ...[
                            const SizedBox(height: 5),
                            LinearProgressIndicator(
                              value: steps(goal) / goal.target,
                              borderRadius: BorderRadius.circular(10),
                              semanticsLabel: goal.title,
                              semanticsValue:
                                  '${steps(goal)} із ${goal.target}',
                            ),
                          ],
                        ],
                      )),
                      if (steps(goal) == goal.target)
                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Icon(
                            Icons.check_circle_rounded,
                            semanticLabel: 'Виконано',
                            color: Color(0xff286149),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const ValueKey('shop-journal-next'),
              onPressed: () => Navigator.of(context)
                  .pop<ShopJournalResult>((next: next, spot: null)),
              icon: Icon(next == null
                  ? Icons.check_rounded
                  : Icons.arrow_forward_rounded),
              label: Text(action),
            ),
          ],
        ),
      ),
    );
  }
}
