// Rutin hatırlatmalarını Android AlarmManager'a devreden köprü.
// Android 12+ tam zamanlı alarm izni yoksa sistem inexact alarm kullanır.

import 'package:flutter/services.dart';

class LoopReminders {
  static const MethodChannel _channel =
      MethodChannel('ultimate_mobile/loop_reminders');

  Future<bool> canSchedule() async {
    try {
      return await _channel.invokeMethod<bool>('canSchedule') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod('requestPermission');
    } catch (_) {
      // Masaüstü/test: köprü yok, sessizce geç.
    }
  }

  /// Tüm rutin alarmlarını [alarms] ile değiştirir; eskileri iptal eder.
  Future<void> replace(List<Map<String, dynamic>> alarms) async {
    try {
      await _channel.invokeMethod('replace', alarms);
    } catch (_) {
      // Masaüstü/test: köprü yok, sessizce geç.
    }
  }
}
