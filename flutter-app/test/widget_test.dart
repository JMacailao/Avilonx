import 'package:avilonx/format.dart';
import 'package:avilonx/screens/clock.dart';
import 'package:avilonx/screens/history.dart';
import 'package:avilonx/notifications.dart';
import 'package:avilonx/update.dart';
import 'package:avilonx/widgets/share_results.dart';
import 'package:avilonx/widgets/sticker_scan_box.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('format', () {
    test('database times without a zone are UTC, shown in PH time', () {
      expect(phDateTime('2026-11-30T05:30:55'), 'Nov 30, 2026, 1:30:55 PM');
      expect(phDateTime('2026-11-30 05:30:55+00:00'), 'Nov 30, 2026, 1:30:55 PM');
      expect(phTime('2026-11-30T16:00:00Z'), '12:00:00 AM');
      expect(phDateTime(null), '—');
    });

    test('PH today rolls over at 16:00 UTC', () {
      expect(phToday(DateTime.utc(2026, 11, 30, 15, 59)), '2026-11-30');
      expect(phToday(DateTime.utc(2026, 11, 30, 16, 0)), '2026-12-01');
    });

    test('flight time, speed and distance', () {
      expect(flightTime(5455), '01:30:55');
      expect(flightTime(-1), '—');
      expect(speed(1000.9234), '1,000.923');
      expect(km(91000), '91.00 km');
    });

    test('NFC tag IDs follow normalize_nfc_uid', () {
      expect(normalizeNfcUid('04:a2:b3:c4'), '04A2B3C4');
      expect(normalizeNfcUid('04A2B3C4D5E6F7'), '04A2B3C4D5E6F7');
      expect(normalizeNfcUid('E0:04:01:50:12:34:56:78'), 'E004015012345678');
      expect(normalizeNfcUid('123'), isNull);
      expect(normalizeNfcUid(''), '');
      expect(uidFromBytes([4, 162, 179, 196]), '04A2B3C4');
      expect(formatNfcUid('04A2B3C4'), '04:A2:B3:C4');
    });
  });

  group('Ready to Scan sheet', () {
    Future<ScanSheetState> pump(WidgetTester t, Map<String, dynamic> Function(String uid) reply, List<String> sent) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ScanSheet(useNfc: false, raceId: 7, clock: (uid, race) async {
            sent.add('$uid@$race');
            return reply(uid);
          }),
        ),
      ));
      expect(find.text('Ready to Scan'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      return t.state<ScanSheetState>(find.byType(ScanSheet));
    }

    testWidgets('a clocked tag shows Scan Complete, then Scan next goes back', (t) async {
      final sent = <String>[];
      final sheet = await pump(t, (_) => {'status': 'accepted', 'pigeon_ring': 'PHA-2026-1', 'received_at_utc': '2026-11-30T05:30:55', 'race': 'Lipa'}, sent);
      await sheet.onTag('04:a2:b3:c4');
      await t.pump();
      expect(sent, ['04A2B3C4@7']);
      expect(find.text('Scan Complete'), findsOneWidget);
      expect(find.text('PHA-2026-1 clocked'), findsOneWidget);
      await t.tap(find.text('Scan next'));
      await t.pump();
      expect(find.text('Ready to Scan'), findsOneWidget);
    });

    testWidgets('a refused tag shows Not clocked with the reason', (t) async {
      final sent = <String>[];
      final sheet = await pump(t, (_) => {'status': 'rejected', 'message': 'This tag is not entered in an open race.'}, sent);
      await sheet.onTag('04A2B3C4');
      await t.pump();
      expect(find.text('Not clocked'), findsOneWidget);
      expect(find.text('This tag is not entered in an open race.'), findsOneWidget);
    });

    testWidgets('a bad tag ID is not sent', (t) async {
      final sent = <String>[];
      final sheet = await pump(t, (_) => {'status': 'accepted'}, sent);
      await sheet.onTag('123');
      await t.pump();
      expect(sent, isEmpty);
      expect(find.text('Not clocked'), findsOneWidget);
    });
  });

  test('update check reads the GitHub release', () {
    final r = parseRelease({
      'tag_name': 'android-1.0.6',
      'assets': [
        {'name': 'AvilonX.apk', 'browser_download_url': 'https://github.com/x/AvilonX.apk'},
      ],
    });
    expect(r?.version, 10006);
    expect(r?.versionName, '1.0.6');
    final newer = parseRelease({'tag_name': 'android-1.1.0', 'assets': [{'name': 'AvilonX.apk', 'browser_download_url': 'https://github.com/x/AvilonX.apk'}]});
    expect(newer?.versionName, '1.1.0');
    expect(newer!.version > r!.version, isTrue);
    expect(versionNumber('1.10.0')! > versionNumber('1.9.9')!, isTrue);
    expect(parseRelease({'tag_name': 'v2', 'assets': []}), isNull);
    expect(parseRelease({'tag_name': 'android-1.0.6', 'assets': []}), isNull);
  });

  testWidgets('Clock log card: sticker code or NFC tag, result, time and reason', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(children: [
          StickerLogCard({'code': 'A7K2Q9', 'status': 'accepted', 'race_name': 'Lipa Derby', 'pigeon_ring': 'PH-1', 'created_at': '2026-12-01T01:41:07+00:00'}),
          StickerLogCard({'method': 'nfc', 'code': '04A2B3C4', 'status': 'rejected', 'message': 'Lipa Derby has not been released yet.', 'created_at': '2026-12-01T01:39:00+00:00'}),
          StickerLogCard({'method': 'telegram', 'code': 'TG1234', 'status': 'duplicate', 'created_at': '2026-12-01T01:38:00+00:00'}),
          StickerLogCard({'code': 'A7K2QG', 'status': 'rejected', 'message': 'This code does not match a sticker registered to you in any race. 9 tries left.', 'created_at': '2026-12-01T01:40:15+00:00'}),
        ]),
      ),
    ));
    expect(find.text('A7K2Q9'), findsOneWidget);
    expect(find.text('✓ Clocked'), findsOneWidget);
    expect(find.text('Dec 1, 2026, 9:41:07 AM'), findsOneWidget);
    expect(find.text('Lipa Derby · PH-1'), findsOneWidget);
    expect(find.text('✗ Not clocked'), findsNWidgets(2));
    expect(find.text('04:A2:B3:C4'), findsOneWidget);
    expect(find.text('NFC TAG  '), findsOneWidget);
    expect(find.text('TELEGRAM  '), findsOneWidget);
    expect(find.text('Lipa Derby has not been released yet.'), findsOneWidget);
    expect(find.textContaining('does not match a sticker'), findsOneWidget);
  });

  testWidgets('Sticker scan: camera box waits for a tap, code line with SEND, answer under it', (t) async {
    final code = TextEditingController();
    var sent = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          StickerScanBox(onCode: (v) => code.text = v),
          CodeSendRow(controller: code, onSend: () => sent++, sendKey: const Key('send')),
          const ScanResultCard(status: 'accepted', title: 'Clocked in Derby (Mayma Club)', detail: 'Ring PH-1'),
          const ScanResultCard(status: 'rejected', title: 'Not clocked', detail: 'Wrong code'),
        ]),
      ),
    ));
    expect(find.text('Tap to scan the sticker'), findsOneWidget); // camera off until tapped
    expect(find.text('Scan or type the code'), findsOneWidget);
    await t.enterText(find.byType(TextField), '482715');
    await t.tap(find.byKey(const Key('send')));
    expect(sent, 1);
    expect(find.text('SEND'), findsOneWidget);
    expect(find.text('Clocked in Derby (Mayma Club)'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  test('Member scratch code: exactly 6 digits', () {
    expect(sixDigitCode(' 482715 '), '482715');
    for (final bad in ['00000126', '48271', 'ABC123', '48 2715', '', null]) {
      expect(sixDigitCode(bad), isNull, reason: '$bad');
    }
  });

  testWidgets('Member sticker scan: other barcodes are skipped, the 6-digit code is taken; typing keeps 6 digits', (t) async {
    final code = TextEditingController();
    final read = <String>[];
    final box = GlobalKey<StickerScanBoxState>();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          StickerScanBox(key: box, onCode: read.add, accept: sixDigitCode, frameOnly: true, skippedHint: 'Only the 6-digit scratch code is read. Aim the frame at it.'),
          CodeSendRow(controller: code, onSend: () {}, sixDigits: true, fieldKey: const Key('code')),
        ]),
      ),
    ));
    box.currentState!.state = ScanBoxState.scanning; // as if the camera were on
    box.currentState!.found(['00000126', 'https://example.com']);
    await t.pump();
    expect(read, isEmpty, reason: 'the reference number and other codes are not taken');
    expect(find.text('Only the 6-digit scratch code is read. Aim the frame at it.'), findsOneWidget);
    expect(box.currentState!.state, ScanBoxState.scanning, reason: 'the camera keeps looking');
    box.currentState!.found(['00000126', ' 482715 ']);
    await t.pump();
    expect(read, ['482715']);
    expect(box.currentState!.state, ScanBoxState.read);
    await t.enterText(find.byKey(const Key('code')), '48a2-7159 99');
    expect(code.text, '482715');
    expect(scanFrameInsets.deflateRect(const Rect.fromLTWH(0, 0, 400, 210)), const Rect.fromLTRB(46, 30, 354, 170), reason: 'the scan window is the orange frame');
  });

  test('Notifications: the first check starts from the latest (old ones are not shown)', () {
    expect(nextAfter(null, 42), 42);
    expect(nextAfter(7, 42), 7);
  });

  testWidgets('Share results: a picture card with the race and the ranking', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: ShareResultsPage(title: 'Derby', subtitle: 'Mayma Club · 2026-12-03', rows: [
        ShareRow(rank: '1', name: 'SKY LOFT', ring: 'PH-1', time: '7:42:18 AM', speed: '1,234.567'),
        ShareRow(rank: '2', name: 'BLUE LOFT', ring: 'PH-2', time: '7:45:00 AM', speed: '1,200.000'),
      ]),
    ));
    expect(find.text('Derby'), findsOneWidget);
    expect(find.text('SKY LOFT'), findsOneWidget);
    expect(find.byKey(const Key('share-results')), findsOneWidget);
  });
}
