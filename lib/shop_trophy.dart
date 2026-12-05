import 'package:flutter/material.dart';

enum ShopTrophySpot {
  display('Над полицями', .50),
  door('Біля дверей', .86);

  const ShopTrophySpot(this.label, this.centerX);
  final String label;
  final double centerX;
}

/// A finite flourish on placement; the decoration never blocks room animation.
class ShopTrophy extends StatelessWidget {
  const ShopTrophy({super.key, required this.spot});

  final ShopTrophySpot spot;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(spot),
        tween: Tween(begin: .84, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
        child: LayoutBuilder(builder: (_, box) {
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(box.maxWidth * .27),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xffffeeb9), Color(0xffe3a848)],
              ),
              border: Border.all(color: const Color(0xff995c37), width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x60704c4d),
                  blurRadius: 5,
                  offset: Offset(2, 4),
                ),
              ],
            ),
            child: Center(
              child: Icon(Icons.emoji_events_rounded,
                  size: box.maxWidth * .58, color: const Color(0xff73400f)),
            ),
          );
        }),
      );
}
