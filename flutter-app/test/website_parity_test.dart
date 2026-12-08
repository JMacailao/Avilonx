// Website features brought to the app: member Overall results, the Race dropdown
// on the Sticker tab (starting on the latest race) and Check sticker.
import 'package:avilonx/api.dart';
import 'package:avilonx/club_logic.dart';
import 'package:avilonx/screens/clock.dart';
import 'package:avilonx/screens/club/check_sticker.dart';
import 'package:avilonx/screens/club/entries.dart';
import 'package:avilonx/screens/club/remarks.dart';
import 'package:avilonx/screens/member_overall.dart';
import 'package:avilonx/widgets/reader_status_card.dart';
import 'package:avilonx/widgets/telegram_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final member = Profile(id: 'u1', role: 'member', memberId: 1, clubId: 1, username: 'rico');

Future<void> tall(WidgetTester t) async {
  t.view.physicalSize = const Size(430 * 3, 2400 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  group('latest race', () {
    final now = DateTime.utc(2026, 12, 8, 3);
    test('the latest race already released comes first', () {
      final races = [
        {'id': 1, 'release_at_utc': '2026-12-06 22:00:00'},
        {'id': 2, 'release_at_utc': '2026-12-07 22:00:00'},
        {'id': 3, 'release_at_utc': '2026-12-09 22:00:00'}, // not released yet
      ];
      expect(latestRace(races, now)?['id'], 2);
    });
    test('none released: the newest; no races: null', () {
      expect(latestRace([{'id': 4}, {'id': 9}], now)?['id'], 9);
      expect(latestRace(const [], now), isNull);
    });
  });

  group('member Overall results', () {
    Map<String, dynamic> result() => {
          'category': {'id': 7, 'name': 'Superset', 'entry_code': 'SS', 'kind': 'points', 'club_name': 'Sample Club'},
          'laps': [
            {'lap': 1, 'race_name': 'Derby Lap 1', 'cutoff': 900, 'points': 1.1, 'released': true},
            {'lap': 2, 'race_name': null, 'cutoff': 900, 'points': 1.2, 'released': false, 'pending': true},
          ],
          'rows': [
            {'rank': 2, 'ring': 'PHA-1100', 'loft_name': 'Skyline', 'status': 'ok', 'total_points': 1.1, 'total_speed': 1180.5,
              'laps': [{'speed': 1180.5, 'points': 1.1}, {'speed': null, 'note': 'not raced yet'}]},
          ],
          'counts': {'ranked': 7, 'birds': 9, 'ko': 0},
        };

    testWidgets('own bird: rank of all ranked birds, each lap, Next race', (t) async {
      await tall(t);
      await t.pumpWidget(MaterialApp(home: MemberOverallScreen(
        load: () async => [{'id': 7, 'name': 'Superset', 'entry_code': 'SS', 'kind': 'points', 'club_name': 'Sample Club'}],
        compute: (id) async => result(),
      )));
      await t.pumpAndSettle();
      expect(find.text('#2 of 7'), findsOneWidget);
      expect(find.textContaining('Next race'), findsOneWidget);
      expect(find.text('Not raced yet'), findsOneWidget);
      expect(find.textContaining('1180.500 m/min · 1.1 pt'), findsOneWidget);
      await t.enterText(find.byKey(const Key('mo-search')), 'nothing');
      await t.pump();
      expect(find.text('None of your birds matches that search.'), findsOneWidget);
    });

    testWidgets('no categories: says so', (t) async {
      await t.pumpWidget(MaterialApp(home: MemberOverallScreen(load: () async => [], compute: (id) async => {})));
      await t.pumpAndSettle();
      expect(find.textContaining('No overall categories yet'), findsOneWidget);
    });
  });

  group('member Clocking', () {
    final races = [
      {'id': 5, 'name': 'Lap 1', 'release_location': 'Lucena', 'release_at_utc': '2026-12-01 22:00:00'},
      {'id': 6, 'name': 'Lap 2', 'release_location': 'Naga', 'release_at_utc': '2026-12-02 22:00:00'},
    ];

    testWidgets('the Sticker tab has a Race dropdown on the latest race; it is sent', (t) async {
      await tall(t);
      final sent = <int?>[];
      await t.pumpWidget(MaterialApp(home: Scaffold(body: ClockScreen(
        profile: member,
        races: () async => races,
        send: (code, race) async {
          sent.add(race);
          return {'status': 'accepted', 'race': 'Lap 2', 'pigeon_ring': 'PH-1'};
        },
      ))));
      await t.pumpAndSettle();
      expect(find.text('Lap 2 · Naga'), findsOneWidget);
      await t.enterText(find.byKey(const Key('sticker-code')), '123456');
      await t.tap(find.byKey(const Key('sticker-send')));
      await t.pumpAndSettle();
      expect(sent, [6]);
      expect(find.text('Clocked in Lap 2'), findsOneWidget);
    });

    testWidgets('a code that matched nothing: Clock anyway – Check sticker', (t) async {
      await tall(t);
      final saved = <List<int>>[];
      await t.pumpWidget(MaterialApp(home: Scaffold(body: ClockScreen(
        profile: member,
        races: () async => races,
        send: (code, race) async => {
          'status': 'rejected',
          'message': 'Sticker code not found.',
          'check_sticker': {'log_id': 31, 'minutes': 15, 'birds': [{'entry_id': 77, 'pigeon_ring': 'PH-1', 'race': 'Lap 2', 'club_name': 'Sample Club'}]},
        },
        saveCheck: (log, entry) async {
          saved.add([log, entry]);
          return {'status': 'accepted', 'check_sticker': true, 'race': 'Lap 2', 'pigeon_ring': 'PH-1', 'code': '123456'};
        },
      ))));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('sticker-code')), '123456');
      await t.tap(find.byKey(const Key('sticker-send')));
      await t.pumpAndSettle();
      expect(find.text('Not clocked'), findsOneWidget);
      await t.tap(find.byKey(const Key('check-open')));
      await t.pumpAndSettle();
      expect(find.text('PH-1 · Lap 2 (Sample Club)'), findsOneWidget);
      await t.tap(find.byKey(const Key('check-save')));
      await t.pumpAndSettle();
      expect(saved, [[31, 77]]);
      expect(find.text('Clocked – Check sticker in Lap 2'), findsOneWidget);
      expect(find.byKey(const Key('check-offer')), findsNothing);
    });
  });

  group('club Check sticker', () {
    Map<String, dynamic> list(String status) => {
          'allow': true,
          'counts': {'waiting': 2, 'accepted': 1, 'rejected': 0},
          'rows': status != 'waiting'
              ? []
              : [
                  {'id': 1, 'status': 'waiting', 'code': '123459', 'scratch_code': '123456', 'barcode': '00053026', 'pigeon_ring': 'PH-1', 'member_no': 'SR-001',
                    'member_name': 'Rico Santos', 'race_name': 'Lap 2', 'sent_at': '2026-12-07T23:10:00Z', 'speed_m_per_min': 1100.5, 'rank': 3},
                  {'id': 2, 'status': 'waiting', 'code': '654321', 'scratch_code': null, 'pigeon_ring': 'PH-2', 'race_name': 'Lap 2', 'sent_at': '2026-12-07T23:12:00Z'},
                ],
        };

    testWidgets('waiting birds: code against the sticker, accept, reject needs a reason', (t) async {
      await tall(t);
      final decided = <String>[];
      final allow = <bool>[];
      await t.pumpWidget(MaterialApp(home: CheckStickerScreen(
        load: (status, date) async => list(status),
        decide: (ids, accept, reason) async => decided.add('$ids $accept $reason'),
        setAllow: (on) async => allow.add(on),
      )));
      await t.pumpAndSettle();
      expect(find.text('Waiting 2'), findsOneWidget);
      expect(find.text('#3'), findsOneWidget);
      expect(find.text('Accept all'), findsOneWidget);
      await t.tap(find.byKey(const Key('cs-accept-1')));
      await t.pumpAndSettle();
      expect(decided, ['[1] true ']);
      await t.tap(find.byKey(const Key('cs-reject-2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cs-reject-confirm-2')));
      await t.pumpAndSettle();
      expect(decided.length, 1, reason: 'no reason: not sent');
      await t.enterText(find.byKey(const Key('cs-reason')), 'Other code on the bird');
      await t.tap(find.byKey(const Key('cs-reject-confirm-2')));
      await t.pumpAndSettle();
      expect(decided.last, '[2] false Other code on the bird');
      await t.tap(find.byKey(const Key('cs-allow')));
      await t.pumpAndSettle();
      expect(allow, [false]);
    });

    testWidgets('staff: no on/off switch; another tab with none says so', (t) async {
      await tall(t);
      await t.pumpWidget(MaterialApp(home: CheckStickerScreen(admin: false, load: (status, date) async => list(status), decide: (a, b, c) async {})));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('cs-allow')), findsNothing);
      await t.tap(find.text('Accepted 1'));
      await t.pumpAndSettle();
      expect(find.text('No accepted birds.'), findsOneWidget);
    });
  });

  group('Entry remarks ↔ overall categories', () {
    test('link text as on the website', () {
      expect(overallLinkText({'name': 'SUPERSET', 'kind': 'standard', 'laps': [{'cutoff': 900}, {'cutoff': 900}, {'cutoff': 900}]}), '🏆 SUPERSET · 3 laps · min 900 m/min');
      expect(overallLinkText({'name': 'KO', 'kind': 'knockout', 'laps': [{'cutoff': 700}, {'cutoff': 900}]}), '🏆 KO · 2 laps · min 700–900 m/min · knockout');
    });

    testWidgets('chips for each linked category, link one more, unlink with ×', (t) async {
      await tall(t);
      final cats = <Map<String, dynamic>>[
        {'id': 1, 'name': 'SUPERSET', 'kind': 'standard', 'remark_id': 5, 'remark_label': 'SS', 'laps': [{'cutoff': 900}]},
        {'id': 2, 'name': 'KNOCKOUT', 'kind': 'knockout', 'remark_id': null, 'remark_label': null, 'laps': [{'cutoff': 700}]},
      ];
      final calls = <String>[];
      await t.pumpWidget(MaterialApp(home: Scaffold(body: RemarksScreen(
        loadRemarks: () async => [{'id': 5, 'label': 'SS', 'sort_order': 1, 'is_active': true}],
        loadCategories: () async => cats,
        link: (remark, cat, {bool replace = false, bool unlink = false}) async {
          calls.add('$remark $cat ${unlink ? 'unlink' : 'link'}');
          final c = cats.firstWhere((x) => x['id'] == cat);
          c['remark_id'] = unlink ? null : remark;
          c['remark_label'] = unlink ? null : 'SS';
        },
      ))));
      await t.pumpAndSettle();
      expect(find.text('🏆 SUPERSET · 1 lap · min 900 m/min'), findsOneWidget);
      await t.tap(find.byKey(const Key('remark-link-5')));
      await t.pumpAndSettle();
      await t.tap(find.text('KNOCKOUT').last);
      await t.pumpAndSettle();
      expect(calls, ['5 2 link']);
      expect(find.text('🏆 KNOCKOUT · 1 lap · min 700 m/min · knockout'), findsOneWidget);
      await t.tap(find.descendant(of: find.byKey(const Key('remark-chip-5-1')), matching: find.byIcon(Icons.close)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('remark-confirm')));
      await t.pumpAndSettle();
      expect(calls.last, '5 1 unlink');
      expect(find.text('🏆 SUPERSET · 1 lap · min 900 m/min'), findsNothing);
    });
  });

  group('Race entries: overall laps', () {
    final lap = {
      'category_id': 1, 'name': 'SUPERSET', 'kind': 'standard', 'remark': 'SS', 'state': 'lap', 'lap': 2, 'laps': 5, 'min_speed': 900.0,
      'entered': 3, 'entered_before': 7, 'not_entered': 4,
      'earlier_birds': [{'member_id': 9, 'pigeon_ring': 'PHA-1100', 'member': 'SR-001 · Rico'}],
      'missing': [{'pigeon_ring': 'PHA-1101', 'member': 'SR-002 · Mara'}],
    };
    test('lines as on the website: lap, next, full', () {
      expect(overallLapLines(lap), [
        '🏆 SUPERSET · Lap 2 of 5 · tick SS · minimum 900 m/min',
        '3 birds entered with SS (Lap 1: 7). 4 birds from earlier laps not entered yet.',
        '⚠ Entered here without SS (in SUPERSET in an earlier lap, so this lap counts 0): PHA-1101 (SR-002 · Mara).',
      ]);
      expect(overallLapLines({...lap, 'state': 'next', 'lap': 3}).first, '🏆 SUPERSET · becomes Lap 3 of 5 when you tick SS · minimum 900 m/min');
      expect(overallLapLines({'name': 'SUPERSET', 'remark': 'SS', 'state': 'full', 'laps': 3, 'entered': 1}), [
        '🏆 SUPERSET is full (3 of 3 laps).',
        '⚠ SS ticked in this race does not count for SUPERSET (1 bird entered with it here). Add a lap on Overall results to count it.',
      ]);
      expect(entryRemarks('["SS","Fee paid"]'), ['SS', 'Fee paid']);
    });

    testWidgets('a bird of an earlier lap gets the remark ticked; category, type, pooling and remarks are saved', (t) async {
      await tall(t);
      Map<String, dynamic>? saved;
      await t.pumpWidget(MaterialApp(home: Scaffold(body: AddEntrySheet(
        race: {'id': 3, 'name': 'Lap 2', 'requires_bonding': false},
        members: [{'id': 9, 'full_name': 'Rico Santos', 'member_no': 'SR-001'}],
        birds: const [],
        entered: const [],
        remarks: const ['SS', 'Fee paid'],
        overallByRemark: const {'SS': 'SUPERSET'},
        laps: [lap],
        save: (v) async => saved = v,
      ))));
      await t.pumpAndSettle();
      expect(find.text('SS 🏆 SUPERSET'), findsOneWidget);
      await t.tap(find.text('Member'));
      await t.pumpAndSettle();
      await t.tap(find.text('Rico Santos (SR-001)').last);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('entry-ring')), 'pha-1100');
      await t.pumpAndSettle();
      expect(t.widget<FilterChip>(find.byKey(const Key('entry-remark-SS'))).selected, isTrue);
      expect(find.byKey(const Key('entry-auto-1')), findsOneWidget);
      await t.tap(find.byKey(const Key('entry-remark-Fee paid')));
      await t.tap(find.byKey(const Key('entry-pooling')));
      await t.enterText(find.byKey(const Key('entry-sticker')), '00053026');
      await t.pumpAndSettle();
      await t.tap(find.text('Enter bird'));
      await t.pumpAndSettle();
      expect(saved, {
        'race_id': 3, 'member_id': 9, 'pigeon_ring': 'PHA-1100', 'barcode': '00053026',
        'category': 'Open Category', 'race_type': 'Regular Race/Set', 'pooling': 1, 'remarks': ['SS', 'Fee paid'],
      });
    });
  });

  group('member Settings and My races', () {
    testWidgets('Clock by Telegram: connect, then connected with Disconnect', (t) async {
      await tall(t);
      var linked = false;
      final opened = <String>[];
      await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: TelegramCard(
        status: () async => {'eligible': true, 'ready': true, 'linked': linked, 'bot_username': 'AvilonXBot', 'reader_owner': false},
        link: () async => 'https://t.me/AvilonXBot?start=abc',
        unlink: () async => linked = false,
        open: (url) async => opened.add(url),
      )))));
      await t.pumpAndSettle();
      expect(find.textContaining('@AvilonXBot'), findsOneWidget);
      await t.tap(find.byKey(const Key('telegram-link')));
      await t.pumpAndSettle();
      expect(opened, ['https://t.me/AvilonXBot?start=abc']);
      linked = true;
      await t.tap(find.byKey(const Key('telegram-check')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('telegram-unlink')), findsOneWidget);
      await t.tap(find.byKey(const Key('telegram-unlink')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('telegram-unlink-confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('telegram-link')), findsOneWidget);
    });

    testWidgets('not a member: no Telegram card', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: TelegramCard(status: () async => {'eligible': false}))));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('telegram-card')), findsNothing);
    });

    testWidgets('loft reader: offline with taps waiting', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: ReaderStatusCard(load: () async => [
        {'name': 'Loft A', 'is_online': false, 'last_heartbeat_at': null, 'last_seen_at': null, 'pending_taps': 2},
      ]))));
      await t.pumpAndSettle();
      expect(find.text('Offline · last contact never'), findsOneWidget);
      expect(find.textContaining('2 taps waiting to send.'), findsOneWidget);
      expect(readerAgo('2026-12-08T03:00:00Z', DateTime.utc(2026, 12, 8, 3, 30)), '30 min ago');
    });
  });
}
