// Results: the public race results of one race, picked from the latest races (same as the website).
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
  List<Map<String, dynamic>> _races = [];
  int? _raceId;
  int? _clubId;
  String _date = phToday();
  String? _raceName;
  Future<List<Map<String, dynamic>>>? _rows;
  String? _error;
  Map<String, dynamic> _choices = const {};
  Map<String, String> _filters = {};
  Set<String> _offRaces = {};

  @override
  void initState() {
    super.initState();
    _loadRaces();
  }

  // Opens on the latest race (of my club when I have one).
  Future<void> _loadRaces() async {
    try {
      final races = await Api.latestRaces();
      if (!mounted) return;
      setState(() => _races = races);
      final mine = races.where((r) => (r['club_id'] as num?)?.toInt() == widget.clubId);
      if (races.isNotEmpty) _pick((mine.isNotEmpty ? mine.first : races.first)['race_id']);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  // One race: its club and day load, and only that race shows.
  void _pick(Object? id) {
    final race = _races.firstWhere((r) => '${r['race_id']}' == '$id', orElse: () => const {});
    if (race.isEmpty) return;
    _raceId = (race['race_id'] as num).toInt();
    _clubId = (race['club_id'] as num).toInt();
    _date = '${race['race_date']}';
    _raceName = '${race['race_name']}';
    _offRaces = {};
    _show();
  }

  // "Cat Race · Dec 14, 2026"; the club is added when two clubs have a race of that name that day.
  String _label(Map<String, dynamic> r) {
    final twin = _races.where((x) => x['race_name'] == r['race_name'] && x['race_date'] == r['race_date']).length > 1;
    return '${r['race_name']}${twin ? ' · ${r['club_name']}' : ''} · ${dayLabel('${r['race_date']}')}';
  }

  void _show() {
    if (_clubId == null) return;
    // Category, race type, pooling, remark: the ranks start again at 1 within the filter.
    Api.resultFilters(_clubId!, _date).then((c) {
      if (mounted) setState(() => _choices = c);
    }).catchError((_) {
      if (mounted) setState(() => _choices = const {});
    });
    final rows = Api.results(_clubId!, _date, filterParams(_filters)).then((all) {
      final rows = [for (final r in all) if (_raceName == null || r['race_name'] == _raceName) r];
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
                    key: ValueKey('race-$_raceId-${_races.length}'),
                    initialValue: _raceId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Race', prefixIcon: Icon(Icons.flag_outlined)),
                    hint: Text(_races.isEmpty && _error == null ? 'Loading races…' : 'Choose a race'),
                    items: [
                      for (final r in _races) DropdownMenuItem(value: (r['race_id'] as num).toInt(), child: Text(_label(r), overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: _pick,
                  ),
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
                    if (rows.isEmpty) return const Note('No results yet for this race.');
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
