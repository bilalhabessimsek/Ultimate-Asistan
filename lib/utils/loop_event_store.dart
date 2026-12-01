// Tekrarlayan rutinlerin senkronizasyon deposu: yerel ayar deposu (shared_preferences)
// + Supabase music_state kaydı arası yerel kazananlı (local wins) merge'i.

import 'dart:convert';

import 'package:ultimate_mobile/utils/loop_events.dart';
import 'package:ultimate_mobile/utils/settings_store.dart';

/// Yerel JSON boş değilse onu, boşsa uzak JSON'i kullanır (local wins).
LoopEventState mergeLoopState(String localJson, String remoteJson) {
  final source = localJson.trim().isNotEmpty ? localJson : remoteJson;
  final json = source.trim();
  if (json.isEmpty) return LoopEventState();
  return LoopEventState.fromJson(jsonDecode(json) as Map<String, dynamic>);
}

/// Loop Events durumunu yerel + uzak (SettingsStore / music_state) üzerinden yükler.
class LoopEventStore {
  Future<LoopEventState> load() async {
    final local = await SettingsStore().getLocal('loop_events');
    final remote = await SettingsStore().get('loop_events');
    return mergeLoopState(local, remote);
  }

  Future<void> save(LoopEventState state) async {
    await SettingsStore().setAll({'loop_events': jsonEncode(state.toJson())});
  }
}
