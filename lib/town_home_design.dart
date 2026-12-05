import 'package:flutter/material.dart';

/// The three intents have distinct labels and stay together on small phones.
class TownStart extends StatelessWidget {
  const TownStart({
    super.key,
    required this.hero,
    required this.play,
    required this.search,
    required this.family,
  });

  final Widget hero;
  final VoidCallback play, search, family;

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
  });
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
            trailing: const Icon(Icons.chevron_right_rounded, size: 22),
            onTap: onTap,
          ),
        ),
      );
}
