import 'package:flutter/material.dart';

enum PetGarment {
  none('Без одягу', Color(0xfff2ede6)),
  mint('М’ятний одяг', Color(0xff65bda9)),
  coral('Кораловий одяг', Color(0xffee8f82)),
  denim('Джинсова куртка', Color(0xff4976a0)),
  knit('В’язаний светр', Color(0xffa885bc)),
  raincoat('Дощовик', Color(0xffe7ae44)),
  explorer('Жилет мандрівника', Color(0xff829358)),
  formal('Оксамитовий жакет', Color(0xff744265));

  const PetGarment(this.label, this.color);
  final String label;
  final Color color;
}

enum PetHeadwear {
  none('Без головного убору'),
  bucket('Панамка'),
  cap('Кепка'),
  beanie('В’язана шапка'),
  beret('Берет');

  const PetHeadwear(this.label);
  final String label;
}

enum PetNeckwear {
  none('Без аксесуара'),
  bow('Бантик'),
  scarf('Шарфик'),
  bandana('Бандана');

  const PetNeckwear(this.label);
  final String label;
}

typedef PetLook = (PetGarment, PetHeadwear, PetNeckwear);

const petLookPresets = <(String, PetLook)>[
  ('Мандрівник', (PetGarment.explorer, PetHeadwear.cap, PetNeckwear.bandana)),
  ('Тепла прогулянка', (PetGarment.knit, PetHeadwear.beanie, PetNeckwear.scarf)),
  ('Після дощу', (PetGarment.raincoat, PetHeadwear.bucket, PetNeckwear.none)),
  ('Джинсовий день', (PetGarment.denim, PetHeadwear.cap, PetNeckwear.bandana)),
  ('На свято', (PetGarment.formal, PetHeadwear.beret, PetNeckwear.bow)),
];

PetLook? decodePetLook(Object? raw) {
  if (raw is! List || raw.length != 3) return null;
  final garment = PetGarment.values.asNameMap()[raw[0]];
  final head = PetHeadwear.values.asNameMap()[raw[1]];
  final neck = PetNeckwear.values.asNameMap()[raw[2]];
  return garment == null || head == null || neck == null ? null : (garment, head, neck);
}
