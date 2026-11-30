import 'package:flutter/material.dart';

class FairSquare extends StatelessWidget {
  const FairSquare({
    super.key,
    required this.browse,
    required this.prepare,
    required this.agreements,
  });

  final ValueChanged<bool> browse;
  final VoidCallback prepare, agreements;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFBF6EE),
        appBar: AppBar(title: const Text('Тока ярмарок')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFFFE6AD), Color(0xFFD6F4E8)]),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.storefront_rounded,
                        size: 48, color: Color(0xFF396759)),
                    const SizedBox(height: 8),
                    Text('Площа обміну',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 6),
                    const Text(
                        'Знайди іграшку для обміну або підготуй свою. Дорослі домовляться про зустріч.'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => browse(true),
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Знайти іграшку для обміну'),
              ),
              FilledButton.tonalIcon(
                onPressed: prepare,
                icon: const Icon(Icons.toys_outlined),
                label: const Text('Підготувати свою іграшку'),
              ),
              Card(
                  child: ListTile(
                onTap: () => browse(false),
                leading: const Icon(Icons.search),
                title: const Text('Усі оголошення'),
                trailing: const Icon(Icons.chevron_right),
              )),
              const SizedBox(height: 8),
              Card(
                  child: ListTile(
                onTap: agreements,
                leading: const Icon(Icons.lock_outline),
                title: const Text('Домовленості родини'),
                trailing: const Icon(Icons.chevron_right),
              )),
            ],
          ),
        ),
      );
}
