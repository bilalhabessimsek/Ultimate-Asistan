import 'package:flutter/material.dart';

import '../screens/calendar_screen.dart';
import '../services/loop_reminders.dart';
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

/// 24 saatlik çizgi: işaretçiler 5 dakika adımında sürüklenir.
class _Timeline extends StatefulWidget {
  final List<int> times;
  final ValueChanged<List<int>> onChanged;

  const _Timeline({required this.times, required this.onChanged});

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  final GlobalKey _trackKey = GlobalKey();

  void _move(int index, Offset global) {
    final box = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || box.size.width <= 0) return;
    final local = box.globalToLocal(global);
    final minutes = (local.dx / box.size.width * 1440 / 5).round() * 5;
    final next = List<int>.from(widget.times);
    final value = minutes.clamp(0, loopMaxMinutes);
    if (next[index] == value) return;
    next[index] = value;
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final occupied = <double>[];
        final lanes = List<int>.filled(widget.times.length, 0);
        final ordered = List<int>.generate(widget.times.length, (i) => i)
          ..sort((a, b) => widget.times[a].compareTo(widget.times[b]));
        for (final i in ordered) {
          final x = (widget.times[i] / 1440 * width).clamp(20.0, width - 20.0);
          var lane = occupied.indexWhere((last) => x - last >= 44);
          if (lane < 0) lane = occupied.length;
          occupied.addAll(List<double>.filled(lane - occupied.length + 1, -1e9));
          occupied[lane] = x;
          lanes[i] = lane;
        }
        final trackY = 30.0 + (occupied.length > 1 ? (occupied.length - 1) * 20 : 0);

        return SizedBox(
          key: const Key('loop-timeline-track'),
          height: trackY + 39,
          child: Stack(
            key: _trackKey,
            children: [
              Positioned(
                top: trackY,
                left: 0,
                right: 0,
                height: 4,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF363636),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              for (final hour in [0, 4, 8, 12, 16, 20, 24])
                Positioned(
                  left: hour / 24 * width - 12,
                  top: trackY - 3,
                  width: 24,
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 10,
                        width: 1,
                        child: ColoredBox(color: Color(0xFF6A6A6A)),
                      ),
                      Text(
                        hour.toString().padLeft(2, '0'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFA4A4A4),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              for (var i = 0; i < widget.times.length; i++)
                Positioned(
                  key: ValueKey('loop-time-label-$i'),
                  left: (widget.times[i] / 1440 * width - 28).clamp(0.0, width - 56.0),
                  top: trackY - 30 - lanes[i] * 20,
                  width: 56,
                  child: Text(
                    loopTimeLabel(widget.times[i]),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              for (var i = 0; i < widget.times.length; i++)
                Positioned(
                  left: widget.times[i] / 1440 * width - 24,
                  top: trackY - 22,
                  child: Semantics(
                    slider: true,
                    label: '${i + 1}. tekrar saati',
                    value: loopTimeLabel(widget.times[i]),
                    increasedValue: loopTimeLabel(
                        (widget.times[i] + 5).clamp(0, loopMaxMinutes)),
                    decreasedValue: loopTimeLabel(
                        (widget.times[i] - 5).clamp(0, loopMaxMinutes)),
                    onIncrease: () => widget.onChanged([
                      for (var j = 0; j < widget.times.length; j++)
                        j == i
                            ? (widget.times[j] + 5).clamp(0, loopMaxMinutes)
                            : widget.times[j],
                    ]),
                    onDecrease: () => widget.onChanged([
                      for (var j = 0; j < widget.times.length; j++)
                        j == i
                            ? (widget.times[j] - 5).clamp(0, loopMaxMinutes)
                            : widget.times[j],
                    ]),
                    child: GestureDetector(
                      key: Key('loop-time-marker-$i'),
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (d) => _move(i, d.globalPosition),
                      onHorizontalDragUpdate: (d) => _move(i, d.globalPosition),
                      child: const SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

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
    await _reschedule();
  }

  Future<void> _persist() => _store.save(_state);

  /// Kayıt sonrası tüm hatırlatma alarmlarını yeniden kurar.
  Future<void> _reschedule({bool askPermission = false}) async {
    final reminders = LoopReminders();
    if (askPermission &&
        _state.events.any((e) => e.reminders.isNotEmpty) &&
        !await reminders.canSchedule()) {
      await reminders.requestPermission();
      if (mounted) {
        _toast('Tam zamanlı bildirim için izin verin.');
      }
    }
    await reminders.replace(loopAlarmPayload(_state, DateTime.now(), 8));
  }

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

  Widget _stepper(
    int value,
    VoidCallback minus,
    VoidCallback plus, {
    String? minusKey,
    String? plusKey,
  }) {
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
            key: minusKey == null ? null : Key(minusKey),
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
            key: plusKey == null ? null : Key(plusKey),
            onPressed: value >= 10 ? null : plus,
            icon: const Icon(Icons.add, size: 20),
            color: Colors.white,
            disabledColor: const Color(0xFF5C5C5C),
          ),
        ],
      ),
    );
  }

  Widget _reminderChip(String label, bool selected, VoidCallback onTap) {
    return SizedBox(
      height: 48,
      child: GestureDetector(
        onTap: onTap,
        child: Semantics(
          button: true,
          selected: selected,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF363636) : const Color(0xFF0C0C0C),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? const Color(0xFF363636) : const Color(0x1AFFFFFF),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: selected ? Colors.white : const Color(0xFFAFAFAF),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEventDialog({LoopEvent? event}) async {
    final isEditing = event != null;
    final nameController = TextEditingController(text: event?.name ?? '');
    final intervalController =
        TextEditingController(text: '${event?.interval ?? 1}');
    var timesPerDay = event?.timesPerDay ?? 1;
    var startDate = event?.startDate ?? formatDateKey(_today);
    var times = event != null && event.times.isNotEmpty
        ? List<int>.from(event.times)
        : loopDefaultTimes(timesPerDay);
    var reminders =
        event != null ? List<int>.from(event.reminders) : <int>[];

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
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _label('Kaç günde bir?'),
                            _field(intervalController,
                                keyboardType: TextInputType.number),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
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
                                  setSheetState(
                                      () => startDate = formatDateKey(picked));
                                }
                              },
                              child: Container(
                                height: 48,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                alignment: Alignment.centerLeft,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0C0C0C),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: const Color(0x1AFFFFFF)),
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
                          ],
                        ),
                      ),
                    ],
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
                        () => setSheetState(() {
                          timesPerDay--;
                          times = loopResizeTimes(times, timesPerDay);
                        }),
                        () => setSheetState(() {
                          timesPerDay++;
                          times = loopResizeTimes(times, timesPerDay);
                        }),
                        minusKey: 'loop-target-minus',
                        plusKey: 'loop-target-plus',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _label('Saatler'),
                  _Timeline(
                    times: times,
                    onChanged: (value) => setSheetState(() => times = value),
                  ),
                  const SizedBox(height: 12),
                  _label('Bildirim'),
                  Row(
                    children: [
                      for (final minutes in loopReminderOptions)
                        Expanded(
                          child: _reminderChip(
                            loopReminderLabel(minutes),
                            reminders.contains(minutes),
                            () => setSheetState(() {
                              if (reminders.contains(minutes)) {
                                reminders.remove(minutes);
                              } else {
                                reminders.add(minutes);
                              }
                            }),
                          ),
                        ),
                    ],
                  ),
                  if (reminders.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        formatReminderPreview(times, reminders),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFA4A4A4),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        final name = nameController.text.trim();
                        if (name.isEmpty) {
                          _toast('Rutin adı boş olamaz.', error: true);
                          return;
                        }
                        final n = int.tryParse(intervalController.text.trim());
                        final newEvent = LoopEvent(
                          id: event?.id ??
                              DateTime.now().microsecondsSinceEpoch.toString(),
                          name: name,
                          timesPerDay: timesPerDay.clamp(1, 10).toInt(),
                          interval: (n != null && n > 0) ? n : 1,
                          startDate: startDate,
                          times: loopResizeTimes(times, timesPerDay),
                          reminders: List<int>.from(reminders),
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
                        await _reschedule(askPermission: true);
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
      await _reschedule();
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
