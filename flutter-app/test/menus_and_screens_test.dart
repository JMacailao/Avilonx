import 'package:avilonx/club_admin_logic.dart';
import 'package:avilonx/screens/club/change_history.dart';
import 'package:avilonx/screens/club/join_requests.dart';
import 'package:avilonx/screens/club/overall.dart';
import 'package:avilonx/screens/club/overall_editor.dart';
import 'package:avilonx/widgets/common.dart';
import 'package:avilonx/widgets/menu_grid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<String> keys(List<MenuGroup> groups) => [for (final g in groups) for (final t in g.tiles) t.key];

void main() {
  group('More menus', () {
    test('administrators see every club screen of the website', () {
      expect(keys(menuFor(clubMenu, admin: true)), containsAll([
        'club-entries', 'club-scan-sheet', 'club-showup', 'club-race-results', 'club-overall', 'club-results', 'club-join-requests', 'club-birds',
        'club-readers', 'club-points', 'club-coordinates', 'club-history', 'club-team', 'club-billing', 'club-settings', 'club-remarks',
      ]));
    });
    test('staff do not see administrator screens', () {
      final staff = keys(menuFor(clubMenu, admin: false));
      expect(staff, containsAll(['club-entries', 'club-birds', 'club-readers', 'club-history']));
      for (final k in ['club-join-requests', 'club-team', 'club-billing', 'club-settings', 'club-remarks']) {
        expect(staff, isNot(contains(k)), reason: k);
      }
      expect(menuFor(clubMenu, admin: false).every((g) => g.tiles.isNotEmpty), isTrue, reason: 'no empty groups');
    });
    test('members: My birds, My coordinates, Overall results, Join a club', () {
      expect(keys(memberMenu), ['member-birds', 'member-coordinates', 'member-overall', 'member-join']);
    });

    testWidgets('tiles in groups, two per row on a phone, a badge, a tap opens', (t) async {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final opened = <String>[];
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: MenuGrid(groups: menuFor(clubMenu, admin: true), badges: const {'club-join-requests': 3}, onOpen: opened.add))),
      ));
      expect(find.text('RACE DAY'), findsOneWidget);
      expect(find.text('MEMBERS & BIRDS'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      final a = t.getRect(find.byKey(const Key('club-entries'))), b = t.getRect(find.byKey(const Key('club-scan-sheet')));
      expect(a.top, b.top, reason: 'side by side');
      expect(a.width, greaterThan(150));
      await t.tap(find.byKey(const Key('club-scan-sheet')));
      expect(opened, ['club-scan-sheet']);
    });
  });

  group('Member requests', () {
    final dupe = {
      'id': 1, 'full_name': 'Ben Reyes', 'loft_name': 'Hill Loft', 'clubs': 'Lipa Flyers', 'created_at': '2026-11-28T02:00:00+00:00',
      'name_matches': [{'id': 7, 'member_no': '7', 'full_name': 'Ben Reyes', 'loft_name': 'Old Loft'}],
      'loft_matches': [{'id': 9, 'member_no': '9', 'full_name': 'Ana Diaz', 'loft_name': 'Hill Loft'}],
    };
    final fresh = {'id': 2, 'full_name': 'Carla Cruz', 'loft_name': 'Sun Loft', 'clubs': 'Lipa Flyers', 'created_at': '2026-11-28T02:00:00+00:00', 'name_matches': [], 'loft_matches': []};

    test('the warning names each matching member with Member ID and loft', () {
      expect(duplicateLines(dupe), [
        'Name already in your club: Ben Reyes (ID 7, Old Loft)',
        'Loft name already in your club: Ana Diaz (ID 9, Hill Loft)',
      ]);
      expect(duplicateLines(fresh), isEmpty);
    });

    testWidgets('yellow warning, green line, Approve sends the Member ID', (t) async {
      final sent = <String>[];
      await t.pumpWidget(MaterialApp(
        home: JoinRequestsScreen(
          load: () async => {'next_member_no': 51, 'requests': [dupe, fresh]},
          decide: (ids, approve, nos, links) async {
            sent.add('$ids $approve $nos $links');
            return 1;
          },
        ),
      ));
      await t.pumpAndSettle();
      final warn = t.widget<Note>(find.byKey(const Key('join-dup-1'))), ok = t.widget<Note>(find.byKey(const Key('join-dup-2')));
      expect(warn.kind, NoteKind.warn);
      expect(warn.text, contains('Name already in your club: Ben Reyes (ID 7, Old Loft)'));
      expect(warn.text, contains('Loft name already in your club: Ana Diaz (ID 9, Hill Loft)'));
      expect(ok.kind, NoteKind.ok);
      expect(ok.text, newToClubText);
      expect(t.widget<TextField>(find.byKey(const Key('join-no-1'))).controller!.text, '51');
      expect(t.widget<TextField>(find.byKey(const Key('join-no-2'))).controller!.text, '52');
      await t.ensureVisible(find.byKey(const Key('join-approve-1')));
      await t.tap(find.byKey(const Key('join-approve-1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('join-confirm')));
      await t.pumpAndSettle();
      expect(sent, ['[1] true [51] [null]']);
    });
  });

  testWidgets('Approve as: the suggested member is picked, the merge is sent, a member with a login cannot be picked', (t) async {
    final sent = <String>[];
    final req = {
      'id': 4, 'full_name': 'carlo SANTOS', 'loft_name': 'santos loft', 'clubs': 'Lipa Flyers', 'created_at': '2026-11-28T02:00:00+00:00', 'suggested_member_id': 7,
      'name_matches': [{'id': 7, 'member_no': 'CS-1', 'full_name': 'Carlo Santos', 'loft_name': 'Santos Loft', 'has_login': false},
                       {'id': 8, 'member_no': 'CS-2', 'full_name': 'Carlo Santos', 'loft_name': 'Old Loft', 'has_login': true}],
      'loft_matches': [{'id': 7, 'member_no': 'CS-1', 'full_name': 'Carlo Santos', 'loft_name': 'Santos Loft', 'has_login': false}],
    };
    await t.pumpWidget(MaterialApp(
      home: JoinRequestsScreen(
        load: () async => {'next_member_no': 60, 'requests': [req]},
        decide: (ids, approve, nos, links) async {
          sent.add('$ids $approve $links');
          return 1;
        },
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('Merge into Carlo Santos (ID CS-1, Santos Loft)'), findsOneWidget);
    expect(find.byKey(const Key('join-no-4')), findsNothing, reason: 'merging keeps the Member ID');
    expect(mergeCandidates(req).map((m) => m['id']), [7, 8], reason: 'each member once');
    await t.ensureVisible(find.byKey(const Key('join-as-4')));
    await t.tap(find.byKey(const Key('join-as-4')));
    await t.pumpAndSettle();
    final taken = t.widget<DropdownMenuItem<int>>(find.ancestor(of: find.text('Merge into Carlo Santos (ID CS-2, Old Loft) · has their own login').last, matching: find.byType(DropdownMenuItem<int>)));
    expect(taken.enabled, isFalse);
    await t.tap(find.text('A new member').last);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byKey(const Key('join-no-4'))).controller!.text, '60', reason: 'a new member gets the next Member ID');
    await t.tap(find.byKey(const Key('join-as-4')));
    await t.pumpAndSettle();
    await t.tap(find.text('Merge into Carlo Santos (ID CS-1, Santos Loft)').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-approve-4')));
    await t.tap(find.byKey(const Key('join-approve-4')));
    await t.pumpAndSettle();
    expect(find.textContaining('merged into Carlo Santos (ID CS-1)'), findsOneWidget);
    await t.tap(find.byKey(const Key('join-confirm')));
    await t.pumpAndSettle();
    expect(sent, ['[4] true [7]']);
  });

  group('Change history', () {
    final rows = [
      {'id': 3, 'table_name': 'races', 'action': 'update', 'changed_by_name': 'admin', 'changed_at': '2026-12-01T01:00:00+00:00',
       'old_data': {'id': 1, 'name': 'Derby', 'status': 'draft', 'updated_at': 'x'}, 'new_data': {'id': 1, 'name': 'Derby', 'status': 'open', 'updated_at': 'y'}},
      {'id': 2, 'table_name': 'race_entries', 'action': 'insert', 'changed_by_name': 'staff1', 'changed_at': '2026-12-01T00:30:00+00:00',
       'old_data': null, 'new_data': {'id': 5, 'pigeon_ring': 'PH-1'}},
    ];
    test('an event row (account merged) shows the event', () {
      expect(historyTitle({'table_name': 'member_link', 'action': 'update', 'new_data': {'event': 'Account merged into member', 'member': 'Carlo Santos (ID CS-1)'}}), 'Account merged into member');
      expect(historyWhat({'table_name': 'member_link', 'action': 'update', 'new_data': {'event': 'Account merged into member', 'member': 'Carlo Santos (ID CS-1)'}}), 'Carlo Santos (ID CS-1)');
    });
    test('title, what and the changed fields', () {
      expect(historyTitle(rows[0]), 'Race changed');
      expect(historyWhat(rows[0]), 'Derby');
      expect(historyChanges(rows[0]), ['status: draft → open']);
      expect(historyTitle(rows[1]), 'Race entry added');
      expect(historyWhat(rows[1]), 'PH-1');
      expect(historyChanges(rows[1]), isEmpty);
    });
    testWidgets('list with a filter by kind', (t) async {
      await t.pumpWidget(MaterialApp(home: ChangeHistoryScreen(load: () async => rows)));
      await t.pumpAndSettle();
      expect(find.text('Race changed · Derby'), findsOneWidget);
      expect(find.text('Race entry added · PH-1'), findsOneWidget);
      expect(find.text('status: draft → open'), findsOneWidget);
      await t.tap(find.widgetWithText(ChoiceChip, 'Entries'));
      await t.pumpAndSettle();
      expect(find.text('Race changed · Derby'), findsNothing);
      expect(find.text('Race entry added · PH-1'), findsOneWidget);
    });
  });

  testWidgets('a screen opened from a menu has a back arrow; the first screen has none', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold(body: AvHeader(title: 'More'))));
    expect(find.byKey(const Key('header-back')), findsNothing);
    nav.currentState!.push(MaterialPageRoute(builder: (_) => const Scaffold(body: AvHeader(title: 'Loft readers'))));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('header-back')), findsOneWidget);
    await t.tap(find.byKey(const Key('header-back')));
    await t.pumpAndSettle();
    expect(find.text('Loft readers'), findsNothing);
    expect(find.text('More'), findsOneWidget);
  });

  testWidgets('Overall results: ranked rows, blank laps, K.O. and the checks', (t) async {
    final asked = <int>[];
    Map<String, dynamic> lap(num? speed, num? points, [String? note]) => {'speed': speed, 'points': points, 'note': note};
    await t.pumpWidget(MaterialApp(
      home: OverallResultsScreen(
        load: () async => [{'id': 5, 'name': 'KNOCKOUT1', 'entry_code': 'K1', 'kind': 'knockout', 'laps': []}],
        compute: (id) async {
          asked.add(id);
          return {
            'kind': 'knockout', 'entry_code': 'K1', 'counts': {'ranked': 1},
            'flags': ['Ring OV-1 (Alpha Loft) and OV-1 (Delta Loft): the same ring under different lofts. Check the loft names.'],
            'laps': [{'lap': 1, 'released': true, 'valid': 1, 'found': 2, 'cutoff': 800, 'points': 1}, {'lap': 2, 'released': true, 'valid': 1, 'found': 1, 'cutoff': 800, 'points': 1.3}],
            'rows': [
              {'rank': 1, 'status': 'live', 'loft_name': 'Alpha Loft', 'ring': 'OV-1', 'total_points': 2.3, 'total_speed': 1900, 'laps': [lap(1000, 1), lap(900, 1.3)]},
              {'rank': null, 'status': 'ko', 'ko_lap': 1, 'loft_name': 'Beta Loft', 'ring': 'OV-2', 'total_points': 0, 'total_speed': 0, 'laps': [lap(null, null, 'K.O.'), lap(null, null, 'K.O.')]},
            ],
          };
        },
      ),
    ));
    await t.pumpAndSettle();
    expect(asked, [5]);
    expect(find.text('Alpha Loft · OV-1'), findsOneWidget);
    expect(find.text('L1: 1000.000 · L2: 900.000 · LIVE'), findsOneWidget);
    expect(find.text('2.3'), findsOneWidget);
    expect(find.text('L1: K.O. · L2: K.O. · K.O. (lap 1)'), findsOneWidget);
    expect(find.textContaining('same ring under different lofts'), findsOneWidget);
    expect(t.widget<Card>(find.byKey(const Key('overall-row-Beta Loft-OV-2'))).color, isNotNull, reason: 'K.O. rows are red');
  });

  testWidgets('Overall results: create a category like the website (Auto laps, minimum, points), then edit and delete it', (t) async {
    t.view.physicalSize = const Size(390 * 3, 4000 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final cats = <Map<String, dynamic>>[];
    final saved = <String>[];
    Map<String, dynamic> result(int id) => {'kind': 'standard', 'entry_code': 'SS', 'counts': {'ranked': 0}, 'flags': [], 'laps': [], 'rows': [], 'category': cats.firstWhere((c) => c['id'] == id)};
    await t.pumpWidget(MaterialApp(
      home: OverallResultsScreen(
        load: () async => [...cats],
        compute: (id) async => result(id),
        races: () async => [{'id': 11, 'name': 'Lipa 1', 'lap': 1}, {'id': 12, 'name': 'Lipa 2', 'lap': 2}],
        save: ({int? id, required String name, required String kind, required List<Map<String, dynamic>> laps}) async {
          saved.add('$id $name $kind $laps');
          if (name.trim().isEmpty) throw Exception('Give the category a name, for example SUPERSET');
          final c = {'id': id ?? 7, 'name': name, 'entry_code': 'SS', 'remark_label': 'SS', 'kind': kind, 'laps': laps, 'auto_races': {'1': {'race_id': 12, 'race_name': 'Lipa 2'}}};
          cats..removeWhere((x) => x['id'] == c['id'])..add(c);
          return c;
        },
        delete: (id) async => cats.removeWhere((c) => c['id'] == id),
        duplicate: (id) async {
          final from = cats.firstWhere((c) => c['id'] == id);
          final c = {...from, 'id': 8, 'name': '${from['name']} copy 1'};
          cats.add(c);
          return c;
        },
      ),
    ));
    await t.pumpAndSettle();
    expect(find.textContaining('No categories yet'), findsOneWidget);
    expect(find.byKey(const Key('overall-edit')), findsNothing);
    await t.tap(find.byKey(const Key('overall-new')));
    await t.pumpAndSettle();
    expect(find.text('New category'), findsOneWidget);
    expect(find.text('Linked after saving.'), findsOneWidget);
    expect(find.byKey(const Key('overall-lap-4')), findsOneWidget, reason: 'five laps to start, as on the website');
    expect(t.widget<TextField>(find.byKey(const Key('overall-lap-points-2'))).controller!.text, '1.3', reason: 'points increase each lap');
    await t.tap(find.byKey(const Key('overall-save')));
    await t.pumpAndSettle();
    expect(find.textContaining('Give the category a name'), findsOneWidget, reason: 'the server message is shown');
    await t.enterText(find.byKey(const Key('overall-name')), 'SUPERSET');
    await t.enterText(find.byKey(const Key('overall-nlaps')), '2');
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('overall-min')), '900');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-lap-race-0')));
    await t.pumpAndSettle();
    await t.tap(find.text('Lipa 1 · lap 1').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-save')));
    await t.pumpAndSettle();
    expect(saved.last, 'null SUPERSET standard [{race_id: 11, cutoff: 900, points: 1.1}, {race_id: null, cutoff: 900, points: 1.2}]');
    expect(find.text('SUPERSET · SS'), findsOneWidget, reason: 'back on the results with the new category');
    await t.tap(find.byKey(const Key('overall-edit')));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byKey(const Key('overall-name'))).controller!.text, 'SUPERSET');
    expect(find.textContaining('SS 🏆 birds entered with SS count.'), findsOneWidget);
    expect(find.text('→ Lipa 2 (from Race entries)'), findsOneWidget, reason: 'the Auto lap shows the race it took');
    await t.enterText(find.byKey(const Key('overall-lap-points-1')), '2');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-kind')));
    await t.pumpAndSettle();
    await t.tap(find.text('Knockout (below the minimum = K.O.)').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-save')));
    await t.pumpAndSettle();
    expect(saved.last, '7 SUPERSET knockout [{race_id: 11, cutoff: 900, points: 1.1}, {race_id: null, cutoff: 900, points: 2}]', reason: 'custom points kept');
    // Duplicate: the copy is made and opened.
    await t.tap(find.byKey(const Key('overall-edit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-duplicate')));
    await t.pumpAndSettle();
    expect(find.text('SUPERSET copy 1 · SS'), findsOneWidget, reason: 'back on the results with the copy');
    await t.tap(find.byKey(const Key('overall-edit')));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byKey(const Key('overall-name'))).controller!.text, 'SUPERSET copy 1');
    await t.tap(find.byKey(const Key('overall-delete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-delete-confirm')));
    await t.pumpAndSettle();
    expect(cats.map((c) => c['name']), ['SUPERSET']);
    await t.tap(find.byKey(const Key('overall-edit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-delete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-delete-confirm')));
    await t.pumpAndSettle();
    expect(cats, isEmpty);
    expect(find.textContaining('No categories yet'), findsOneWidget);
  });

  test('points mode of a saved category', () {
    expect(pointsModeOf([1.1, 1.2, 1.3]), ('increase', 1.1, 0.1));
    expect(pointsModeOf([2, 2]), ('same', 2, 0.1));
    expect(pointsModeOf([1, 3, 2]).$1, 'custom');
    expect(pointsModeOf([null, null]).$1, 'none', reason: 'no points: ranked by speed');
    expect(pointsModeOf([1, null]).$1, 'custom');
  });

  testWidgets('Overall results without points: ranked by total speed, no points shown', (t) async {
    t.view.physicalSize = const Size(390 * 3, 2000 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final cat = {'id': 3, 'name': 'SPEED', 'entry_code': 'SS', 'kind': 'standard', 'laps': []};
    await t.pumpWidget(MaterialApp(
      home: OverallResultsScreen(
        load: () async => [cat],
        compute: (id) async => {
          'kind': 'standard', 'entry_code': 'SS', 'counts': {'ranked': 1}, 'flags': [], 'category': cat,
          'laps': [{'lap': 1, 'race_name': 'Lipa 1', 'released': true, 'valid': 1, 'found': 1, 'cutoff': 800, 'points': null}],
          'rows': [{'loft_name': 'Alpha', 'ring': 'PHA-1', 'rank': 1, 'status': 'ok', 'total_points': 0, 'total_speed': 1900.5, 'laps': [{'speed': 1900.5, 'points': null}]}],
        },
        races: () async => [],
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('No points: ranked by total speed.'), findsOneWidget);
    expect(find.textContaining(' pt'), findsNothing);
    expect(find.textContaining('1900'), findsWidgets);
  });

  testWidgets('Overall category: save without points (ranked by speed) and reopen in that mode', (t) async {
    t.view.physicalSize = const Size(390 * 3, 4000 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final saved = <String>[];
    Future<Map<String, dynamic>> save({int? id, required String name, required String kind, required List<Map<String, dynamic>> laps}) async {
      saved.add('$name $laps');
      return {'id': 7, 'name': name, 'kind': kind, 'laps': laps};
    }

    Future<void> open(Map<String, dynamic>? category) async {
      await t.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(MaterialPageRoute<int>(builder: (_) => OverallCategoryScreen(category: category, races: () async => [], save: save))),
            child: const Text('open'),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    await open(null);
    await t.enterText(find.byKey(const Key('overall-name')), 'SPEED');
    await t.enterText(find.byKey(const Key('overall-nlaps')), '2');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('overall-pmode')));
    await t.pumpAndSettle();
    await t.tap(find.text('No points (rank by speed)').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('overall-pstart')), findsNothing);
    expect(t.widget<TextField>(find.byKey(const Key('overall-lap-points-1'))).controller!.text, '');
    await t.tap(find.byKey(const Key('overall-save')));
    await t.pumpAndSettle();
    expect(saved.last, 'SPEED [{race_id: null, cutoff: 800, points: null}, {race_id: null, cutoff: 800, points: null}]');

    await open(const {'id': 7, 'name': 'SPEED', 'kind': 'standard', 'laps': [{'race_id': null, 'cutoff': 800, 'points': null}]});
    expect(find.text('No points (rank by speed)'), findsOneWidget, reason: 'reopens with no points');
    expect(find.text('Standard'), findsOneWidget);
  });
}
