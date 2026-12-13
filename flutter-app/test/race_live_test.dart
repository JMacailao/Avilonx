import 'package:avilonx/theme.dart';
import 'package:avilonx/widgets/race_live.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final race = {'name': 'Bauang Derby', 'release_location': 'Bauang', 'release_at_utc': '2026-12-11 23:30:00', 'status': 'open', 'distance_m': 169818};

  test('flight time, clock and speed if a bird lands now', () {
    // Released 7:30 AM PH; now 11:09:08 AM PH → 3:39:08 flying, 169.818 km.
    final s = raceLiveState(race, DateTime.utc(2026, 12, 12, 3, 9, 8))!;
    expect(s['flight'], '03:39:08');
    expect(s['flightLabel'], 'FLIGHT TIME');
    expect(s['now'], '11:09:08');
    expect(s['date'], '12-12-2026');
    expect(s['released'], 'RELEASED 7:30 AM');
    expect(s['distance'], '169.818 km');
    expect(s['speed'], '774.953');
    expect(s['kmh'], '46.5');
    expect(s['live'], true);
  });

  test('before the release: a countdown and no speed', () {
    final s = raceLiveState(race, DateTime.utc(2026, 12, 11, 23, 0, 0))!;
    expect(s['flight'], '00:30:00');
    expect(s['flightLabel'], 'UNTIL RELEASE');
    expect(s['speed'], '—');
    expect(s['live'], false);
  });

  test('no distance: no speed', () {
    final s = raceLiveState({...race, 'distance_m': null}, DateTime.utc(2026, 12, 12, 3))!;
    expect(s['distance'], 'Distance not set');
    expect(s['speed'], '—');
  });

  testWidgets('shows on a phone without overflowing', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: avilonxTheme(), home: Scaffold(body: Padding(padding: const EdgeInsets.all(18), child: RaceLive(race: race, now: () => DateTime.utc(2026, 12, 12, 3, 9, 8))))));
    expect(find.text('03:39:08'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
