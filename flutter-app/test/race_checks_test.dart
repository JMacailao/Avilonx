// Results in the app: several races on one day, choose which races show.
import 'package:avilonx/widgets/race_checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final rows = [
    {'race_name': 'Sunday Race', 'pigeon_ring': 'PH-1'},
    {'race_name': 'Cat Race', 'pigeon_ring': 'PH-2'},
    {'race_name': 'Sunday Race', 'pigeon_ring': 'PH-3'},
  ];

  test('race names in order, and only the ticked races', () {
    expect(raceNames(rows), ['Sunday Race', 'Cat Race']);
    expect(shownRows(rows, {'Sunday Race'}).map((r) => r['pigeon_ring']), ['PH-2']);
    expect(shownRows(rows, {}).length, 3);
  });

  testWidgets('one chip per race, all ticked; tapping one leaves it out', (t) async {
    Set<String>? off;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RaceChecks(names: const ['Sunday Race', 'Cat Race'], off: const {}, onChanged: (v) => off = v))));
    expect(find.byType(FilterChip), findsNWidgets(2));
    expect(t.widget<FilterChip>(find.byKey(const Key('race-check-Cat Race'))).selected, isTrue);
    await t.tap(find.byKey(const Key('race-check-Cat Race')));
    expect(off, {'Cat Race'});
  });

  testWidgets('one race: no chips', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RaceChecks(names: const ['Sunday Race'], off: const {}, onChanged: (_) {}))));
    expect(find.byType(FilterChip), findsNothing);
  });
}
