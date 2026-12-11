import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A reaction to a meaningful action in the shop, not a repeating idle loop.
enum ShopPetMood {
  curious(Icons.search_rounded, Color(0xff5543a4), Color(0xffeee3ff)),
  proud(Icons.favorite_rounded, Color(0xffa22c5c), Color(0xffffe1ed)),
  thoughtful(Icons.lightbulb_rounded, Color(0xff795009), Color(0xffffefbe)),
  excited(Icons.auto_awesome_rounded, Color(0xff15634e), Color(0xffd5f7e8));

  const ShopPetMood(this.icon, this.ink, this.paper);
  final IconData icon;
  final Color ink;
  final Color paper;
}

/// Wraps any portrait. Increment [cue] to play a reaction, including repeats
/// of the same mood. The caller owns any narration or status semantics.
class ShopPetPerformance extends StatefulWidget {
  const ShopPetPerformance({
    super.key,
    required this.child,
    required this.mood,
    required this.cue,
  });

  final Widget child;
  final ShopPetMood mood;
  final int cue;

  @override
  State<ShopPetPerformance> createState() => _ShopPetPerformanceState();
}

class _ShopPetPerformanceState extends State<ShopPetPerformance>
    with SingleTickerProviderStateMixin {
  static const duration = Duration(milliseconds: 780);
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: duration,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _progress.value = 1;
  }

  @override
  void didUpdateWidget(covariant ShopPetPerformance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cue != widget.cue || oldWidget.mood != widget.mood) {
      if (!MediaQuery.disableAnimationsOf(context)) _progress.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _progress,
    child: widget.child,
    builder: (_, child) {
      final t = MediaQuery.disableAnimationsOf(context) ? 1.0 : _progress.value;
      final reacting = t < 1;
      final anticipation = t < .25 ? math.sin(math.pi * t / .25) : 0.0;
      final action = !reacting || t < .19 ? 0.0 : math.sin(math.pi * (t - .19) / .81);
      final mood = widget.mood;
      final (lift, lean, stretch) = switch (mood) {
        ShopPetMood.curious => (3.5, -.16, .045),
        ShopPetMood.proud => (7.0, .08, .10),
        ShopPetMood.thoughtful => (2.0, .14, .04),
        ShopPetMood.excited => (13.0, -.11, .14),
      };
      final bob = mood == ShopPetMood.excited
          ? action * (.78 + .22 * math.cos(t * math.pi * 8))
          : action;
      final scaleX = 1 + .10 * anticipation - stretch * .6 * action;
      final scaleY = 1 - .10 * anticipation + stretch * action;
      final opacity = (math.sin(math.pi * t) * 1.65).clamp(0.0, 1.0).toDouble();
      final left = mood == ShopPetMood.curious || mood == ShopPetMood.thoughtful;
      return Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          Transform.translate(
            offset: Offset(0, -lift * bob),
            child: Transform.rotate(
              angle: lean * action,
              alignment: Alignment.bottomCenter,
              child: Transform.scale(
                alignment: Alignment.bottomCenter,
                scaleX: scaleX,
                scaleY: scaleY,
                child: child,
              ),
            ),
          ),
          if (reacting) Positioned(
            right: left ? null : 0,
            left: left ? 0 : null,
            top: -8 * action,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: .68 + .32 * action,
                    child: DecoratedBox(
                      key: const ValueKey('shop-pet-reaction'),
                      decoration: BoxDecoration(
                        color: mood.paper,
                        border: Border.all(color: Colors.white, width: 1.5),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: const [
                          BoxShadow(color: Color(0x280f1427), blurRadius: 5,
                            offset: Offset(0, 2)),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(mood.icon, size: 16, color: mood.ink),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
