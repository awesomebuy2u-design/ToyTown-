import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TownQuest {
  playroom(
      'Друг на килимку',
      'Підкоти іграшку зі скрині до улюбленця.',
      'Касета «Весела гра»',
      'Улюбленець підстрибнув, коли іграшка підкотилася до нього.',
      Icons.pets_rounded,
      Color(0xFFFFD9AB)),
  memory(
      'Знайди всі пари',
      'Заверши гру «Знайди пару» на ігровій галявині.',
      'Касета «Іграшкові пари»',
      'На галявині кожна іграшка знайшла свою пару.',
      Icons.style_rounded,
      Color(0xFFD8C9F7)),
  sorting(
      'Іграшки по місцях',
      'Розклади всі іграшки у правильні кошики на галявині.',
      'Касета «Майстер порядку»',
      'Звірята, транспорт і музичні інструменти повернулися до своїх кошиків.',
      Icons.inventory_2_rounded,
      Color(0xFFCAEBD9)),
  lanterns(
      'Ліхтарики парку',
      'Засвіти три ліхтарики та проведи улюбленця вечірньою стежкою.',
      'Касета «Світла стежка»',
      'Листок, сонце й місяць освітили стежку. Улюбленець знайшов дорогу додому.',
      Icons.nightlight_round,
      Color(0xFFE2DEF9)),
  tidy(
      'Порядок у кімнаті',
      'Знайди 9 речей і розклади їх у три правильні кошики.',
      'Касета «Майстер затишку»',
      'Усі дев’ять іграшок повернулися на свої місця. Кімната готова до нових пригод!',
      Icons.toys_rounded,
      Color(0xFFFFE1C1));

  const TownQuest(this.title, this.task, this.cassette, this.memoryText,
      this.icon, this.colour);
  final String title, task, cassette, memoryText;
  final IconData icon;
  final Color colour;

  String get storageKey => 'toytown.quests.v1.$name';

  static const medalQuests = [playroom, memory, sorting];
  static const mainQuests = [...medalQuests, lanterns];
}

class TownQuestProgress extends ChangeNotifier {
  TownQuestProgress(this.storage);

  static const _medalKey = 'toytown.quests.v1.medal';
  final SharedPreferencesAsync storage;
  bool _medalEquipped = false;
  bool _medalReady = false;
  bool _savingMedal = false;
  bool medalSaveFailed = false;
  final _completed = <TownQuest>{};
  final _unsaved = <TownQuest>{};
  final _saving = <TownQuest>{};
  bool _disposed = false;

  int get count => TownQuest.mainQuests.where(isComplete).length;
  bool get medalUnlocked => TownQuest.medalQuests.every(isComplete);
  bool get medalEquipped => medalUnlocked && _medalEquipped;
  bool get canChangeMedal => medalUnlocked && _medalReady && !_savingMedal;
  bool get hasUnsaved => _unsaved.isNotEmpty;
  bool isComplete(TownQuest quest) => _completed.contains(quest);

  String get heroRank => switch (count) {
        0 => 'Новачок',
        1 => 'Дослідник',
        4 => 'Провідник містечка',
        _ => medalUnlocked ? 'Герой містечка' : 'Друг містечка',
      };

  Future<void> restore() async {
    try {
      _medalEquipped = await storage.getBool(_medalKey) ?? false;
    } catch (_) {
      // The medal can still be equipped after collecting all cassettes.
    }
    _medalReady = true;
    for (final quest in TownQuest.values) {
      try {
        if (await storage.getBool(quest.storageKey) == true) {
          _completed.add(quest);
        }
      } catch (_) {
        // Other cassettes can still be loaded when a preference is unreadable.
      }
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> toggleMedal() async {
    if (_disposed || !canChangeMedal) return;
    final next = !_medalEquipped;
    _savingMedal = true;
    medalSaveFailed = false;
    notifyListeners();
    try {
      await storage.setBool(_medalKey, next);
      _medalEquipped = next;
    } catch (_) {
      medalSaveFailed = true;
    } finally {
      _savingMedal = false;
      if (!_disposed) notifyListeners();
    }
  }

  void complete(TownQuest quest) {
    if (!_completed.add(quest)) return;
    if (!_disposed) notifyListeners();
    _save(quest);
  }

  void retry() {
    for (final quest in _unsaved.toList()) {
      _save(quest);
    }
  }

  Future<void> _save(TownQuest quest) async {
    if (!_saving.add(quest)) return;
    try {
      await storage.setBool(quest.storageKey, true);
      _unsaved.remove(quest);
    } catch (_) {
      _unsaved.add(quest);
    } finally {
      _saving.remove(quest);
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class TownQuestScreen extends StatelessWidget {
  const TownQuestScreen({
    super.key,
    required this.progress,
    required this.startQuest,
    required this.hero,
  });

  final TownQuestProgress progress;
  final ValueChanged<TownQuest> startQuest;
  final Widget Function(bool medal) hero;

  void openCassette(BuildContext context, TownQuest quest) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(quest.icon, size: 40),
          title: Text(quest.cassette),
          content: Text(quest.memoryText),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('До колекції'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                startQuest(quest);
              },
              child: const Text('Зіграти ще раз'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFFF8EE),
        appBar: AppBar(title: const Text('Квести й касети')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: const Color(0xFFFFEDBB),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        SizedBox.square(
                            dimension: 64, child: hero(progress.medalEquipped)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(progress.heroRank,
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 4),
                              Text(
                                  'Касети: ${progress.count} із ${TownQuest.mainQuests.length}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (progress.medalUnlocked) ...[
                  FilledButton.tonalIcon(
                    key: const ValueKey('quest-medal-toggle'),
                    onPressed:
                        progress.canChangeMedal ? progress.toggleMedal : null,
                    icon: const Icon(Icons.military_tech_rounded),
                    label: Text(progress.medalEquipped
                        ? 'Зняти медаль'
                        : 'Вдягнути медаль героя'),
                  ),
                  if (progress.medalSaveFailed)
                    const Text('Не вдалося зберегти вибір. Спробуй ще раз.'),
                ] else
                  const Text('Перші три квести відкривають медаль героя.'),
                const SizedBox(height: 12),
                for (final quest in TownQuest.values) ...[
                  if (quest == TownQuest.tidy)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Text('Додатковий квест'),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      color: quest.colour,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(progress.isComplete(quest)
                                    ? Icons.album_rounded
                                    : quest.icon),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(quest.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium)),
                              ],
                            ),
                            Text(quest.task),
                            TextButton(
                              onPressed: progress.isComplete(quest)
                                  ? () => openCassette(context, quest)
                                  : () => startQuest(quest),
                              child: Text(progress.isComplete(quest)
                                  ? quest.cassette
                                  : switch (quest) {
                                      TownQuest.playroom => 'До кімнати',
                                      TownQuest.memory =>
                                        'Зіграти в «Знайди пару»',
                                      TownQuest.sorting => 'Розкласти іграшки',
                                      TownQuest.lanterns =>
                                        'До вечірнього парку',
                                      TownQuest.tidy => 'Зібрати іграшки',
                                    }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                if (progress.hasUnsaved)
                  TextButton(
                    onPressed: progress.retry,
                    child: const Text('Повторити збереження касет'),
                  ),
              ],
            ),
          ),
        ),
      );
}
