import 'package:flutter/material.dart';

import '../screens/calendar_screen.dart';
import '../utils/loop_event_store.dart';
import '../utils/loop_events.dart';

const List<String> _monthNames = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

/// Bugünün tekrarlayan rutinlerini listeler; her satıra dokunarak işaretle,
/// uzun basınca ekleme/düzenleme dialog'unu açar.
class LoopEventsScreen extends StatefulWidget {
  const LoopEventsScreen({super.key});

  @override
  State<LoopEventsScreen> createState() => _LoopEventsScreenState();
}

class _LoopEventsScreenState extends State<LoopEventsScreen> {
  final LoopEventStore _store = LoopEventStore();
  LoopEventState _state = LoopEventState();
  bool _isLoading = true;
  final DateTime _today = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = await _store.load();
    if (!mounted) return;
    setState(() {
      _state = state;
      _isLoading = false;
    });
  }

  Future<void> _persist() => _store.save(_state);

  Future<void> _toggle(LoopEvent event) async {
    final next = tap(_state, event.id, _today, DateTime.now());
    _state = next;
    await _persist();
    if (!mounted) return;
    setState(() {});
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              error ? const Color(0xFF7F1D1D) : const Color(0xFF161B22),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  List<LoopEvent> get _dueEvents =>
      _state.events.where((e) => isDue(e, _today)).toList();

  Widget _buildEventTile(LoopEvent event) {
    final count = repetitionCount(_state, event.id, _today);
    final isDone = count >= event.timesPerDay;

    return GestureDetector(
      onTap: () => _toggle(event),
      onLongPress: () => _openEventDialog(event: event),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            Icon(
              isDone ? Icons.check_circle : Icons.radio_button_unchecked,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                event.name,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  decoration:
                      isDone ? TextDecoration.lineThrough : TextDecoration.none,
                ),
              ),
            ),
            Text(
              '$count/${event.timesPerDay}',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _eventMeta(event),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  String _eventMeta(LoopEvent event) {
    switch (event.repeat) {
      case LoopRepeat.daily:
        return '${event.timeOfDay} · Her gün';
      case LoopRepeat.everyNDays:
        return '${event.timeOfDay} · ${event.everyNDays} günde bir';
      case LoopRepeat.yearly:
        return '${event.timeOfDay} · Her yıl';
    }
  }

  Widget _buildAddTile() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: GestureDetector(
        onTap: () => _openEventDialog(),
        child: const Row(
          children: [
            SizedBox(
              height: 40,
              width: 40,
              child: Icon(Icons.add, color: Colors.black, size: 22),
            ),
            SizedBox(width: 12),
            Text(
              'Rutin ekle',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
        filled: true,
        fillColor: const Color(0xFF0D1117),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
      );

  Future<void> _openEventDialog({LoopEvent? event}) async {
    final isEditing = event != null;
    final nameController = TextEditingController(text: event?.name ?? '');
    final timeController = TextEditingController(text: event?.timeOfDay);
    final timesController = TextEditingController(text: '${event?.timesPerDay ?? 1}');
    final everyNDaysController =
        TextEditingController(text: '${event?.everyNDays ?? 2}');
    var timesPerDay = event?.timesPerDay ?? 1;
    var everyNDays = event?.everyNDays ?? 2;
    var repeatName = event?.repeat.name ?? LoopRepeat.daily.name;
    var startDate = event?.startDate ?? '';

    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF161B22),
          title: Text(
            isEditing ? 'Rutini Düzenle' : 'Rutin Ekle',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: _fieldDecoration('Rutin adı'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Günde kaç kez?',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                TextField(
                  controller: timesController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: _fieldDecoration('Günde kaç kez (1-10)'),
                  onChanged: (v) => timesPerDay = int.tryParse(v) ?? 1,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Tekrar',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                DropdownButtonFormField<String>(
                  initialValue: repeatName,
                  decoration: _fieldDecoration('Tekrar'),
                  items: const [
                    DropdownMenuItem(value: 'daily', child: Text('Her gün')),
                    DropdownMenuItem(value: 'everyNDays', child: Text('N günde bir')),
                    DropdownMenuItem(value: 'yearly', child: Text('Her yıl')),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => repeatName = v ?? 'daily'),
                ),
                if (repeatName == 'everyNDays') ...[
                  const SizedBox(height: 12),
                  const Text(
                    'N günde bir kaç kez?',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  TextField(
                    controller: everyNDaysController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: _fieldDecoration('Günde bir kaç kez (2)'),
                    onChanged: (v) => everyNDays = int.tryParse(v) ?? 2,
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Başlangıç tarihi',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        startDate.isEmpty ? formatDateKey(_today) : startDate,
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: _parseDate(startDate) ?? _today,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setDialogState(() => startDate = formatDateKey(picked));
                        }
                      },
                      child: const Icon(
                        Icons.calendar_today_outlined,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Saat (HH:mm)',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                TextField(
                  controller: timeController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: _fieldDecoration('Saat (HH:mm)'),
                  keyboardType: TextInputType.datetime,
                ),
              ],
            ),
          ),
          actions: [
            if (isEditing) TextButton(
              onPressed: () => Navigator.pop(ctx, 'delete'),
              child: const Text(
                'Sil',
                style: TextStyle(color: Colors.redAccent, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text(
                'Vazgeç',
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  _toast('Rutin adı boş olamaz.', error: true);
                  return;
                }
                final timeParts = timeController.text.trim().split(':');
                final hour = int.tryParse(timeParts.isNotEmpty ? timeParts[0] : '') ?? 8;
                final minute =
                    timeParts.length > 1 ? int.tryParse(timeParts[1]) ?? 0 : 0;
                final timeOfDay =
                    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

                final repeat = repeatName == 'everyNDays'
                    ? LoopRepeat.everyNDays
                    : repeatName == 'yearly'
                        ? LoopRepeat.yearly
                        : LoopRepeat.daily;

                final newEvents = List<LoopEvent>.from(_state.events);
                if (isEditing) {
                  final index = newEvents.indexWhere((e) => e.id == event.id);
                  if (index >= 0) {
                    newEvents[index] = LoopEvent(
                      id: event.id,
                      name: name,
                      timesPerDay: timesPerDay.clamp(1, 10).toInt(),
                      repeat: repeat,
                      startDate: startDate.isEmpty ? formatDateKey(_today) : startDate,
                      timeOfDay: timeOfDay,
                      everyNDays: everyNDays > 0 ? everyNDays : 2,
                    );
                  }
                } else {
                  newEvents.add(LoopEvent(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    name: name,
                    timesPerDay: timesPerDay.clamp(1, 10).toInt(),
                    repeat: repeat,
                    startDate: startDate.isEmpty ? formatDateKey(_today) : startDate,
                    timeOfDay: timeOfDay,
                    everyNDays: everyNDays > 0 ? everyNDays : 2,
                  ));
                }
                _state = LoopEventState(
                  events: newEvents,
                  log: _state.log,
                );
                await _persist();
                if (!mounted) return;
                Navigator.pop(context, 'save');
              },
              child: const Text(
                'Kaydet',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );

    if (result == 'delete') {
      final targetId = event!.id;
      _state = LoopEventState(
        events: _state.events.where((e) => e.id != targetId).toList(),
        log: _state.log,
      );
      await _persist();
      if (!mounted) return;
      setState(() {});
      _toast('Rutin silindi.');
    }
  }

  DateTime? _parseDate(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return DateTime(year, month, day);
  }

  @override
  Widget build(BuildContext context) {
    final dueEvents = _dueEvents;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BUGÜN · ${_today.day} ${_monthNames[_today.month - 1]} ${_today.year}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 15),
                if (_isLoading)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                else if (dueEvents.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'Bugün için rutin bulunmuyor.',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  )
                else
                  Column(
                    children: [
                      for (final event in dueEvents) _buildEventTile(event),
                    ],
                  ),
                const SizedBox(height: 15),
                _buildAddTile(),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
