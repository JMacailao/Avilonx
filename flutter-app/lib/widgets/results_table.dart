// Results as a table that scrolls left to right on a phone (not cards):
// rank, loft, ring, race, arrival, distance, flight, speed and status.
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../theme.dart';

class ResultsTable extends StatefulWidget {
  const ResultsTable({super.key, required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  State<ResultsTable> createState() => _ResultsTableState();
}

class _ResultsTableState extends State<ResultsTable> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _status(Map<String, dynamic> r) => r['disqualified'] == true
      ? 'DQ'
      : r['verification'] == 'verified'
          ? '✓ Verified'
          : r['show_up_required'] == false
              ? 'No show up'
              : 'Provisional';

  @override
  Widget build(BuildContext context) => Scrollbar(
        controller: _scroll,
        child: SingleChildScrollView(
          key: const Key('results-scroll'),
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 18,
            horizontalMargin: 10,
            headingRowHeight: 40,
            dataRowMinHeight: 40,
            dataRowMaxHeight: 48,
            columns: const [
              DataColumn(label: Text('#')),
              DataColumn(label: Text('Loft')),
              DataColumn(label: Text('Ring')),
              DataColumn(label: Text('Race')),
              DataColumn(label: Text('Arrival')),
              DataColumn(label: Text('Distance'), numeric: true),
              DataColumn(label: Text('Flight')),
              DataColumn(label: Text('Speed'), numeric: true),
              DataColumn(label: Text('Status')),
            ],
            rows: [
              for (final r in widget.rows)
                DataRow(
                  color: r['disqualified'] == true ? const WidgetStatePropertyAll(AvColors.badBg) : null,
                  cells: [
                    DataCell(Text(r['rank'] == null ? '–' : '${r['rank']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                    DataCell(Text('${r['loft_name'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    DataCell(Text('${r['pigeon_ring'] ?? '—'}')),
                    DataCell(Text('${r['race_name'] ?? ''}')),
                    DataCell(Text(phTime(r['arrival_at_utc']))),
                    DataCell(Text(km(r['distance_m']))),
                    DataCell(Text(flightTime(r['flight_seconds']))),
                    DataCell(Text(r['speed_m_per_min'] == null ? '—' : speed(r['speed_m_per_min']), style: const TextStyle(fontWeight: FontWeight.w800))),
                    DataCell(Text(_status(r), style: TextStyle(color: r['disqualified'] == true ? AvColors.bad : null))),
                  ],
                ),
            ],
          ),
        ),
      );
}
