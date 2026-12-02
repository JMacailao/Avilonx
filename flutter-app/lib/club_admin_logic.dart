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
