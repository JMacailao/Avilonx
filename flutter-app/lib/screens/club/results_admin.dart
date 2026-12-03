// Club → Results: the ranking of any race of the club (fastest first, speed in
// m/min, flying time), closed races included.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../club_logic.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/share_results.dart';

class ClubResultsScreen extends StatefulWidget {
  const ClubResultsScreen({super.key, this.club});
  final String? club;

  @override
  State<ClubResultsScreen> createState() => _ClubResultsScreenState();
}

class _ClubResultsScreenState extends State<ClubResultsScreen> {
  List<Map<String, dynamic>> _races = [], _entries = [], _clocks = [], _members = [];
  int? _raceId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Api.clubRaces(), Api.membersFull()]);
      final races = r[0].where((x) => x['release_at_utc'] != null).toList();
      if (_raceId == null || !races.any((x) => x['id'] == _raceId)) _raceId = races.isEmpty ? null : (races.first['id'] as num).toInt();
      final entries = _raceId == null ? <Map<String, dynamic>>[] : await Api.entriesOfRace(_raceId!);
      final clocks = await Api.clocksOfEntries(entries.map((e) => (e['id'] as num).toInt()).toList());
      if (!mounted) return;
      setState(() {
        _races = races;
        _members = r[1];
        _entries = entries;
        _clocks = clocks;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final race = _races.where((r) => r['id'] == _raceId).firstOrNull;
    final arrivals = race == null ? <Arrival>[] : rankArrivals(race: race, entries: _entries, clocks: _clocks, members: _members);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.zero, children: [
        AvHeader(title: 'Results', club: widget.club, subtitle: race == null ? 'Released races' : '${arrivals.length} of ${_entries.length} birds clocked', pigeon: 'pigeon-front'),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) Note(_error!, kind: NoteKind.bad),
            if (_races.isEmpty) const Note('No released race yet.')
            else
              DropdownButtonFormField<int>(
                initialValue: _raceId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Race', prefixIcon: Icon(Icons.emoji_events_outlined)),
                items: [for (final r in _races) DropdownMenuItem(value: (r['id'] as num).toInt(), child: Text('${r['name']} · ${phDateTime(r['release_at_utc'], seconds: false)}', overflow: TextOverflow.ellipsis))],
                onChanged: (v) {
                  setState(() => _raceId = v);
                  _load();
                },
              ),
          ]),
        ),
        if (race != null && arrivals.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: OutlinedButton.icon(
              key: const Key('share-results-open'),
              onPressed: () => showShareResults(context,
                  title: '${race['name']}',
                  subtitle: '${widget.club ?? ''} · ${phDateTime(race['release_at_utc'], seconds: false)}',
                  rows: [
                    for (final a in arrivals)
                      ShareRow(
                          rank: a.rank == null ? '–' : '${a.rank}',
                          name: '${a.member?['loft_name'] ?? a.member?['full_name'] ?? 'Member'}',
                          ring: '${a.entry['pigeon_ring']}',
                          time: phTime(a.clock['received_at_utc']),
                          speed: a.speed == null ? '—' : speed(a.speed)),
                  ]),
              icon: const Icon(Icons.share),
              label: const Text('Share as a picture'),
            ),
          ),
        for (final a in arrivals)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: a.rank == 1 ? AvColors.orange : AvColors.blueLight,
              child: Text(a.rank == null ? '–' : '${a.rank}', style: TextStyle(fontWeight: FontWeight.w800, color: a.rank == 1 ? Colors.white : AvColors.blueDeep)),
            ),
            title: Text('${a.member?['full_name'] ?? 'Member'} · ${a.entry['pigeon_ring']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${phTime(a.clock['received_at_utc'])} · ${flightTime(a.flightSeconds)} · ${km(a.entry['distance_m'])}'),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(a.speed == null ? '—' : speed(a.speed), style: const TextStyle(fontWeight: FontWeight.w800, color: AvColors.ink)),
              Text(a.clock['verification'] == 'rejected' ? 'rejected' : 'm/min', style: const TextStyle(fontSize: 11, color: AvColors.muted)),
            ]),
          ),
        const SizedBox(height: 30),
      ]),
    );
  }
}
