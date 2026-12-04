// Club administration in the app: the rules the website checks before saving
// (the server checks them again), kept apart from the screens so they can be tested.

/// Philippine date + time (yyyy-MM-dd, HH:mm) → the UTC time the server keeps
/// (release_at_utc, no zone), e.g. 2026-12-05 + 06:30 → 2026-12-04T22:30:00.
String? phLocalToUtc(String date, String time) {
  final d = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(date.trim());
  final t = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time.trim());
  if (d == null || t == null) return null;
  final h = int.parse(t[1]!), m = int.parse(t[2]!);
  if (h > 23 || m > 59) return null;
  final utc = DateTime.utc(int.parse(d[1]!), int.parse(d[2]!), int.parse(d[3]!), h, m).subtract(const Duration(hours: 8));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year}-${two(utc.month)}-${two(utc.day)}T${two(utc.hour)}:${two(utc.minute)}:00';
}

/// The server's UTC time → Philippine (date, time), or null.
(String, String)? utcToPhParts(Object? value) {
  if (value == null || '$value'.isEmpty) return null;
  final text = '$value'.replaceFirst(' ', 'T');
  final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(text);
  final utc = DateTime.tryParse(hasZone ? text : '${text}Z');
  if (utc == null) return null;
  final ph = utc.toUtc().add(const Duration(hours: 8));
  String two(int n) => n.toString().padLeft(2, '0');
  return ('${ph.year}-${two(ph.month)}-${two(ph.day)}', '${two(ph.hour)}:${two(ph.minute)}');
}

/// Problems with a race before saving (empty list = fine).
List<String> raceProblems({required String name, required int? pointId, required String openDate, required String endDate,
    required String status, required String? releaseAt, String lap = '', String expiryDays = ''}) {
  final out = <String>[];
  if (name.trim().length < 2) out.add('Enter the race name.');
  if (pointId == null) out.add('Choose the race point (release point).');
  if (openDate.isEmpty || endDate.isEmpty) out.add('Choose the start and end dates.');
  if (openDate.isNotEmpty && endDate.isNotEmpty && endDate.compareTo(openDate) < 0) out.add('The end date must be on or after the start date.');
  if (status == 'open' && releaseAt == null) out.add('Set the release date and time before opening the race.');
  if (lap.isNotEmpty && !(int.tryParse(lap) != null && int.parse(lap) >= 1 && int.parse(lap) <= 99)) out.add('Lap: a number from 1 to 99, or leave it blank.');
  if (expiryDays.isNotEmpty && !(int.tryParse(expiryDays) != null && int.parse(expiryDays) >= 1 && int.parse(expiryDays) <= 365)) {
    out.add('RFID tag expiry: 1 to 365 days, or leave it blank.');
  }
  return out;
}

/// Problems with a member before saving.
List<String> memberProblems({required String fullName, required String loftName, required String latitude, required String longitude}) {
  final out = <String>[];
  if (fullName.trim().length < 2) out.add('Enter the full name.');
  if (loftName.trim().length < 2) out.add('Enter the loft name.');
  final lat = double.tryParse(latitude.trim()), lng = double.tryParse(longitude.trim());
  if (lat == null || lat.abs() > 90) out.add('Latitude: a decimal number from -90 to 90, e.g. 13.9411.');
  if (lng == null || lng.abs() > 180) out.add('Longitude: a decimal number from -180 to 180, e.g. 121.1631.');
  return out;
}

/// Members matching the search (name, loft, Member ID or phone).
List<Map<String, dynamic>> searchMembers(List<Map<String, dynamic>> members, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return members;
  return members.where((m) => ['full_name', 'loft_name', 'member_no', 'phone'].any((k) => '${m[k] ?? ''}'.toLowerCase().contains(q))).toList();
}

const raceStatuses = [('draft', 'Draft'), ('open', 'Open'), ('closed', 'Closed')];

// ---- Member requests: possible duplicates -------------------------------------------------
String _matchText(Map m) => '${m['full_name'] ?? '—'} (ID ${m['member_no'] ?? '—'}, ${(m['loft_name'] ?? '').toString().isEmpty ? 'no loft name' : m['loft_name']})';

/// The warning lines for a member request (empty: the name and loft name are new to
/// the club). The server finds the matches, ignoring capitals and extra spaces.
List<String> duplicateLines(Map<String, dynamic> request) {
  final names = List<Map>.from(request['name_matches'] ?? const []), lofts = List<Map>.from(request['loft_matches'] ?? const []);
  return [
    if (names.isNotEmpty) 'Name already in your club: ${names.map(_matchText).join('; ')}',
    if (lofts.isNotEmpty) 'Loft name already in your club: ${lofts.map(_matchText).join('; ')}',
  ];
}
const newToClubText = 'Name and loft name are new to your club.';

/// The members a request can be merged into (name or loft matches, each once).
List<Map<String, dynamic>> mergeCandidates(Map<String, dynamic> request) {
  final seen = <Object?>{};
  return [
    for (final m in [...?request['name_matches'] as List?, ...?request['loft_matches'] as List?])
      if (seen.add((m as Map)['id'])) Map<String, dynamic>.from(m),
  ];
}
String mergeLabel(Map<String, dynamic> m) => 'Merge into ${_matchText(m)}${m['has_login'] == true ? ' · has their own login' : ''}';

// ---- Change history ------------------------------------------------------------------------
const _historyTables = {'races': 'Race', 'race_entries': 'Race entry', 'clock_events': 'Clocking', 'pigeons': 'Bird', 'password_reset': 'Password', 'member_link': 'Account merged'};
const _historyActions = {'insert': 'added', 'update': 'changed', 'delete': 'deleted'};
const _historyHidden = {'id', 'created_at', 'updated_at', 'club_id'};

Map<String, dynamic> _json(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return {};
}

/// "Race entry changed", "Clocking added"… for one Change history row.
String historyTitle(Map<String, dynamic> row) {
  final event = _json(row['new_data'])['event'];
  if (event != null) return '$event';
  return '${_historyTables[row['table_name']] ?? row['table_name']} ${_historyActions[row['action']] ?? row['action']}';
}

/// What the row is about (race name, ring number…), from its new or old data.
String historyWhat(Map<String, dynamic> row) {
  final d = {..._json(row['old_data']), ..._json(row['new_data'])};
  for (final k in ['name', 'pigeon_ring', 'ring_number', 'member', 'event']) {
    final v = d[k];
    if (v != null && '$v'.trim().isNotEmpty) return '$v';
  }
  return row['row_id'] == null ? '' : '#${row['row_id']}';
}

/// The fields a change touched: "status: draft → open" (at most [max]).
List<String> historyChanges(Map<String, dynamic> row, {int max = 6}) {
  if (row['action'] != 'update') return const [];
  final before = _json(row['old_data']), after = _json(row['new_data']);
  final out = <String>[];
  for (final k in after.keys) {
    if (_historyHidden.contains(k) || '${before[k]}' == '${after[k]}') continue;
    out.add('${k.replaceAll('_', ' ')}: ${before[k] ?? '—'} → ${after[k] ?? '—'}');
    if (out.length == max) break;
  }
  return out;
}

/// Race schedule: changing the release point of a saved race (pigeons may be entered,
/// the release time may be set) recalculates every bird's distance. null for a new race.
String? pointChangeWarning(Map<String, dynamic>? race) => race == null
    ? null
    : 'If you change the release point, the distance of every bird is recalculated, so speeds and results change${race['release_at_utc'] != null ? ' (the release time is already set)' : ''}.';
