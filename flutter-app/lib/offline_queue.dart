// Offline clocking: a sticker or tag scanned with no signal is kept on this phone
// with its scan time (by the server's clock, from the last answer), and sent by
// itself once the server can be reached. The server uses that scan time within its
// limits (api/lib/offline_clock.php) and marks the clocking "Offline".
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

class OfflineQueue {
  static const _key = 'avilonx.offlineQueue', _doneKey = 'avilonx.offlineSent';

  /// Replaced in tests: sending one kept scan, and who is signed in.
  static Future<Map<String, dynamic>> Function(Map<String, dynamic> item)? sender;
  static Future<String?> Function()? whoAmI;

  static Future<List<Map<String, dynamic>>> _read(String key) async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = jsonDecode(p.getString(key) ?? '[]');
      return [for (final x in list as List) Map<String, dynamic>.from(x as Map)];
    } catch (_) {
      return [];
    }
  }

  static Future<void> _write(String key, List<Map<String, dynamic>> list) async =>
      (await SharedPreferences.getInstance()).setString(key, jsonEncode(list));

  /// The scans waiting to be sent, oldest first.
  static Future<List<Map<String, dynamic>>> pending() => _read(_key);

  /// The last scans sent from the queue, newest first: the server's answers.
  static Future<List<Map<String, dynamic>>> sent() => _read(_doneKey);

  /// Keep a scan to send later. kind: 'sticker' or 'nfc'.
  static Future<Map<String, dynamic>> add({required String kind, required String value, int? raceId, required String user}) async {
    final scannedAt = await Backend.serverNow();
    final item = <String, dynamic>{
      'id': '${DateTime.now().microsecondsSinceEpoch}',
      'kind': kind,
      'value': value,
      'race_id': raceId,
      'user': user,
      'scanned_at': scannedAt.toIso8601String(),
      'synced_at': Backend.lastContactAt?.toUtc().toIso8601String(),
    };
    final list = await pending();
    // The same code or tag for the same race twice: keep the first scan only.
    if (!list.any((x) => x['kind'] == kind && x['value'] == value && x['race_id'] == raceId && x['user'] == user)) list.add(item);
    await _write(_key, list);
    return item;
  }

  static Future<void> remove(String id) async => _write(_key, (await pending())..removeWhere((x) => x['id'] == id));

  static Future<Map<String, dynamic>> _send(Map<String, dynamic> item) {
    final scannedAt = DateTime.parse(item['scanned_at'] as String);
    final syncedAt = DateTime.tryParse('${item['synced_at']}');
    final raceId = (item['race_id'] as num?)?.toInt();
    return item['kind'] == 'nfc'
        ? Api.clockTag(item['value'] as String, raceId: raceId, scannedAt: scannedAt, syncedAt: syncedAt)
        : Api.clockSticker(item['value'] as String, raceId: raceId, scannedAt: scannedAt, syncedAt: syncedAt);
  }

  static bool _flushing = false;

  /// Send what is waiting for the signed-in account. Stops at the first "no
  /// signal"; any answer from the server (clocked or refused) takes the scan off
  /// the list. Returns the answers.
  static Future<List<Map<String, dynamic>>> flush() async {
    if (_flushing) return [];
    _flushing = true;
    final answers = <Map<String, dynamic>>[];
    try {
      final list = await pending();
      if (list.isEmpty) return answers;
      final String? me;
      try {
        me = whoAmI != null ? await whoAmI!() : (await Api.profile())?.id;
      } catch (_) {
        return answers;   // still offline
      }
      if (me == null) return answers;   // signed out: kept for that account
      for (final item in list.where((x) => x['user'] == me)) {
        Map<String, dynamic> answer;
        try {
          answer = await (sender ?? _send)(item);
        } on ApiException catch (e) {
          if (e.isOffline) break;
          answer = {'status': 'rejected', 'message': e.message};
        }
        await remove(item['id'] as String);
        final done = {...item, 'status': answer['status'], 'message': answer['message'], 'pigeon_ring': answer['pigeon_ring'], 'race': answer['race'], 'sent_at': DateTime.now().toUtc().toIso8601String()};
        answers.add(done);
        final old = await sent();
        await _write(_doneKey, [done, ...old].take(20).toList());
      }
      return answers;
    } finally {
      _flushing = false;
    }
  }

  /// One line for a sent scan: "Sticker 123456: Clocked (offline time used)".
  static String describe(Map<String, dynamic> x) {
    final what = x['kind'] == 'nfc' ? 'Tag ${x['value']}' : 'Sticker ${x['value']}';
    final status = switch (x['status']) {
      'accepted' => 'clocked',
      'duplicate' => 'already clocked',
      _ => 'not clocked',
    };
    final msg = '${x['message'] ?? ''}'.trim();
    return '$what${x['pigeon_ring'] != null ? ' (${x['pigeon_ring']})' : ''}: $status${msg.isEmpty ? '' : '. $msg'}';
  }
}
