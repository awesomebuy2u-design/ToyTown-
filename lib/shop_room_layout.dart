import 'package:flutter/material.dart';

class ShopRoomLayout {
  const ShopRoomLayout(
      {this.widthStep = 0,
      this.labels = const [''],
      this.clearedLabels = const {}});

  static const maxShelves = 4;
  static const maxLabelLength = 24;
  final int widthStep;
  final List<String> labels;
  final Set<int> clearedLabels;

  double get widthFactor => 1 + widthStep * .25;
  int get count => labels.length;

  String showcaseLabel(int shelf, String published) {
    if (shelf >= count) return published;
    final local = labels[shelf].trim();
    return local.isNotEmpty || clearedLabels.contains(shelf)
        ? local
        : published;
  }

  Map<String, Object> toJson() => {
        'width': widthStep,
        'labels': labels,
        if (clearedLabels.isNotEmpty)
          'cleared_labels': clearedLabels.toList()..sort(),
      };

  static ShopRoomLayout fromJson(Object? value) {
    if (value is! Map) return const ShopRoomLayout();
    final width = value['width'];
    final rawLabels = value['labels'];
    final labels = rawLabels is List && rawLabels.isNotEmpty
        ? [
            for (final raw in rawLabels.take(maxShelves))
              if (raw is String)
                String.fromCharCodes(raw.trim().runes.take(maxLabelLength))
              else
                ''
          ]
        : const [''];
    final cleared = value['cleared_labels'];
    return ShopRoomLayout(
      widthStep: width is int ? width.clamp(0, 3).toInt() : 0,
      labels: labels,
      clearedLabels: {
        if (cleared is List)
          for (final index in cleared)
            if (index is int &&
                index >= 0 &&
                index < labels.length &&
                labels[index].isEmpty)
              index,
      },
    );
  }
}

class ShopRoomEditor extends StatefulWidget {
  const ShopRoomEditor(
      {super.key,
      required this.layout,
      required this.workshop,
      this.publishedLabels = const []});
  final ShopRoomLayout layout;
  final bool workshop;
  final List<String> publishedLabels;

  @override
  State<ShopRoomEditor> createState() => _ShopRoomEditorState();
}

class _ShopRoomEditorState extends State<ShopRoomEditor> {
  late int _count = widget.layout.count;
  late int _width = widget.layout.widthStep;
  final _labelEdits = <int>{};
  late final _labels = List.generate(
      ShopRoomLayout.maxShelves,
      (index) => TextEditingController(
          text: widget.layout.showcaseLabel(
              index,
              index < widget.publishedLabels.length
                  ? widget.publishedLabels[index]
                  : '')));

  ShopRoomLayout _editedLayout() {
    final labels = [
      for (var i = 0; i < _count; i++)
        if (_labelEdits.contains(i))
          _labels[i].text.trim()
        else if (i < widget.layout.count)
          widget.layout.labels[i]
        else
          '',
    ];
    return ShopRoomLayout(widthStep: _width, labels: labels, clearedLabels: {
      for (var i = 0; i < _count; i++)
        if (labels[i].isEmpty &&
            (_labelEdits.contains(i) ||
                widget.layout.clearedLabels.contains(i)))
          i,
    });
  }

  void _setLabel(int index, String value) {
    _labelEdits.add(index);
    _labels[index].text = value;
  }

  @override
  void dispose() {
    for (final controller in _labels) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.workshop
                ? 'Облаштувати майстерню'
                : 'Облаштувати торгову залу')),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Ширина кімнати: ${100 + _width * 25}%'),
          Slider(
            key: const ValueKey('shop-room-width'),
            value: _width.toDouble(),
            max: 3,
            divisions: 3,
            label: '${100 + _width * 25}%',
            semanticFormatterCallback: (value) =>
                '${100 + value.round() * 25} відсотків',
            onChanged: (value) => setState(() => _width = value.round()),
          ),
          Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Полиці: $_count із ${ShopRoomLayout.maxShelves}'),
                IconButton(
                  key: const ValueKey('shop-room-fewer-shelves'),
                  tooltip: 'Прибрати останню полицю',
                  onPressed:
                      _count == 1 ? null : () => setState(() => _count--),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                IconButton(
                  key: const ValueKey('shop-room-more-shelves'),
                  tooltip: 'Додати полицю',
                  onPressed: _count == ShopRoomLayout.maxShelves
                      ? null
                      : () => setState(() => _count++),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ]),
          const SizedBox(height: 8),
          Text(widget.workshop
              ? 'Підписи майстерні залишаються лише в грі.'
              : 'Спершу збережи кімнату. Щоб підписи бачили відвідувачі, попроси дорослого опублікувати їх у торговій залі.'),
          for (var i = 0; i < _count; i++)
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          key: ValueKey('shop-room-label-$i'),
                          controller: _labels[i],
                          onChanged: (_) => _labelEdits.add(i),
                          maxLength: ShopRoomLayout.maxLabelLength,
                          decoration: InputDecoration(
                              labelText: 'Назва полиці ${i + 1}',
                              hintText: 'Напиши свій підпис'),
                        ),
                        Wrap(spacing: 6, children: [
                          for (final title in const [
                            'Дарую',
                            'Обміняю',
                            'Продам'
                          ])
                            ActionChip(
                              key: ValueKey('shop-room-choice-$i-$title'),
                              label: Text(title),
                              onPressed: () => _setLabel(i, title),
                            ),
                          if (!widget.workshop)
                            ActionChip(
                                key: ValueKey('shop-room-clear-label-$i'),
                                label: const Text('Без підпису'),
                                onPressed: () => _setLabel(i, '')),
                        ]),
                      ],
                    ))),
        ])),
        bottomNavigationBar: SafeArea(
            child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            key: const ValueKey('shop-room-save'),
            icon: const Icon(Icons.check),
            label: const Text('Зберегти кімнату'),
            onPressed: () => Navigator.pop(context, _editedLayout()),
          ),
        )),
      );
}
