// Races of all my clubs (member_races_all): the words, kept apart from the screens
// so they can be tested. The same rules and words as the website's
// assets/js/member-races.js.

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-12-07" → "Dec 7".
String dayText(Object? date) {
  final p = '${date ?? ''}'.split('-');
  final m = p.length == 3 ? int.tryParse(p[1]) : null, d = p.length == 3 ? int.tryParse(p[2]) : null;
  return m != null && d != null && m >= 1 && m <= 12 ? '${_months[m - 1]} $d' : '';
}

String _status(Object? s) => const {'open': 'Open', 'closed': 'Closed', 'draft': 'Draft'}['$s'] ?? '${s ?? ''}';

/// "Sunday Race · Lipa Flyers · Dec 7 · Open"
String raceLine(Map<String, dynamic> race) =>
    [race['name'] ?? '', race['club_name'] ?? '', race['race_date'] != null ? dayText(race['race_date']) : 'Release not set', _status(race['status'])].join(' · ');

/// "Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both."
String sameDayText(Map<String, dynamic> day) {
  final clubs = List<String>.from(day['clubs'] as List? ?? const []);
  return '${dayText(day['race_date'])}: ${day['race_count']} races (${clubs.join(', ')}). One scan clocks ${clubs.length > 2 ? 'all' : 'both'}.';
}

/// "Also in: Lipa Flyers · Lipa Derby" (several joined with "; "), or "".
String alsoInText(Map<String, dynamic> entry) {
  final also = (entry['also_in'] as List? ?? const []);
  return also.isEmpty ? '' : 'Also in: ${also.map((a) => '${a['club_name']} · ${a['race_name']}').join('; ')}';
}

List<Map<String, dynamic>> filterRaces(List<Map<String, dynamic>> races, int? clubId) =>
    clubId == null ? races : races.where((r) => (r['club_id'] as num?)?.toInt() == clubId).toList();

/// Main club first: the button under My races.
String clubToggleText(bool showAll, String mainClubName) => showAll ? 'Show only $mainClubName' : 'Show all my clubs';

/// True when the races are of more clubs than the main club.
bool hasOtherClubs(List<Map<String, dynamic>> races, int? mainClubId) =>
    mainClubId != null && races.any((r) => (r['club_id'] as num?)?.toInt() != mainClubId);

/// "This is me": "Ben Reyes (ID 7) · Loft: Reyes Loft"
String claimLine(Map<String, dynamic> m) => '${m['full_name'] ?? ''} (ID ${m['member_no'] ?? '—'}) · Loft: ${m['loft_name'] ?? '—'}';
