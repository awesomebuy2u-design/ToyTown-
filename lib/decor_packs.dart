import 'package:flutter/material.dart';

import 'decor_room_art.dart';
import 'playroom.dart';

/// This catalog is only mounted by the established guardian portal.
/// It previews artwork; it cannot start a purchase or unlock paid assets.
class DecorPacksScreen extends StatefulWidget {
  const DecorPacksScreen({super.key, required this.close, this.pet});
  final VoidCallback close;
  final Widget? pet;

  @override
  State<DecorPacksScreen> createState() => _DecorPacksScreenState();
}

class _DecorPacksScreenState extends State<DecorPacksScreen> {
  DecorPack pack = DecorPack.ocean;
  bool lights = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: widget.close),
      title: const Text('Набори декору'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Безплатну тему «Космос» уже можна вибрати в ігровій кімнаті. Нижче можна переглянути і приміряти дві майбутні теми.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final candidate in DecorPack.values)
                    ChoiceChip(
                      key: ValueKey('decor-preview-${candidate.name}'),
                      avatar: Icon(candidate.icon, size: 19),
                      label: Text(candidate.title),
                      selected: pack == candidate,
                      onSelected: (_) => setState(() => pack = candidate),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                key: const ValueKey('decor-open-fitting'),
                label: const Text('Приміряти в моїй кімнаті'),
                icon: const Icon(Icons.chair_outlined),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => PlayroomScreen.fitting(
                      pet: widget.pet ?? const Icon(Icons.pets_rounded),
                      pack: pack,
                      startsEvening: lights,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                image: true,
                label: 'Прев’ю: ${pack.title}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: AspectRatio(
                    aspectRatio: 1.35,
                    child: CustomPaint(painter: DecorRoomPainter(pack, lights)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(pack.title, style: Theme.of(context).textTheme.titleLarge),
              Text(pack.subtitle),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const ValueKey('decor-preview-lights'),
                title: const Text('Вечірнє світло'),
                secondary: const Icon(Icons.nightlight_outlined),
                value: lights,
                onChanged: (value) => setState(() => lights = value),
              ),
              const SizedBox(height: 8),
              const Text(
                'Це лише перегляд. Оплата й покупки ще не підключені. Звичайна гра залишається безплатною.',
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
