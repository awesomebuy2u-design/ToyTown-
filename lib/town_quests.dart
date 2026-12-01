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
      Color(0xFFCAEBD9));

  const TownQuest(this.title, this.task, this.cassette, this.memoryText,
      this.icon, this.colour);
  final String title, task, cassette, memoryText;
  final IconData icon;
  final Color colour;

  String get storageKey => 'toytown.quests.v1.$name';
}

class TownQuestProgress extends ChangeNotifier {
  TownQuestProgress(this.storage);

  final SharedPreferencesAsync storage;
  final _completed = <TownQuest>{};
  final _unsaved = <TownQuest>{};
  final _saving = <TownQuest>{};
  bool _disposed = false;

  int get count => _completed.length;
  bool get hasUnsaved => _unsaved.isNotEmpty;
  bool isComplete(TownQuest quest) => _completed.contains(quest);

  String get heroRank => switch (count) {
        0 => 'Новачок',
        1 => 'Дослідник',
        2 => 'Друг містечка',
        _ => 'Герой містечка',
      };

  Future<void> restore() async {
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
    required this.openPlayroom,
    required this.openGames,
    required this.hero,
  });

  final TownQuestProgress progress;
  final VoidCallback openPlayroom, openGames;
  final Widget hero;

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
                        SizedBox.square(dimension: 64, child: hero),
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
                                  'Касети: ${progress.count} із ${TownQuest.values.length}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final quest in TownQuest.values)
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
                                  : quest == TownQuest.playroom
                                      ? openPlayroom
                                      : openGames,
                              child: Text(progress.isComplete(quest)
                                  ? quest.cassette
                                  : quest == TownQuest.playroom
                                      ? 'До кімнати'
                                      : 'На галявину'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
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
