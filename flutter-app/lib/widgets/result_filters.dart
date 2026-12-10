// Results filters: category, race type, pooling and remark (public_result_filters).
// The server ranks again within the filter (public_race_results).
import 'package:material_ui/material_ui.dart';

/// {'category': 'Young Bird', 'pooling': '1'} → {'p_category': 'Young Bird', 'p_pooling': true}
Map<String, dynamic> filterParams(Map<String, String> f) => {
      for (final e in f.entries)
        if (e.value.isNotEmpty) 'p_${e.key}': e.key == 'pooling' ? e.value == '1' : e.value,
    };

class ResultFilters extends StatelessWidget {
  const ResultFilters({super.key, required this.choices, required this.value, required this.onChanged});
  final Map<String, dynamic> choices;
  final Map<String, String> value;
  final ValueChanged<Map<String, String>> onChanged;

  static const _fields = [
    ('category', 'Category', 'All categories', 'categories'),
    ('race_type', 'Race type', 'All race types', 'race_types'),
    ('pooling', 'Pooling', 'All', 'pooling'),
    ('remark', 'Remark', 'All remarks', 'remarks'),
  ];

  @override
  // Two filters per row on a phone (each half the card), so none is cut short.
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => Wrap(spacing: 10, runSpacing: 12, children: [
        for (final (name, label, all, key) in _fields)
          if ((choices[key] as List? ?? const []).isNotEmpty)
            SizedBox(
              width: box.maxWidth.isFinite ? (box.maxWidth - 10) / 2 : 170,
              child: DropdownButtonFormField<String>(
                key: Key('filter-$name'),
                initialValue: value[name] ?? '',
                isExpanded: true,
                decoration: InputDecoration(labelText: label),
                items: [
                  DropdownMenuItem(value: '', child: Text(all)),
                  for (final v in (choices[key] as List))
                    if (name == 'pooling')
                      DropdownMenuItem(value: v == true ? '1' : '0', child: Text(v == true ? 'Yes' : 'No'))
                    else
                      DropdownMenuItem(value: '$v', child: Text('$v', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => onChanged({...value, name: v ?? ''}..removeWhere((_, x) => x.isEmpty)),
              ),
            ),
      ]));
}
