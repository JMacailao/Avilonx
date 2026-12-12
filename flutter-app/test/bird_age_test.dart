import 'package:avilonx/screens/club/birds.dart';
import 'package:avilonx/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Band Assignments: the YB (young bird) / OB (old bird) tag on the bird form.
void main() {
  final members = [
    {'id': 1, 'full_name': 'Ana Cruz', 'member_no': 'M-01', 'loft_name': 'Sky Loft'},
  ];
  Future<void> open(WidgetTester t, {Map<String, dynamic>? bird}) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: BirdFormPage(members: members, bird: bird)));
    await t.pumpAndSettle();
  }

  testWidgets('YB / OB follows the hatch year until picked by hand', (t) async {
    await open(t);
    expect(find.text('YB / OB *'), findsOneWidget);
    expect(find.text('YB · Young bird'), findsNothing);
    final thisYear = DateTime.now().year;
    await t.enterText(find.byKey(const Key('bird-year')), '$thisYear');
    await t.pump();
    expect(find.text('YB · Young bird'), findsOneWidget);
    await t.enterText(find.byKey(const Key('bird-year')), '${thisYear - 2}');
    await t.pump();
    expect(find.text('OB · Old bird'), findsOneWidget);
    // Picked by hand: the hatch year no longer changes it.
    await t.tap(find.byKey(const Key('bird-age')));
    await t.pumpAndSettle();
    await t.tap(find.text('YB · Young bird').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('bird-year')), '${thisYear - 3}');
    await t.pump();
    expect(find.text('YB · Young bird'), findsOneWidget);
    expect(find.text('OB · Old bird'), findsNothing);
  });

  testWidgets('an existing bird shows its tag; the tag pill shows only YB or OB', (t) async {
    await open(t, bird: {'id': 5, 'member_id': 1, 'ring_number': 'PH-1', 'bird_name': 'Blue', 'color': 'Blue bar', 'loft_name': 'Sky Loft', 'sex': 'hen', 'age_class': 'OB', 'bond_type': 'ring', 'status': 'active'});
    expect(find.text('OB · Old bird'), findsOneWidget);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [AgeTag('YB'), AgeTag(null), AgeTag('XX')]))));
    expect(find.byKey(const Key('age-YB')), findsOneWidget);
    expect(find.text('XX'), findsNothing);
  });
}
