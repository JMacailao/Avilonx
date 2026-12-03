// Club → Overall results: a category (such as SUPERSET, entry code SS) over
// several laps, ranked by total points then total speed. Categories are set up
// on the website (Overall results); the server computes the standing.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

typedef OverallLoad = Future<List<Map<String, dynamic>>> Function();
typedef OverallCompute = Future<Map<String, dynamic>> Function(int id);

String overallSpeed(num? v) => v == null ? '' : v.toStringAsFixed(3);
String overallPoints(num? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(1) : '$v');

class OverallResultsScreen extends StatefulWidget {
  const OverallResultsScreen({super.key, this.club, this.load, this.compute});
  final String? club;
  final OverallLoad? load;
  final OverallCompute? compute;

  @override
  State<OverallResultsScreen> createState() => _OverallResultsScreenState();
}

class _OverallResultsScreenState extends State<OverallResultsScreen> {
  List<Map<String, dynamic>> _categories = [];
  int? _id;
  Map<String, dynamic>? _result;
  Object? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final list = await (widget.load ?? Api.overallCategories)();
      setState(() => _categories = list);
      if (list.isNotEmpty) return await _compute(list.first['id'] as int);
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _compute(int id) async {
    setState(() {
      _id = id;
      _busy = true;
      _error = null;
    });
    try {
      final r = await (widget.compute ?? Api.overallResults)(id);
      if (mounted) setState(() => _result = r);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final ko = r?['kind'] == 'knockout';
    final rows = [for (final x in (r?['rows'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final laps = [for (final x in (r?['laps'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final flags = [for (final f in (r?['flags'] as List? ?? const [])) '$f'];
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async => _id == null ? _start() : _compute(_id!),
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Overall results', club: widget.club, subtitle: r == null ? null : '${rows.length} birds · ${r['counts']?['ranked'] ?? 0} ranked', pigeon: 'pigeon-side'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_categories.isNotEmpty)
                DropdownButtonFormField<int>(
                  key: const Key('overall-category'),
                  initialValue: _id,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [for (final c in _categories) DropdownMenuItem(value: c['id'] as int, child: Text('${c['name']} (${c['entry_code']})'))],
                  onChanged: (v) => v == null ? null : _compute(v),
                ),
              const SizedBox(height: 12),
              if (_busy) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
              if (_error != null) Note(errorText(_error!), kind: NoteKind.bad),
              if (!_busy && _error == null && _categories.isEmpty)
                const Note('No categories yet. Set one up on the website: Overall results (for example SUPERSET with entry code SS over laps 1 to 3, each with a cutoff and points).'),
              if (r != null && !_busy) ...[
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final l in laps)
                    Pill('Lap ${l['lap']}: ${l['released'] == true ? '${l['valid']}/${l['found']} valid' : 'not released'} · ≥${l['cutoff']} m/min · ${overallPoints(l['points'] as num?)} pt'),
                ]),
                const SizedBox(height: 10),
                if (flags.isNotEmpty) Note(flags.join('\n'), kind: NoteKind.warn),
                if (rows.isEmpty) Note('No entries with the code ${r['entry_code']} in these laps yet.'),
                for (final row in rows)
                  Card(
                    key: Key('overall-row-${row['loft_name']}-${row['ring']}'),
                    color: row['status'] == 'ko' ? AvColors.badBg : null,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AvColors.blueLight,
                        child: Text(row['rank'] == null ? '—' : '${row['rank']}', style: const TextStyle(fontWeight: FontWeight.w800, color: AvColors.blue)),
                      ),
                      title: Text('${row['loft_name']} · ${row['ring']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text([
                        for (final (i, c) in (row['laps'] as List).indexed)
                          'L${i + 1}: ${(c as Map)['speed'] != null ? overallSpeed(c['speed'] as num) : (c['note'] == 'K.O.' ? 'K.O.' : '—')}',
                        if (ko) row['status'] == 'ko' ? 'K.O. (lap ${row['ko_lap']})' : 'LIVE',
                      ].join(' · ')),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(overallPoints((row['total_points'] as num?) == 0 ? null : row['total_points'] as num?), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(overallSpeed((row['total_speed'] as num?) == 0 ? null : row['total_speed'] as num?), style: const TextStyle(fontSize: 12, color: AvColors.muted)),
                      ]),
                    ),
                  ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
