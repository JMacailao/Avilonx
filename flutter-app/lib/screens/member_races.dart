// My races: one list of the races of all my clubs, with my birds in each race,
// "Also in" (the same sticker in another club's race) and the same-day notice.
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../member_races_logic.dart';
import '../theme.dart';
import '../widgets/common.dart';

class MemberRacesList extends StatefulWidget {
  const MemberRacesList({super.key, required this.data});
  final Map<String, dynamic> data;

  @override
  State<MemberRacesList> createState() => _MemberRacesListState();
}

class _MemberRacesListState extends State<MemberRacesList> {
  int? _club;

  @override
  Widget build(BuildContext context) {
    final clubs = List<Map<String, dynamic>>.from(widget.data['clubs'] as List? ?? const []);
    final days = List<Map<String, dynamic>>.from(widget.data['same_day'] as List? ?? const []);
    final races = filterRaces(List<Map<String, dynamic>>.from(widget.data['races'] as List? ?? const []), _club);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, d) in days.indexed) Padding(padding: const EdgeInsets.only(bottom: 8), child: Note(sameDayText(d), kind: NoteKind.warn, key: Key('same-day-$i'))),
      if (clubs.length > 1)
        DropdownButton<int?>(
          key: const Key('race-club-filter'),
          value: _club,
          isExpanded: true,
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('All clubs')),
            for (final c in clubs) DropdownMenuItem<int?>(value: (c['club_id'] as num).toInt(), child: Text('${c['club_name']}${c['is_on'] == false ? ' (Off)' : ''}')),
          ],
          onChanged: (v) => setState(() => _club = v),
        ),
      if (races.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('No races in your clubs right now.', style: TextStyle(color: AvColors.muted))),
      for (final r in races)
        ExpansionTile(
          key: Key('race-${r['race_id']}'),
          tilePadding: EdgeInsets.zero,
          title: Text(raceLine(r), style: TextStyle(fontWeight: FontWeight.w800, color: r['is_on'] == false ? AvColors.muted : null)),
          children: [
            if (r['is_on'] == false) const Text('This club is switched Off: you cannot clock here.', style: TextStyle(color: AvColors.muted)),
            if ((r['entries'] as List? ?? const []).isEmpty) const Text('None of your birds are entered in this race.', style: TextStyle(color: AvColors.muted)),
            for (final e in List<Map<String, dynamic>>.from(r['entries'] as List? ?? const []))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${e['pigeon_ring'] ?? '—'} · Sticker ${e['barcode'] ?? '—'}'),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e['clocked'] == true ? 'Clocked ${phDateTime(e['clocked_at_utc'])}' : 'Not clocked'),
                  if (alsoInText(e).isNotEmpty) Text(alsoInText(e), style: const TextStyle(color: AvColors.blueDeep)),
                ]),
              ),
          ],
        ),
    ]);
  }
}
