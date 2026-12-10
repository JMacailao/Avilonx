import 'package:avilonx/screens/club/entries.dart';
import 'package:avilonx/screens/club/shared_entries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> tall(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 4400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  test('each send of an entry in one line', () {
    expect(shareLine({'status': 'accepted', 'club_name': 'Other Club', 'race_name': 'Lipa Cup'}), 'Joined: Other Club · Lipa Cup');
    expect(shareLine({'status': 'pending', 'club_name': 'Other Club', 'race_name': 'Lipa Cup'}), 'Waiting: Other Club · Lipa Cup');
    expect(shareLine({'status': 'declined', 'club_name': 'B', 'race_name': 'R', 'reason': 'Not a member'}), 'Declined: B · R (Not a member)');
    expect(shareLine({'status': 'expired', 'club_name': 'B', 'race_name': 'R'}), 'Lapsed: B · R');
  });

  testWidgets('Enter a bird: Also join sends the saved entry to the races ticked', (t) async {
    await tall(t);
    final sent = <String>[];
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AddEntrySheet(
      race: {'id': 3, 'name': 'Lap 2', 'requires_bonding': false},
      members: [{'id': 9, 'full_name': 'Rico Santos', 'member_no': 'SR-001'}],
      birds: const [],
      entered: const [],
      save: (v) async => {'id': 77, ...v},
      targets: (member) async => member == 9
          ? [
              {'club_id': 2, 'club_name': 'Other Club', 'member_id': 40, 'member_no': 'OC-7', 'races': [
                {'id': 51, 'name': 'Lipa Cup', 'release_location': 'Lipa'},
                {'id': 52, 'name': 'Naga Derby', 'release_location': 'Naga'},
              ]},
            ]
          : [],
      share: (entry, races) async {
        sent.add('$entry:${races.join(',')}');
        return {'sent': races.length};
      },
    ))));
    await t.pumpAndSettle();
    expect(find.text('Also join'), findsNothing);
    await t.tap(find.text('Member'));
    await t.pumpAndSettle();
    await t.tap(find.text('Rico Santos (SR-001)').last);
    await t.pumpAndSettle();
    expect(find.text('Also join'), findsOneWidget);
    expect(find.text('Other Club · member OC-7'), findsOneWidget);
    await t.enterText(find.byKey(const Key('entry-ring')), 'pha-1100');
    await t.enterText(find.byKey(const Key('entry-sticker')), '00053026');
    await t.tap(find.byKey(const Key('also-join-52')));
    await t.pumpAndSettle();
    expect(t.widget<FilterChip>(find.byKey(const Key('also-join-52'))).selected, isTrue);
    await t.tap(find.text('Enter bird'));
    await t.pumpAndSettle();
    expect(sent, ['77:52']);
  });

  group('Shared entries screen', () {
    Map<String, dynamic> row(int id, {String status = 'pending', bool needsBird = false, bool found = false}) => {
          'id': id, 'status': status, 'pigeon_ring': 'PH-$id', 'member_no': 'OC-7', 'member_name': 'Ana Cruz', 'loft_name': 'Sky Loft',
          'from_club': 'Mayma Club', 'from_race': 'Share Race A', 'sent_by': 'admin', 'barcode': '0000094$id',
          'race_name': 'Lipa Cup', 'release_location': 'Lipa', 'needs_bird': needsBird, 'bird_found': found, 'created_at': '2026-12-10T03:00:00Z',
          if (status == 'declined') 'reason': 'Not a member here',
        };

    testWidgets('waiting entries: accept one, decline needs a reason, accept all', (t) async {
      await tall(t);
      final calls = <String>[];
      var rows = [row(1), row(2, needsBird: true)];
      await t.pumpWidget(MaterialApp(home: SharedEntriesScreen(
        load: (status) async => {'accept': true, 'counts': {'pending': rows.length, 'accepted': 0, 'declined': 0, 'expired': 0}, 'rows': status == 'pending' ? rows : []},
        decide: (ids, accept, reason) async {
          calls.add('${ids.join(',')}:$accept:$reason');
          return {'changed': ids.length, 'skipped': []};
        },
      )));
      await t.pumpAndSettle();
      expect(find.text('PH-1'), findsOneWidget);
      expect(find.text('Mayma Club'), findsNWidgets(2));
      expect(find.text('00000941'), findsOneWidget);
      expect(find.textContaining('bond PH-2 to this member on Bird bonding first'), findsOneWidget);
      await t.tap(find.byKey(const Key('se-accept-1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('se-decline-2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('se-decline-confirm-2')));
      await t.pumpAndSettle();
      expect(calls, ['1:true:']);
      await t.enterText(find.byKey(const Key('se-reason')), 'Not a member here');
      await t.tap(find.byKey(const Key('se-decline-confirm-2')));
      await t.pumpAndSettle();
      expect(calls.last, '2:false:Not a member here');
      await t.tap(find.byKey(const Key('se-accept-all')));
      await t.pumpAndSettle();
      await t.tap(find.text('Accept all').last);
      await t.pumpAndSettle();
      expect(calls.last, '1,2:true:');
      rows = [];
    });

    testWidgets('decided entries show who and why; the setting can be switched off', (t) async {
      await tall(t);
      final toggles = <bool>[];
      await t.pumpWidget(MaterialApp(home: SharedEntriesScreen(
        load: (status) async => {'accept': true, 'counts': {'pending': 0, 'declined': 1}, 'rows': status == 'declined' ? [row(3, status: 'declined')..['decided_by'] = 'otheradmin'] : []},
        setAccept: (on) async => toggles.add(on),
      )));
      await t.pumpAndSettle();
      expect(find.textContaining('Nothing waiting'), findsOneWidget);
      await t.tap(find.byKey(const Key('se-tab-declined')));
      await t.pumpAndSettle();
      expect(find.text('✗ Declined'), findsOneWidget);
      expect(find.textContaining('Declined by otheradmin'), findsOneWidget);
      expect(find.textContaining('Not a member here'), findsOneWidget);
      await t.tap(find.byKey(const Key('se-allow')));
      await t.pumpAndSettle();
      expect(toggles, [false]);
    });
  });
}
