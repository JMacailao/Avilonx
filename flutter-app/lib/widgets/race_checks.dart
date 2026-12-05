// Several races on one day: a chip per race (all ticked at first) to show only
// the races chosen in the results.
import 'package:material_ui/material_ui.dart';

/// The race names of the results, in the order they come.
List<String> raceNames(List<Map<String, dynamic>> rows) => [
      for (final n in rows.map((r) => '${r['race_name'] ?? ''}').toSet()) n,
    ];

/// The results without the races left out (`off`).
List<Map<String, dynamic>> shownRows(List<Map<String, dynamic>> rows, Set<String> off) =>
    off.isEmpty ? rows : rows.where((r) => !off.contains('${r['race_name'] ?? ''}')).toList();

class RaceChecks extends StatelessWidget {
  const RaceChecks({super.key, required this.names, required this.off, required this.onChanged});
  final List<String> names;
  final Set<String> off;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => names.length < 2
      ? const SizedBox.shrink()
      : Wrap(spacing: 8, runSpacing: 6, children: [
          for (final n in names)
            FilterChip(
              key: Key('race-check-$n'),
              label: Text(n),
              selected: !off.contains(n),
              onSelected: (on) => onChanged(on ? ({...off}..remove(n)) : {...off, n}),
            ),
        ]);
}
