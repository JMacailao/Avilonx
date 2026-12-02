// Club → Show up: arriving birds brought to the club are verified by tapping
// their tag (admin_show_up_tap); the list shows each clocked bird's state.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../clock.dart';

class ShowUpScreen extends StatefulWidget {
  const ShowUpScreen({super.key, this.club});
  final String? club;

  @override
  State<ShowUpScreen> createState() => _ShowUpScreenState();
}

class _ShowUpScreenState extends State<ShowUpScreen> {
  List<Map<String, dynamic>> _races = [], _entries = [], _clocks = [], _members = [];
  int? _raceId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([Api.clubRaces(), Api.membersFull()]);
      final races = r[0].where((x) => x['release_at_utc'] != null && x['requires_show_up'] != false && x['status'] != 'draft').toList();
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
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The server's answer, in the form the scan sheet shows (verified = accepted).
  Future<Map<String, dynamic>> _tap(String uid, int? raceId) async {
    try {
      final d = await Api.showUpTap(uid, raceId);
      final s = d['status'];
      final result = {...d, 'status': s == 'verified' ? 'accepted' : s == 'duplicate' ? 'duplicate' : 'rejected'};
      _load();
      return result;
    } catch (error) {
      return {'status': 'rejected', 'message': errorText(error)};
    }
  }

  @override
  Widget build(BuildContext context) {
    final clocked = _entries.where((e) => _clocks.any((c) => c['race_entry_id'] == e['id'])).toList();
    final verified = clocked.where((e) => _clocks.any((c) => c['race_entry_id'] == e['id'] && c['verification'] == 'verified')).length;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.zero, children: [
        AvHeader(title: 'Show up', club: widget.club, subtitle: '$verified of ${clocked.length} clocked birds verified', pigeon: 'pigeon-front'),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) ...[Note(_error!, kind: NoteKind.bad), const SizedBox(height: 10)],
            if (_races.isEmpty && !_loading)
              const Note('No released race needs Show up.')
            else ...[
              DropdownButtonFormField<int>(
                key: const Key('showup-race'),
                initialValue: _raceId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Race', prefixIcon: Icon(Icons.emoji_events_outlined)),
                items: [for (final r in _races) DropdownMenuItem(value: (r['id'] as num).toInt(), child: Text('${r['name']} · ${r['status']}', overflow: TextOverflow.ellipsis))],
                onChanged: (v) {
                  setState(() => _raceId = v);
                  _load();
                },
              ),
              const SizedBox(height: 12),
              MainButton(label: 'Start scanning', icon: Icons.contactless, onPressed: () => showScanSheet(context, raceId: _raceId, clock: _tap, showUp: true)),
              const SizedBox(height: 6),
              const Text("Hold each bird's tag against the back of this phone. Birds must show up before the race is closed.", style: TextStyle(color: AvColors.muted, fontSize: 13)),
            ],
          ]),
        ),
        for (final e in clocked)
          Builder(builder: (context) {
            final c = _clocks.firstWhere((c) => c['race_entry_id'] == e['id']);
            final v = '${c['verification']}';
            final m = _members.where((x) => x['id'] == e['member_id']).firstOrNull;
            return ListTile(
              title: Text('${e['pigeon_ring']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${m?['full_name'] ?? 'Member'} · ${phDateTime(c['received_at_utc'])}'),
              trailing: Pill(v == 'verified' ? 'Verified' : v == 'rejected' ? 'Rejected' : 'Waiting', kind: v == 'verified' ? NoteKind.ok : v == 'rejected' ? NoteKind.bad : NoteKind.warn),
            );
          }),
        const SizedBox(height: 30),
      ]),
    );
  }
}
