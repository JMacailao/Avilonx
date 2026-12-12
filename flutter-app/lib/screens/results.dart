// Results: the public race results of a club on a day (same as the website).
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../widgets/common.dart';
import '../widgets/race_checks.dart';
import '../widgets/result_filters.dart';
import '../widgets/results_table.dart';
import '../widgets/share_results.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, this.club, this.clubId});
  final String? club;
  final int? clubId;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  List<Map<String, dynamic>> _clubs = [];
  int? _clubId;
  String _date = phToday();
  Future<List<Map<String, dynamic>>>? _rows;
  String? _error;
  Map<String, dynamic> _choices = const {};
  Map<String, String> _filters = {};
  Set<String> _offRaces = {};

  @override
  void initState() {
    super.initState();
    _clubId = widget.clubId;
    _loadClubs();
  }

  Future<void> _loadClubs() async {
    try {
      final clubs = await Api.resultClubs();
      if (!mounted) return;
      setState(() {
        _clubs = clubs;
        if (!clubs.any((c) => c['club_id'] == _clubId)) _clubId = clubs.isEmpty ? null : (clubs.first['club_id'] as num).toInt();
      });
      _show();
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  void _show() {
    if (_clubId == null) return;
    // Category, race type, pooling, remark: the ranks start again at 1 within the filter.
    Api.resultFilters(_clubId!, _date).then((c) {
      if (mounted) setState(() => _choices = c);
    }).catchError((_) {
      if (mounted) setState(() => _choices = const {});
    });
    final rows = Api.results(_clubId!, _date, filterParams(_filters)).then((rows) {
      rows.sort((a, b) {
        if ((a['disqualified'] == true) != (b['disqualified'] == true)) return a['disqualified'] == true ? 1 : -1;
        final sa = (a['speed_m_per_min'] as num?)?.toDouble() ?? -1, sb = (b['speed_m_per_min'] as num?)?.toDouble() ?? -1;
        return sb.compareTo(sa);
      });
      return rows;
    });
    setState(() {
      _rows = rows;
    });
  }

  Future<void> _pickDate() async {
    final now = toPh(DateTime.now().toUtc());
    final picked = await showDatePicker(context: context, initialDate: DateTime.parse(_date), firstDate: DateTime(2020), lastDate: DateTime(now.year + 1));
    if (picked == null) return;
    _date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    _show();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async {
          _show();
          await _rows;
        },
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Race results', club: widget.club, pigeon: 'pigeon-front'),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_error != null) ...[Note(_error!, kind: NoteKind.bad), const SizedBox(height: 12)],
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DropdownButtonFormField<int>(
                    initialValue: _clubId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Club', prefixIcon: Icon(Icons.groups_outlined)),
                    items: [
                      for (final c in _clubs) DropdownMenuItem(value: (c['club_id'] as num).toInt(), child: Text('${c['club_name']}', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) {
                      _clubId = v;
                      _show();
                    },
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_today_outlined), label: Text('Race date: $_date')),
                  if (_choices.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ResultFilters(
                      choices: _choices,
                      value: _filters,
                      onChanged: (f) {
                        _filters = f;
                        _show();
                      },
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              if (_rows != null)
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _rows,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
                    if (snap.hasError) return Note(errorText(snap.error!), kind: NoteKind.bad);
                    final rows = snap.data!;
                    if (rows.isEmpty) return const Note('No results for this club on this date.');
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      OutlinedButton.icon(
                        key: const Key('share-results-open'),
                        onPressed: () => showShareResults(context,
                            title: '${rows.first['race_name'] ?? 'Race results'}',
                            subtitle: '${widget.club ?? ''} · $_date'.replaceFirst(RegExp(r'^ · '), ''),
                            rows: [
                              for (final r in shownRows(rows, _offRaces))
                                ShareRow(
                                    rank: r['rank'] == null ? '–' : '${r['rank']}',
                                    name: '${r['loft_name'] ?? '—'}',
                                    ring: '${r['pigeon_ring'] ?? '—'}',
                                    time: phTime(r['arrival_at_utc']),
                                    speed: r['speed_m_per_min'] == null ? '—' : speed(r['speed_m_per_min'])),
                            ]),
                        icon: const Icon(Icons.share),
                        label: const Text('Share as a picture'),
                      ),
                      const SizedBox(height: 10),
                      // Several races that day: only the races ticked show.
                      RaceChecks(names: raceNames(rows), off: _offRaces, onChanged: (v) => setState(() => _offRaces = v)),
                      const SizedBox(height: 8),
                      // A table that scrolls left to right on a phone.
                      Card(child: ResultsTable(rows: shownRows(rows, _offRaces))),
                    ]);
                  },
                ),
            ]),
          ),
        ]),
      );
}
