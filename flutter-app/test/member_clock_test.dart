// One sticker scan in several clubs: the lines under the answer.
import 'package:avilonx/club_logic.dart';
import 'package:avilonx/widgets/sticker_scan_box.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('also clocked and not clocked lines', () {
    expect(
      scanMoreLines({
        'also_clocked': [{'race': 'Lipa Derby', 'club_name': 'Lipa Flyers', 'receipt_id': 4}],
        'not_clocked': [{'race': 'Cup', 'club_name': 'JMB Club', 'reason': 'not released yet'}],
      }),
      ['Also clocked in Lipa Derby (Lipa Flyers)', 'Not clocked in Cup (JMB Club): not released yet'],
    );
    expect(scanMoreLines({'status': 'accepted'}), isEmpty);
  });

  testWidgets('the answer card lists them under the detail', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ScanResultCard(status: 'accepted', title: 'Clocked', detail: 'Ring PH-1', more: ['Also clocked in Lipa Derby (Lipa Flyers)']),
      ),
    ));
    expect(find.byKey(const Key('scan-more')), findsOneWidget);
    expect(find.text('Also clocked in Lipa Derby (Lipa Flyers)'), findsOneWidget);
  });

  testWidgets('no lines: nothing extra is shown', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ScanResultCard(status: 'accepted', title: 'Clocked', detail: ''))));
    expect(find.byKey(const Key('scan-more')), findsNothing);
  });
}
