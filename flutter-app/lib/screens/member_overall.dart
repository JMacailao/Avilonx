// Member → Overall results: an overall category of the member's clubs (SUPERSET,
// knockouts…) and the member's own birds' rank in it, their points, total speed
// and each lap. The club sets the categories up; the server sends only this
// member's birds (api/lib/overall.php member_overall_*). Like the website page.
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'club/overall.dart' show overallPoints, overallSpeed;

typedef MemberOverallLoad = Future<List<Map<String, dynamic>>> Function();
typedef MemberOverallCompute = Future<Map<String, dynamic>> Function(int id);

const _notes = {'not raced yet': 'Not raced yet', 'not entered': 'Not entered', 'no clocking': 'No clocking', 'below cutoff': 'Below cutoff', 'K.O.': 'K.O.'};

String _num(Object? v) => v is num ? (v == v.roundToDouble() ? v.toInt().toString() : '$v') : '${v ?? ''}';

class MemberOverallScreen extends StatefulWidget {
  const MemberOverallScreen({super.key, this.club, this.load, this.compute});
  final String? club;
  final MemberOverallLoad? load;
  final MemberOverallCompute? compute;

  @override
  State<MemberOverallScreen> createState() => _MemberOverallScreenState();
}

class _MemberOverallScreenState extends State<MemberOverallScreen> {
  List<Map<String, dynamic>> _categories = [];
  int? _id;
  Map<String, dynamic>? _result;
  Object? _error;
  bool _busy = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final list = await (widget.load ?? Api.memberOverallCategories)();
      setState(() => _categories = list);
      final keep = list.where((c) => c['id'] == _id).firstOrNull ?? list.firstOrNull;
      if (keep != null) return await _compute(keep['id'] as int);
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
      _result = null;
    });
    try {
      final r = await (widget.compute ?? Api.memberOverallResults)(id);
      if (mounted && _id == id) setState(() => _result = r);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final cat = Map<String, dynamic>.from(r?['category'] as Map? ?? const {});
    final ko = cat['kind'] == 'knockout';
    final laps = [for (final x in (r?['laps'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final all = [for (final x in (r?['rows'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final term = _search.trim().toLowerCase();
    final rows = term.isEmpty ? all : all.where((b) => '${b['ring']} ${b['loft_name']}'.toLowerCase().contains(term)).toList();
    final counts = Map<String, dynamic>.from(r?['counts'] as Map? ?? const {});
    final ranked = counts['ranked'] ?? 0;
    // No lap with points: the category is ranked by total speed only.
    final usePts = laps.any((l) => l['points'] != null);

    String standing(Map<String, dynamic> b) =>
        b['status'] == 'ko' ? 'K.O. at lap ${b['ko_lap']}' : b['rank'] != null ? '#${b['rank']} of $ranked' : 'Not ranked yet';
    String lapText(Map c, int i) {
      final lap = i < laps.length ? laps[i] : null;
      if (c['speed'] != null) return '${overallSpeed(c['speed'] as num)} m/min${c['points'] != null ? ' · ${overallPoints(c['points'] as num?)} pt' : ''}';
      if (lap != null && lap['released'] != true) return 'Not raced yet';
      if (c['note'] == 'below cutoff' && lap != null) return 'Below ${_num(lap['cutoff'])} m/min';
      return _notes[c['note']] ?? '—';
    }

    Color medal(Map<String, dynamic> b) => b['status'] == 'ko'
        ? AvColors.bad
        : switch (b['rank']) { 1 => const Color(0xFFD4A017), 2 => const Color(0xFF9AA4B2), 3 => const Color(0xFFB8732E), null => AvColors.muted, _ => AvColors.blue };

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _start,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Overall results', club: widget.club, subtitle: "Your birds' rank over several races", pigeon: 'pigeon-side'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_categories.isNotEmpty) ...[
                DropdownButtonFormField<int>(
                  key: ValueKey('mo-category-$_id-${_categories.length}'),
                  isExpanded: true,
                  initialValue: _id,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in _categories)
                      DropdownMenuItem(
                        value: c['id'] as int,
                        child: Text('${c['name']} (${c['entry_code']})${c['kind'] == 'knockout' ? ' · knockout' : ''} · ${c['club_name']}', overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => v == null ? null : _compute(v),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('mo-search'),
                  decoration: const InputDecoration(labelText: 'Search my birds', hintText: 'Ring number or loft…', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 12),
              ],
              if (_busy) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
              if (_error != null) Note(errorText(_error!), kind: NoteKind.bad),
              if (!_busy && _error == null && _categories.isEmpty)
                const Note('No overall categories yet. When your club sets one up (for example SUPERSET over three races), your birds\' rank shows here.'),
              if (r != null && !_busy) ...[
                Text('${cat['name']} · ${cat['entry_code']}${ko ? ' · knockout' : ''}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AvColors.ink)),
                Text('${cat['club_name']} · $ranked ranked of ${counts['birds'] ?? 0} bird${counts['birds'] == 1 ? '' : 's'}${ko ? ' · ${counts['ko'] ?? 0} K.O.' : ''}',
                    style: const TextStyle(color: AvColors.muted)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final l in laps)
                    Pill('Lap ${l['lap']}: ${l['pending'] == true ? 'Next race' : l['race_name']} · '
                        '${l['released'] == true ? 'min ${_num(l['cutoff'])} m/min${l['points'] != null ? ' · ${overallPoints(l['points'] as num?)} pt' : ''}' : 'not released yet'}'),
                ]),
                const SizedBox(height: 10),
                if (all.isEmpty)
                  Note('None of your birds is in ${cat['name']}. A bird counts when it is entered with the remark ${cat['entry_code']}: ask your club to tick it on your bird\'s race entry if one is missing.'),
                if (all.isNotEmpty && rows.isEmpty) const Note('None of your birds matches that search.'),
                for (final b in rows)
                  Card(
                    key: Key('mo-row-${b['ring']}'),
                    color: b['status'] == 'ko' ? AvColors.badBg : null,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          CircleAvatar(
                            backgroundColor: medal(b),
                            child: Text(b['status'] == 'ko' ? 'KO' : b['rank'] == null ? '–' : '#${b['rank']}',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${b['ring']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('${b['loft_name']}', style: const TextStyle(color: AvColors.muted)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            if (usePts) Text('${overallPoints((b['total_points'] as num?) ?? 0)} pts', style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text((b['total_speed'] as num? ?? 0) == 0 ? '—' : '${overallSpeed(b['total_speed'] as num)} m/min',
                                style: usePts ? const TextStyle(fontSize: 12, color: AvColors.muted) : const TextStyle(fontWeight: FontWeight.w800)),
                          ]),
                        ]),
                        const SizedBox(height: 8),
                        Text('${standing(b)}${ko && b['status'] != 'ko' ? ' · LIVE' : ''}', key: Key('mo-standing-${b['ring']}'), style: const TextStyle(fontWeight: FontWeight.w700, color: AvColors.blue)),
                        const SizedBox(height: 4),
                        for (final (i, c) in (b['laps'] as List? ?? const []).indexed)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(children: [
                              SizedBox(width: 56, child: Text('Lap ${i < laps.length ? laps[i]['lap'] : i + 1}', style: const TextStyle(color: AvColors.muted))),
                              Expanded(child: Text(lapText(c as Map, i), style: TextStyle(fontWeight: c['speed'] != null ? FontWeight.w700 : FontWeight.w400))),
                            ]),
                          ),
                      ]),
                    ),
                  ),
                if (rows.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Speeds in m/min. ${usePts ? 'Ranked by total points, then total speed' : 'Ranked by total speed'}${ko ? '; a lap without a valid clocking puts a knockout bird out (K.O.)' : ''}. Only your birds are listed.',
                        style: const TextStyle(fontSize: 12, color: AvColors.muted)),
                  ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
