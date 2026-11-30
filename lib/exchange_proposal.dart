import 'package:flutter/material.dart';

class ExchangeProposalDialog extends StatefulWidget {
  const ExchangeProposalDialog({super.key, required this.listingTitle});

  final String listingTitle;

  @override
  State<ExchangeProposalDialog> createState() => _ExchangeProposalDialogState();
}

class _ExchangeProposalDialogState extends State<ExchangeProposalDialog> {
  final _form = GlobalKey<FormState>();
  final _toy = TextEditingController();
  final _venue = TextEditingController();
  final _details = TextEditingController();
  DateTime? _day;
  TimeOfDay? _time;
  bool _includeMeeting = false;
  bool _showScheduleError = false;
  bool _noteTooLong = false;

  @override
  void dispose() {
    _toy.dispose();
    _venue.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      useRootNavigator: false,
      initialDate: _day != null && !_day!.isBefore(DateUtils.dateOnly(now))
          ? _day
          : null,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (mounted && date != null) setState(() => _day = date);
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      useRootNavigator: false,
      initialTime: _time ?? TimeOfDay.now(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (mounted && time != null) setState(() => _time = time);
  }

  String get _dateLabel {
    final date = _day!;
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  String get _timeLabel {
    final time = _time!;
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  bool get _hasFutureMeeting {
    final day = _day;
    final time = _time;
    if (day == null || time == null) return false;
    return DateTime(day.year, day.month, day.day, time.hour, time.minute)
        .isAfter(DateTime.now());
  }

  void _submit() {
    final valid = _form.currentState!.validate();
    final validMeeting = !_includeMeeting || _hasFutureMeeting;
    setState(() {
      _showScheduleError = !validMeeting;
      _noteTooLong = false;
    });
    if (!valid || !validMeeting) return;
    final note = [
      'Іграшка з оголошення: ${String.fromCharCodes(widget.listingTitle.runes.take(90))}',
      'Друга іграшка для обміну: ${_toy.text.trim()}',
      if (_includeMeeting) 'Зустріч: $_dateLabel о $_timeLabel (місцевий час)',
      if (_includeMeeting) 'Громадське місце: ${_venue.text.trim()}',
      if (_details.text.trim().isNotEmpty) _details.text.trim(),
    ].join('\n');
    if (note.runes.length > 500) {
      setState(() => _noteTooLong = true);
      return;
    }
    Navigator.pop(context, note);
  }

  String? _requiredText(String? value) =>
      (value?.trim().length ?? 0) < 2 ? 'Заповніть це поле' : null;

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('Запропонувати обмін'),
        content: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.listingTitle,
                  style: Theme.of(context).textTheme.titleMedium),
              TextFormField(
                controller: _toy,
                maxLength: 90,
                decoration: const InputDecoration(
                    labelText: 'Друга іграшка для обміну'),
                validator: _requiredText,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Запропонувати зустріч'),
                value: _includeMeeting,
                onChanged: (value) => setState(() => _includeMeeting = value),
              ),
              if (_includeMeeting) ...[
                TextFormField(
                  controller: _venue,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Місто й громадське місце',
                    hintText: 'Наприклад, Полтава, вхід у бібліотеку',
                  ),
                  validator: _requiredText,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                        onPressed: _pickDate,
                        child: Text(_day == null ? 'Дата' : _dateLabel)),
                    OutlinedButton(
                        onPressed: _pickTime,
                        child: Text(_time == null ? 'Час' : _timeLabel)),
                  ],
                ),
                if (_showScheduleError && !_hasFutureMeeting)
                  Text('Виберіть майбутню дату й час.',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
              ],
              TextFormField(
                controller: _details,
                maxLength: 100,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Додаткові умови'),
              ),
              if (_noteTooLong)
                const Text(
                    'Скоротіть умови або назви. Пропозиція може містити до 500 символів.'),
              const Text(
                  'Домовленість бачать лише дорослі учасники. Вказуйте публічне місце зустрічі.'),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Назад')),
          FilledButton(
              onPressed: _submit, child: const Text('Надіслати пропозицію')),
        ],
      );
}
