// Results filters in the app: category, race type, pooling, remark.
import 'package:avilonx/widgets/result_filters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('filters become the server parameters (pooling as yes/no)', () {
    expect(filterParams({'category': 'Young Bird', 'pooling': '1', 'remark': ''}), {'p_category': 'Young Bird', 'p_pooling': true});
    expect(filterParams({'pooling': '0'}), {'p_pooling': false});
    expect(filterParams({}), isEmpty);
  });

  testWidgets('only the lists with choices; picking one reports it', (t) async {
    Map<String, String>? got;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ResultFilters(
          choices: const {'categories': ['Open Category', 'Young Bird'], 'race_types': ['Regular Race/Set'], 'pooling': [false, true], 'remarks': []},
          value: const {},
          onChanged: (v) => got = v,
        ),
      ),
    ));
    expect(find.byKey(const Key('filter-category')), findsOneWidget);
    expect(find.byKey(const Key('filter-race_type')), findsOneWidget);
    expect(find.byKey(const Key('filter-pooling')), findsOneWidget);
    expect(find.byKey(const Key('filter-remark')), findsNothing);
    await t.tap(find.byKey(const Key('filter-category')));
    await t.pumpAndSettle();
    await t.tap(find.text('Young Bird').last);
    await t.pumpAndSettle();
    expect(got, {'category': 'Young Bird'});
  });
}
