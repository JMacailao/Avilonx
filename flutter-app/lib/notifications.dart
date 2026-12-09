// Phone notifications: the app asks the AvilonX server for new ones (a race
// opened, a pigeon clocked, credits approved…) every 30 seconds while it is
// open, and about every 15 minutes in the background (Android's shortest
// interval), and shows each as a normal notification.
import 'dart:async';
import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'api.dart';
import 'config.dart';
import 'offline_queue.dart';

const _lastKey = 'avilonx.lastNotification';
final _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;
Timer? _timer;

/// The id to ask after: notifications already there when the app first runs are not shown.
int nextAfter(int? saved, int latest) => saved ?? latest;

Future<void> _init() async {
  if (_ready) return;
  await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  _ready = true;
}

/// New notifications from the server, shown on the phone. Safe to call often.
Future<void> checkNotifications() async {
  await sendOfflineScans();
  try {
    await _init();
    final prefs = await SharedPreferences.getInstance();
    var after = prefs.getInt(_lastKey);
    if (after == null) {
      after = nextAfter(null, (await Backend.rpc('my_last_notification') as num?)?.toInt() ?? 0);
      await prefs.setInt(_lastKey, after);
      return;
    }
    final list = await Backend.rpc('my_notifications', {'p_after': after});
    if (list is! List || list.isEmpty) return;
    for (final n in list.whereType<Map>()) {
      final id = (n['id'] as num).toInt();
      await _plugin.show(
        id: id % 100000,
        title: '${n['title']}',
        body: '${n['body']}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('avilonx', 'AvilonX', channelDescription: 'Races, clockings and credits', importance: Importance.high, priority: Priority.high),
        ),
      );
      if (id > after!) after = id;
    }
    await prefs.setInt(_lastKey, after!);
  } catch (_) {/* offline or signed out: try again later */}
}

/// Scans kept with no signal: sent now if the server answers, each answer shown.
Future<void> sendOfflineScans() async {
  try {
    final answers = await OfflineQueue.flush();
    if (answers.isEmpty) return;
    await _init();
    for (final x in answers) {
      await _plugin.show(
        id: 90000 + int.parse('${x['id']}'.substring('${x['id']}'.length - 4)),
        title: x['status'] == 'accepted' ? 'Offline scan sent' : 'Offline scan not clocked',
        body: OfflineQueue.describe(x),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('avilonx', 'AvilonX', channelDescription: 'Races, clockings and credits', importance: Importance.high, priority: Priority.high),
        ),
      );
    }
  } catch (_) {/* try again later */}
}

/// Signed in: ask for permission once, check now, every 30 seconds, and in the background.
Future<void> startNotifications() async {
  try {
    await _init();
    await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    await Workmanager().initialize(backgroundCheck);
    await Workmanager().registerPeriodicTask('avilonx-notifications', 'check', frequency: const Duration(minutes: 15));
  } catch (_) {/* notifications not available on this phone */}
  _timer?.cancel();
  _timer = Timer.periodic(const Duration(seconds: 30), (_) => checkNotifications());
  checkNotifications();
}

/// Signed out: no more checks (a new sign-in starts from the latest).
Future<void> stopNotifications() async {
  _timer?.cancel();
  _timer = null;
  try {
    await Workmanager().cancelAll();
    (await SharedPreferences.getInstance()).remove(_lastKey);
  } catch (_) {}
}

/// The background check (Android runs it about every 15 minutes).
@pragma('vm:entry-point')
void backgroundCheck() {
  Workmanager().executeTask((task, input) async {
    DartPluginRegistrant.ensureInitialized();
    await Server.load();
    await checkNotifications();
    return true;
  });
}
