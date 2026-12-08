import 'package:flutter/material.dart';

/// The main intents stay together on small phones.
class TownStart extends StatelessWidget {
  const TownStart({
    super.key,
    required this.hero,
    required this.play,
    required this.search,
    required this.family,
    this.addToy,
  });

  final Widget hero;
  final VoidCallback play, search, family;
  final VoidCallback? addToy;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 490),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Material(
              color: const Color(0xffe4ddfa),
              borderRadius: BorderRadius.circular(30),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('world-open-games'),
                onTap: play,
                child: Stack(children: [
                  Positioned(
                    top: -28,
                    right: -13,
                    child: ExcludeSemantics(
                        child: DecoratedBox(
                            decoration: const BoxDecoration(
                                color: Color(0x99fff4da),
                                shape: BoxShape.circle),
                            child: const SizedBox.square(dimension: 140))),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('Грати',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xff352659))),
                            const SizedBox(height: 4),
                            const Text('Крамничка й пригоди',
                                style: TextStyle(color: Color(0xff423364))),
                          ])),
                      const SizedBox(width: 8),
                      ExcludeSemantics(
                          child: IgnorePointer(
                              child: SizedBox(
                                  width: 80, height: 78, child: hero))),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            TownHomeLink(
              key: const ValueKey('home-search'),
              title: 'Знайти іграшку',
              subtitle: 'Назва або місто',
              icon: Icons.search_rounded,
              tint: const Color(0xffcde8dc),
              onTap: search,
            ),
            if (addToy != null)
              TownHomeLink(
                key: const ValueKey('home-add-toy'),
                title: 'Додати іграшку',
                subtitle: 'Продати, обміняти або подарувати',
                icon: Icons.add_a_photo_outlined,
                tint: const Color(0xffd9dcfb),
                onTap: addToy,
              ),
            TownHomeLink(
              key: const ValueKey('home-family'),
              title: 'Для батьків',
              subtitle: 'Обміни й дозволи',
              icon: Icons.lock_outline_rounded,
              tint: const Color(0xfff7e1b8),
              onTap: family,
            ),
          ]),
        ),
      );
}

class TownHomeLink extends StatelessWidget {
  const TownHomeLink({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.tint,
    required this.onTap,
    this.pendingCount,
  });
  final int? pendingCount;
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Material(
          color: const Color(0xfffffdf8),
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.fromLTRB(10, 3, 8, 3),
            leading: CircleAvatar(
              radius: 19,
              backgroundColor: tint,
              foregroundColor: const Color(0xff343552),
              child: Icon(icon, size: 20),
            ),
            title: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: subtitle == null ? null : Text(subtitle!),
            trailing: (pendingCount ?? 0) == 0
                ? const Icon(Icons.chevron_right_rounded, size: 22)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: 'Очікують на дію: $pendingCount',
                        excludeSemantics: true,
                        child: Badge(
                          label: Text(pendingCount! > 99 ? '99+' : '$pendingCount'),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, size: 22),
                    ],
                  ),
            onTap: onTap,
          ),
        ),
      );
}

/// A two-column board keeps the main choices together without fixed text heights.
class TownPlayBoard extends StatelessWidget {
  const TownPlayBoard({
    super.key,
    required this.room,
    required this.pet,
    required this.quests,
    required this.miniGames,
  });

  final VoidCallback room, pet, quests, miniGames;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          _pair([
            _PlayTile(
              key: const ValueKey('world-open-playroom'),
              title: 'Ігрова кімната',
              icon: Icons.weekend_rounded,
              color: const Color(0xfffae1c6),
              onTap: room,
            ),
            _PlayTile(
              key: const ValueKey('game-pet'),
              title: 'Улюбленець',
              icon: Icons.pets_rounded,
              color: const Color(0xffd6ecdc),
              onTap: pet,
            ),
          ]),
          const SizedBox(height: 8),
          _pair([
            _PlayTile(
              key: const ValueKey('world-open-quests'),
              title: 'Квести й касети',
              icon: Icons.album_rounded,
              color: const Color(0xffeddef8),
              onTap: quests,
            ),
            _PlayTile(
              key: const ValueKey('game-mini'),
              title: 'Мініігри',
              icon: Icons.extension_rounded,
              color: const Color(0xffd9eaf6),
              onTap: miniGames,
            ),
          ]),
        ],
      );

  Widget _pair(List<Widget> tiles) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: tiles.first),
            const SizedBox(width: 8),
            Expanded(child: tiles.last),
          ],
        ),
      );
}

class _PlayTile extends StatelessWidget {
  const _PlayTile({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 11),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ExcludeSemantics(
                    child: Icon(icon, size: 26, color: const Color(0xff30334a)),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: const Color(0xff30334a),
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
