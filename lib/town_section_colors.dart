import 'package:flutter/material.dart';

/// Each destination has a light surface, a dark readable ink, and a strong
/// accent. Text and icons still identify the section without relying on hue.
enum TownSection {
  play(Color(0xffe5d6ff), Color(0xff382060), Color(0xff6742aa)),
  fair(Color(0xffccecff), Color(0xff113b5f), Color(0xff226aa3)),
  shop(Color(0xffc8f0dd), Color(0xff113f34), Color(0xff14745d)),
  family(Color(0xffffe3a5), Color(0xff4e3208), Color(0xff92580f)),
  toy(Color(0xffffd7ca), Color(0xff692d25), Color(0xffa44436)),
  pet(Color(0xffffdbeb), Color(0xff5b2546), Color(0xff963f70)),
  ;

  const TownSection(this.surface, this.ink, this.accent);
  final Color surface, ink, accent;

  Color get canvas => Color.alphaBlend(surface.withValues(alpha: .23), const Color(0xfffffdf9));
}
