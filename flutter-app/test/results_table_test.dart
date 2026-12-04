// Results on a phone: a table that scrolls left to right (not cards).
import 'package:avilonx/widgets/results_table.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('results are a table in a sideways scroll', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ResultsTable(rows: [
          {'rank': 1, 'loft_name': 'Sky Loft', 'pigeon_ring': 'PH-1', 'race_name': 'Sunday Race', 'arrival_at_utc': '2026-12-07T03:04:05', 'distance_m': 50000, 'flight_seconds': 7200, 'speed_m_per_min': 416.667, 'verification': 'verified'},
          {'rank': null, 'loft_name': 'Hill Loft', 'pigeon_ring': 'PH-2', 'race_name': 'Sunday Race', 'arrival_at_utc': '2026-12-07T03:10:00', 'distance_m': 50000, 'flight_seconds': 7600, 'speed_m_per_min': 394.7, 'disqualified': true},
        ]),
      ),
    ));
    final scroll = t.widget<SingleChildScrollView>(find.byKey(const Key('results-scroll')));
    expect(scroll.scrollDirection, Axis.horizontal);
    final table = t.widget<DataTable>(find.byType(DataTable));
    expect(table.columns.map((c) => (c.label as Text).data), ['#', 'Loft', 'Ring', 'Race', 'Arrival', 'Distance', 'Flight', 'Speed', 'Status']);
    expect(table.rows.length, 2);
    expect(find.text('Sky Loft'), findsOneWidget);
    expect(find.text('DQ'), findsOneWidget);
    // Wider than the phone: it scrolls.
    await t.drag(find.byKey(const Key('results-scroll')), const Offset(-300, 0));
    await t.pump();
    expect(t.widget<SingleChildScrollView>(find.byKey(const Key('results-scroll'))).controller?.offset ?? 1, greaterThan(0));
  });
}
