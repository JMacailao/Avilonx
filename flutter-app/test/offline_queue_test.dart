import 'package:avilonx/api.dart';
import 'package:avilonx/offline_queue.dart';
import 'package:avilonx/screens/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final member = Profile(id: 'u-1', role: 'member', memberId: 3, clubId: 1);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OfflineQueue.sender = null;
    OfflineQueue.whoAmI = () async => 'u-1';
    Backend.serverOffset = Duration.zero;
    Backend.lastContactAt = DateTime.utc(2026, 12, 9, 1);
  });

  group('offline queue', () {
    test('a scan is kept with the server time and the last contact; the same scan once', () async {
      Backend.serverOffset = const Duration(minutes: 2);   // the phone is 2 minutes slow
      final item = await OfflineQueue.add(kind: 'sticker', value: '123456', raceId: 7, user: 'u-1');
      await OfflineQueue.add(kind: 'sticker', value: '123456', raceId: 7, user: 'u-1');
      final waiting = await OfflineQueue.pending();
      expect(waiting, hasLength(1));
      final scanned = DateTime.parse(item['scanned_at'] as String);
      expect(scanned.difference(DateTime.now().toUtc()).inSeconds, inInclusiveRange(118, 121));
      expect(item['synced_at'], '2026-12-09T01:00:00.000Z');
    });

    test('flush sends this account only, keeps the rest, stops with no signal', () async {
      await OfflineQueue.add(kind: 'sticker', value: '111111', user: 'u-1');
      await OfflineQueue.add(kind: 'nfc', value: '04A2B3C4', raceId: 7, user: 'u-1');
      await OfflineQueue.add(kind: 'sticker', value: '222222', user: 'someone-else');
      final sent = <String>[];
      var online = false;
      OfflineQueue.sender = (x) async {
        if (!online) throw ApiException(offlineMessage, 'offline');
        sent.add('${x['value']}');
        return x['kind'] == 'nfc' ? {'status': 'rejected', 'message': 'Not released.'} : {'status': 'accepted', 'pigeon_ring': 'PH-1'};
      };
      expect(await OfflineQueue.flush(), isEmpty);
      expect(await OfflineQueue.pending(), hasLength(3));
      online = true;
      final answers = await OfflineQueue.flush();
      expect(sent, ['111111', '04A2B3C4']);
      expect(answers.map((a) => a['status']), ['accepted', 'rejected']);
      expect((await OfflineQueue.pending()).single['user'], 'someone-else');
      final done = await OfflineQueue.sent();
      expect(OfflineQueue.describe(done.last), 'Sticker 111111 (PH-1): clocked');
      expect(OfflineQueue.describe(done.first), 'Tag 04A2B3C4: not clocked. Not released.');
    });

    test('a refusal from the server also takes the scan off the list', () async {
      await OfflineQueue.add(kind: 'sticker', value: '333333', user: 'u-1');
      OfflineQueue.sender = (x) async => throw ApiException('Sign in first.', '42501');
      final answers = await OfflineQueue.flush();
      expect(answers.single['message'], 'Sign in first.');
      expect(await OfflineQueue.pending(), isEmpty);
    });
  });

  group('Clocking screen with no signal', () {
    testWidgets('SEND with no signal: saved on the phone, listed as waiting', (t) async {
      t.view.physicalSize = const Size(1080, 4000);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      OfflineQueue.sender = (x) async => throw ApiException(offlineMessage, 'offline');
      await t.pumpWidget(MaterialApp(home: Scaffold(body: ClockScreen(
        profile: member,
        races: () async => [],
        send: (code, race) async => throw ApiException(offlineMessage, 'offline'),
      ))));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('sticker-code')), '654321');
      await t.tap(find.byKey(const Key('sticker-send')));
      await t.pumpAndSettle();
      expect(find.text('Saved on this phone – no signal'), findsOneWidget);
      expect(find.text('Waiting to send (1)'), findsOneWidget);
      expect(find.textContaining('Sticker 654321 · scanned'), findsOneWidget);
      expect((await OfflineQueue.pending()).single['value'], '654321');
    });

    testWidgets('the NFC sheet keeps a tag read with no signal', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: ScanSheet(useNfc: false, raceId: 7, offlineUser: 'u-1', clock: (uid, race) async => throw ApiException(offlineMessage, 'offline'))),
      ));
      await t.state<ScanSheetState>(find.byType(ScanSheet)).onTag('04:a2:b3:c4');
      await t.pumpAndSettle();
      expect(find.text('Saved offline'), findsOneWidget);
      final item = (await OfflineQueue.pending()).single;
      expect([item['kind'], item['value'], item['race_id']], ['nfc', '04A2B3C4', 7]);
    });
  });
}
