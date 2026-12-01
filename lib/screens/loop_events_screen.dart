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
/// uzun basınca düzenleme sayfasını açar.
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
    _state = tap(_state, event.id, _today, DateTime.now());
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
              error ? const Color(0xFF7F1D1D) : const Color(0xFF373737),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  List<LoopEvent> get _dueEvents =>
      _state.events.where((e) => isDue(e, _today)).toList();

  /// Kademeli onay kutusu: 1/3 alttan üçte bir, 3/3 tam dolu + tik.
  Widget _buildMark(LoopEvent event, int count) {
    final isDone = count >= event.timesPerDay;
    final progress = count <= 0
        ? 0.0
        : (count / event.timesPerDay).clamp(0.0, 1.0).toDouble();
    return Container(
      key: ValueKey('loop-mark-${event.id}'),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: count > 0 ? const Color(0xFFEEEEEE) : const Color(0xFF5E5E5E),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            FractionallySizedBox(
              key: ValueKey('loop-mark-fill-${event.id}'),
              heightFactor: progress,
              child: const ColoredBox(color: Color(0xFFF5F5F5)),
            ),
            if (isDone)
              const Icon(Icons.check, size: 18, color: Color(0xFF090909)),
          ],
        ),
      ),
    );
  }

  Widget _buildEventTile(LoopEvent event) {
    final count = repetitionCount(_state, event.id, _today);
    final isDone = count >= event.timesPerDay;
    final numberColor = count > 0 && !isDone
        ? const Color(0xFFF5F5F5)
        : const Color(0xFFA9A9A9);

    return GestureDetector(
      onTap: () => _toggle(event),
      onLongPress: () => _openEventDialog(event: event),
      child: Opacity(
        opacity: isDone ? 0.6 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 90),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF111111),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x10FFFFFF)),
          ),
          child: Row(
            children: [
              _buildMark(event, count),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      event.name,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.3,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        decorationColor: const Color(0xFFA6A6A6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatLoopEventMeta(event),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFA4A4A4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                    text: '$count',
                    style: TextStyle(
                      fontSize: 14,
                      color: numberColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const TextSpan(
                    text: '/',
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF868686),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  TextSpan(
                    text: '${event.timesPerDay}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF868686),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddTile() {
    return GestureDetector(
      onTap: () => _openEventDialog(),
      child: const SizedBox(
        height: 48,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, size: 18, color: Color(0xFFAFAFAF)),
            SizedBox(width: 8),
            Text(
              'Rutin ekle',
              style: TextStyle(fontSize: 14, color: Color(0xFFAFAFAF)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(fontSize: 13, color: Color(0xFFBABABA)),
        ),
      );

  Widget _field(
    TextEditingController controller, {
    String? hint,
    TextInputType? keyboardType,
    int? maxLength,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0x1AFFFFFF)),
    );
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      style: const TextStyle(fontSize: 14, color: Color(0xFFE9E9E9)),
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        filled: true,
        fillColor: const Color(0xFF0C0C0C),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: Color(0xFFB2B2B2)),
        ),
      ),
    );
  }

  Widget _stepper(int value, VoidCallback minus, VoidCallback plus) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C0C),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: value <= 1 ? null : minus,
            icon: const Icon(Icons.remove, size: 20),
            color: Colors.white,
            disabledColor: const Color(0xFF5C5C5C),
          ),
          SizedBox(
            width: 16,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.white),
            ),
          ),
          IconButton(
            onPressed: value >= 10 ? null : plus,
            icon: const Icon(Icons.add, size: 20),
            color: Colors.white,
            disabledColor: const Color(0xFF5C5C5C),
          ),
        ],
      ),
    );
  }

  String _repeatLabel(LoopRepeat repeat) => switch (repeat) {
        LoopRepeat.daily => 'Her gün',
        LoopRepeat.everyNDays => 'N günde bir',
        LoopRepeat.yearly => 'Her yıl',
      };

  Future<void> _openEventDialog({LoopEvent? event}) async {
    final isEditing = event != null;
    final nameController = TextEditingController(text: event?.name ?? '');
    final timeController = TextEditingController(text: event?.timeOfDay ?? '');
    final everyNDaysController =
        TextEditingController(text: '${event?.everyNDays ?? 2}');
    var timesPerDay = event?.timesPerDay ?? 1;
    var repeat = event?.repeat ?? LoopRepeat.daily;
    var startDate = event?.startDate ?? formatDateKey(_today);

    final result = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161616),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: Color(0x1AFFFFFF)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Center(
                    child: SizedBox(
                      width: 32,
                      height: 4,
                      child: ColoredBox(color: Color(0xFF575757)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text(
                        isEditing ? 'Rutini düzenle' : 'Yeni rutin',
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.6,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, size: 20),
                        color: const Color(0xFFACACAC),
                      ),
                    ],
                  ),
                  _label('Rutin adı'),
                  _field(
                    nameController,
                    hint: 'Örn. Dişlerini fırçala',
                    maxLength: 60,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Text(
                        'Günde kaç kez',
                        style: TextStyle(fontSize: 13, color: Color(0xFFBABABA)),
                      ),
                      const Spacer(),
                      _stepper(
                        timesPerDay,
                        () => setSheetState(() => timesPerDay--),
                        () => setSheetState(() => timesPerDay++),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _label('Tekrar şekli'),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C0C0C),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0x1AFFFFFF)),
                    ),
                    child: Row(
                      children: [
                        for (final option in LoopRepeat.values)
                          Expanded(
                            child: GestureDetector(
                              onTap: () =>
                                  setSheetState(() => repeat = option),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: repeat == option
                                      ? const Color(0xFF363636)
                                      : null,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  _repeatLabel(option),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: repeat == option
                                        ? Colors.white
                                        : const Color(0xFFAFAFAF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (repeat == LoopRepeat.everyNDays) ...[
                    const SizedBox(height: 16),
                    _label('Kaç günde bir?'),
                    _field(everyNDaysController, keyboardType: TextInputType.number),
                  ],
                  const SizedBox(height: 20),
                  _label('Başlangıç tarihi'),
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: _parseDate(startDate) ?? _today,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setSheetState(() => startDate = formatDateKey(picked));
                      }
                    },
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C0C0C),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0x1AFFFFFF)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              startDate,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFFE9E9E9),
                              ),
                            ),
                          ),
                          const Icon(Icons.calendar_today_outlined,
                              size: 20, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Row(
                    children: [
                      Text('Saat',
                          style: TextStyle(fontSize: 13, color: Color(0xFFBABABA))),
                      Spacer(),
                      Text('İsteğe bağlı',
                          style: TextStyle(fontSize: 13, color: Color(0xFF8E8E8E))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _field(
                    timeController,
                    hint: 'HH:mm',
                    keyboardType: TextInputType.datetime,
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        final name = nameController.text.trim();
                        if (name.isEmpty) {
                          _toast('Rutin adı boş olamaz.', error: true);
                          return;
                        }
                        final n = int.tryParse(everyNDaysController.text.trim());
                        final newEvent = LoopEvent(
                          id: event?.id ??
                              DateTime.now().microsecondsSinceEpoch.toString(),
                          name: name,
                          timesPerDay: timesPerDay.clamp(1, 10).toInt(),
                          repeat: repeat,
                          startDate: startDate,
                          timeOfDay: timeController.text.trim(),
                          everyNDays: (n != null && n > 0) ? n : 2,
                        );
                        final events = List<LoopEvent>.from(_state.events);
                        final index =
                            events.indexWhere((e) => e.id == newEvent.id);
                        if (index >= 0) {
                          events[index] = newEvent;
                        } else {
                          events.add(newEvent);
                        }
                        _state = LoopEventState(events: events, log: _state.log);
                        await _persist();
                        if (!mounted || !ctx.mounted) return;
                        Navigator.pop(ctx, 'save');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFAFAFA),
                        foregroundColor: const Color(0xFF1B1B1B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      child: const Text(
                        'Kaydet',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('İptal',
                              style: TextStyle(fontSize: 14, color: Color(0xFFB9B9B9))),
                        ),
                      ),
                      if (isEditing)
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(ctx, 'delete'),
                            child: const Text('Sil',
                                style: TextStyle(fontSize: 14, color: Color(0xFFB9B9B9))),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    if (result == 'delete' && event != null) {
      _state = LoopEventState(
        events: _state.events.where((e) => e.id != event.id).toList(),
        log: _state.log,
      );
      await _persist();
      _toast('Rutin silindi.');
    } else if (result == 'save') {
      _toast('Rutin kaydedildi');
    }
    if (!mounted) return;
    setState(() {});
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
    final allDone = dueEvents.isNotEmpty &&
        dueEvents.every(
          (e) =>
              repetitionCount(_state, e.id, _today) >= e.timesPerDay,
        );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'BUGÜN · ${_today.day} ${_monthNames[_today.month - 1]}',
                      style: const TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.4,
                        color: Color(0xFFAEAEAE),
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.loop, size: 19, color: Colors.white),
                  ],
                ),
                const SizedBox(height: 32),
                if (_isLoading)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                else if (dueEvents.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 80),
                    child: Column(
                      children: [
                        Icon(Icons.loop, size: 30, color: Color(0xFF777777)),
                        SizedBox(height: 16),
                        Text(
                          'Bugün rutin yok',
                          style: TextStyle(fontSize: 16, color: Color(0xFFAEAEAE)),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: [
                      for (final event in dueEvents)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildEventTile(event),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                _buildAddTile(),
                if (allDone)
                  const Padding(
                    padding: EdgeInsets.only(top: 32),
                    child: Text(
                      'Bugünlük hepsi bu.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Color(0xFFADADAD)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
