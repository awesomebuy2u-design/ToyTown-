import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ShelfLabelApprovalScreen extends StatefulWidget {
  const ShelfLabelApprovalScreen({
    super.key,
    required this.labels,
    required this.publish,
    required this.close,
  });

  final List<String> labels;
  final Future<void> Function(List<String>) publish;
  final VoidCallback close;

  @override
  State<ShelfLabelApprovalScreen> createState() =>
      _ShelfLabelApprovalScreenState();
}

class _ShelfLabelApprovalScreenState extends State<ShelfLabelApprovalScreen> {
  bool busy = false, published = false;
  String? error;

  Future<void> submit() async {
    if (busy || published) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.publish(List.unmodifiable(widget.labels));
      if (mounted) setState(() => published = true);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(
        () => error = switch (e.code) {
          '22023' =>
            'Перевірте підписи. До 24 символів, без контактів і посилань.',
          '42501' => 'Доступ дорослого закінчився. Відкрийте кабінет ще раз.',
          _ => 'Не вдалося опублікувати. Спробуйте ще раз.',
        },
      );
    } catch (_) {
      if (mounted)
        setState(() => error = 'Не вдалося опублікувати. Спробуйте ще раз.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: widget.close),
      title: const Text('Підписи для відвідувачів'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Так полиці виглядатимуть у публічній вітрині. Перевірте, що немає імен дітей, адрес і контактів.',
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < widget.labels.length; i++)
            Card(
              child: ListTile(
                leading: const Icon(Icons.sell_outlined),
                title: Text('Полиця ${i + 1}'),
                subtitle: Text(
                  widget.labels[i].isEmpty ? 'Без підпису' : widget.labels[i],
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Публікація підписів не публікує оголошення. Вони, як і раніше, проходять окрему перевірку.',
          ),
          const SizedBox(height: 16),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (published) ...[
            const Text(
              'Вітрина доступна відвідувачам, коли в ній є хоча б одна підтверджена іграшка.',
            ),
            const Text(
              'Підписи опубліковано.',
              key: ValueKey('shelf-labels-published'),
            ),
            TextButton(
              onPressed: widget.close,
              child: const Text('Повернутися до крамниці'),
            ),
          ] else
            FilledButton.icon(
              key: const ValueKey('approve-public-shelf-labels'),
              onPressed: busy ? null : submit,
              icon: const Icon(Icons.storefront_outlined),
              label: Text(busy ? 'Публікуємо…' : 'Опублікувати підписи'),
            ),
        ],
      ),
    ),
  );
}
