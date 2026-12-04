import 'package:flutter/material.dart';

class ShopRoomLayout {
  const ShopRoomLayout({this.widthStep = 0, this.labels = const ['']});

  static const maxShelves = 4;
  static const maxLabelLength = 24;
  final int widthStep;
  final List<String> labels;

  double get widthFactor => 1 + widthStep * .25;
  int get count => labels.length;

  Map<String, Object> toJson() => {'width': widthStep, 'labels': labels};

  static ShopRoomLayout fromJson(Object? value) {
    if (value is! Map) return const ShopRoomLayout();
    final width = value['width'];
    final rawLabels = value['labels'];
    return ShopRoomLayout(
      widthStep: width is int ? width.clamp(0, 3).toInt() : 0,
      labels: rawLabels is List && rawLabels.isNotEmpty
        ? [for (final raw in rawLabels.take(maxShelves))
            if (raw is String) String.fromCharCodes(raw.trim().runes.take(maxLabelLength)) else '']
        : const [''],
    );
  }
}

class ShopRoomEditor extends StatefulWidget {
  const ShopRoomEditor({super.key, required this.layout, required this.workshop});
  final ShopRoomLayout layout;
  final bool workshop;

  @override
  State<ShopRoomEditor> createState() => _ShopRoomEditorState();
}

class _ShopRoomEditorState extends State<ShopRoomEditor> {
  late int _count = widget.layout.count;
  late int _width = widget.layout.widthStep;
  late final _labels = List.generate(ShopRoomLayout.maxShelves, (index) =>
    TextEditingController(text: index < widget.layout.count ? widget.layout.labels[index] : ''));

  @override
  void dispose() {
    for (final controller in _labels) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.workshop ? 'Облаштувати майстерню' : 'Облаштувати торгову залу')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      Text('Ширина кімнати: ${100 + _width * 25}%'),
      Slider(
        key: const ValueKey('shop-room-width'),
        value: _width.toDouble(), max: 3, divisions: 3,
        label: '${100 + _width * 25}%',
        semanticFormatterCallback: (value) => '${100 + value.round() * 25} відсотків',
        onChanged: (value) => setState(() => _width = value.round()),
      ),
      Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('Полиці: $_count із ${ShopRoomLayout.maxShelves}'),
        IconButton(
          key: const ValueKey('shop-room-fewer-shelves'),
          tooltip: 'Прибрати останню полицю',
          onPressed: _count == 1 ? null : () => setState(() => _count--),
          icon: const Icon(Icons.remove_circle_outline),
        ),
        IconButton(
          key: const ValueKey('shop-room-more-shelves'),
          tooltip: 'Додати полицю',
          onPressed: _count == ShopRoomLayout.maxShelves ? null : () => setState(() => _count++),
          icon: const Icon(Icons.add_circle_outline),
        ),
      ]),
      const SizedBox(height: 8),
      Text(widget.workshop
        ? 'Підписи майстерні залишаються лише в грі.'
        : 'Спершу збережи кімнату. Щоб підписи бачили відвідувачі, попроси дорослого опублікувати їх у торговій залі.'),
      for (var i = 0; i < _count; i++)
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: ValueKey('shop-room-label-$i'),
              controller: _labels[i],
              maxLength: ShopRoomLayout.maxLabelLength,
              decoration: InputDecoration(labelText: 'Назва полиці ${i + 1}',
                hintText: 'Напиши свій підпис'),
            ),
            Wrap(spacing: 6, children: [
              for (final title in const ['Дарую', 'Обміняю', 'Продам'])
                ActionChip(
                  key: ValueKey('shop-room-choice-$i-$title'),
                  label: Text(title),
                  onPressed: () => _labels[i].text = title,
                ),
            ]),
          ],
        ))),
    ])),
    bottomNavigationBar: SafeArea(child: Padding(
      padding: const EdgeInsets.all(12),
      child: FilledButton.icon(
        key: const ValueKey('shop-room-save'),
        icon: const Icon(Icons.check),
        label: const Text('Зберегти кімнату'),
        onPressed: () => Navigator.pop(context, ShopRoomLayout(widthStep: _width,
          labels: [for (final controller in _labels.take(_count)) controller.text.trim()])),
      ),
    )),
  );
}
