// Races of all my clubs, and "This is me" when joining a club.
import 'package:avilonx/member_races_logic.dart';
import 'package:avilonx/screens/club/join_requests.dart';
import 'package:avilonx/screens/join_club.dart';
import 'package:avilonx/screens/member_races.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _fixture = <String, dynamic>{
  'clubs': [
    {'club_id': 1, 'club_name': 'JMB Club', 'is_on': true},
    {'club_id': 2, 'club_name': 'Lipa Flyers', 'is_on': true},
  ],
  'races': [
    {
      'race_id': 5, 'club_id': 1, 'club_name': 'JMB Club', 'name': 'Sunday Race', 'status': 'open', 'release_at_utc': '2026-12-06T22:00:00', 'race_date': '2026-12-07', 'is_on': true,
      'entries': [
        {'entry_id': 9, 'pigeon_ring': 'PH-1', 'barcode': '00000901', 'clocked': false, 'clocked_at_utc': null, 'also_in': [{'club_name': 'Lipa Flyers', 'race_name': 'Lipa Derby'}]},
      ],
    },
    {
      'race_id': 6, 'club_id': 2, 'club_name': 'Lipa Flyers', 'name': 'Lipa Derby', 'status': 'open', 'release_at_utc': '2026-12-06T23:00:00', 'race_date': '2026-12-07', 'is_on': true,
      'entries': [
        {'entry_id': 10, 'pigeon_ring': 'PH-1', 'barcode': '00000901', 'clocked': true, 'clocked_at_utc': '2026-12-07T03:04:05', 'also_in': [{'club_name': 'JMB Club', 'race_name': 'Sunday Race'}]},
      ],
    },
  ],
  'same_day': [
    {'race_date': '2026-12-07', 'clubs': ['JMB Club', 'Lipa Flyers'], 'race_count': 2},
  ],
};

void main() {
  group('the words', () {
    test('race line', () {
      expect(raceLine({'name': 'Sunday Race', 'club_name': 'Lipa Flyers', 'race_date': '2026-12-07', 'status': 'open'}), 'Sunday Race · Lipa Flyers · Dec 7 · Open');
      expect(raceLine({'name': 'Cup', 'club_name': 'JMB Club', 'race_date': null, 'status': 'draft'}), 'Cup · JMB Club · Release not set · Draft');
    });
    test('same-day notice', () {
      expect(sameDayText({'race_date': '2026-12-07', 'clubs': ['JMB Club', 'Lipa Flyers'], 'race_count': 2}), 'Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both.');
      expect(sameDayText({'race_date': '2026-12-07', 'clubs': ['A', 'B', 'C'], 'race_count': 3}), 'Dec 7: 3 races (A, B, C). One scan clocks all.');
    });
    test('also in', () {
      expect(alsoInText({'also_in': [{'club_name': 'Lipa Flyers', 'race_name': 'Lipa Derby'}]}), 'Also in: Lipa Flyers · Lipa Derby');
      expect(alsoInText({'also_in': []}), '');
    });
    test('claim line', () {
      expect(claimLine({'full_name': 'Ben Reyes', 'member_no': '7', 'loft_name': 'Reyes Loft'}), 'Ben Reyes (ID 7) · Loft: Reyes Loft');
    });
    test('filter by club', () {
      final races = List<Map<String, dynamic>>.from(_fixture['races'] as List);
      expect(filterRaces(races, 2).map((r) => r['race_id']), [6]);
      expect(filterRaces(races, null).length, 2);
    });
    test('main club first', () {
      final races = List<Map<String, dynamic>>.from(_fixture['races'] as List);
      expect(hasOtherClubs(races, 2), isTrue);
      expect(hasOtherClubs(filterRaces(races, 2), 2), isFalse);
      expect(hasOtherClubs(races, null), isFalse);
      expect(clubToggleText(false, 'JMB Club'), 'Show all my clubs');
      expect(clubToggleText(true, 'JMB Club'), 'Show only JMB Club');
    });
  });

  testWidgets('races list: main club only until all clubs are shown', (t) async {
    final ids = (List<Map<String, dynamic>>.from(_fixture['races'] as List)).map((r) => r['race_id']).toList();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: MemberRacesList(data: _fixture, mainClubId: 2, showAll: false)))));
    expect(find.byKey(const Key('race-6')), findsOneWidget);
    for (final id in ids.where((id) => id != 6)) {
      expect(find.byKey(Key('race-$id')), findsNothing);
    }
  });

  testWidgets('races list: same-day notice, all clubs, my birds', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: MemberRacesList(data: _fixture)))));
    expect(find.text('Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both.'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNWidgets(2));
    await t.tap(find.byKey(const Key('race-5')));
    await t.pumpAndSettle();
    expect(find.text('Not clocked'), findsOneWidget);
    expect(find.text('Also in: Lipa Flyers · Lipa Derby'), findsOneWidget);
    // No club picker: the races of all my clubs show (the club is in each line).
    expect(find.byKey(const Key('race-club-filter')), findsNothing);
  });

  testWidgets('one club: no club picker either', (t) async {
    final one = {..._fixture, 'clubs': [(_fixture['clubs'] as List).first], 'same_day': []};
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: MemberRacesList(data: one)))));
    expect(find.byKey(const Key('race-club-filter')), findsNothing);
  });

  testWidgets('"This is me": a record with an account cannot be chosen; new member by default', (t) async {
    int? picked = -1;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ClaimChoices(
          matches: const [
            {'id': 7, 'member_no': '7', 'full_name': 'Ben Reyes', 'loft_name': 'Reyes Loft', 'has_account': false},
            {'id': 8, 'member_no': '8', 'full_name': 'BEN reyes', 'loft_name': 'Old Loft', 'has_account': true},
          ],
          value: null,
          onChanged: (v) => picked = v,
        ),
      ),
    ));
    expect(find.text('Ben Reyes (ID 7) · Loft: Reyes Loft'), findsOneWidget);
    expect(find.text('already has an account'), findsOneWidget);
    expect(find.text('I am a new member'), findsOneWidget);
    await t.tap(find.byKey(const Key('claim-8')));
    expect(picked, -1);
    await t.tap(find.byKey(const Key('claim-7')));
    expect(picked, 7);
  });

  testWidgets('admin: same name and loft as a member with a login — warned before a second member is made', (t) async {
    final req = {
      'id': 5, 'full_name': 'Ana Cruz', 'loft_name': 'Sky Loft', 'clubs': 'Lipa Flyers', 'created_at': '2026-11-28T02:00:00+00:00', 'suggested_member_id': null,
      'name_matches': [{'id': 1, 'member_no': '1', 'full_name': 'Ana Cruz', 'loft_name': 'Sky Loft', 'has_login': true}],
      'loft_matches': [{'id': 1, 'member_no': '1', 'full_name': 'Ana Cruz', 'loft_name': 'Sky Loft', 'has_login': true}],
    };
    await t.pumpWidget(MaterialApp(home: JoinRequestsScreen(load: () async => {'next_member_no': 51, 'requests': [req]}, decide: (ids, approve, nos, links) async => 1)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('join-login-warn-5')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('join-approve-5')));
    await t.tap(find.byKey(const Key('join-approve-5')));
    await t.pumpAndSettle();
    expect(find.textContaining('This makes a second member with the same name and loft as Ana Cruz (ID 1)'), findsOneWidget);
  });

  testWidgets('admin: "Member says this is them"', (t) async {
    final req = {
      'id': 4, 'full_name': 'Ben Reyes', 'loft_name': 'Reyes Loft', 'clubs': 'Lipa Flyers', 'created_at': '2026-11-28T02:00:00+00:00', 'suggested_member_id': 7, 'claim_member_id': 7,
      'name_matches': [{'id': 7, 'member_no': '7', 'full_name': 'Ben Reyes', 'loft_name': 'Reyes Loft', 'has_login': false}],
      'loft_matches': [{'id': 7, 'member_no': '7', 'full_name': 'Ben Reyes', 'loft_name': 'Reyes Loft', 'has_login': false}],
    };
    await t.pumpWidget(MaterialApp(home: JoinRequestsScreen(load: () async => {'next_member_no': 51, 'requests': [req]}, decide: (ids, approve, nos, links) async => 1)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('join-claimed-4')), findsOneWidget);
    expect(find.text('Member says this is them'), findsOneWidget);
  });
}
