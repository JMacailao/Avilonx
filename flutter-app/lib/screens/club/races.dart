// Club → Races: the club's race schedules. Create or edit one (race point,
// dates, release date and time in Philippine time, status, options) or delete
// it. Same rules as the website's Races page (the server checks them again).
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../club_admin_logic.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class RacesScreen extends StatefulWidget {
  const RacesScreen({super.key, this.club});
  final String? club;

  @override
  State<RacesScreen> createState() => _RacesScreenState();
}

class _RacesScreenState extends State<RacesScreen> {
  List<Map<String, dynamic>> _races = [], _points = [];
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
      final r = await Future.wait([Api.clubRaces(), Api.racePoints()]);
      if (!mounted) return;
      setState(() {
        _races = r[0];
        _points = r[1];
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open([Map<String, dynamic>? race]) async {
    if (_points.isEmpty) return showMessage(context, 'Add a race point first (More → Race points).', error: true);
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RaceFormPage(race: race, points: _points)));
    if (changed == true) _load();
  }

  static NoteKind statusKind(Object? s) => s == 'open' ? NoteKind.ok : s == 'closed' ? NoteKind.bad : NoteKind.warn;
  static String statusText(Object? s) => raceStatuses.where((x) => x.$1 == s).firstOrNull?.$2 ?? '$s';

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(key: const Key('add-race'), onPressed: () => _open(), icon: const Icon(Icons.add), label: const Text('New race')),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: EdgeInsets.zero, children: [
            AvHeader(title: 'Races', club: widget.club, subtitle: 'Race schedules', pigeon: 'pigeon-front'),
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
            if (_loading && _races.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
            if (!_loading && _races.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Note('No races yet. Press New race.')),
            for (final r in _races)
              ListTile(
                key: Key('race-${r['id']}'),
                leading: Container(width: 40, height: 40, decoration: neoBox(color: AvColors.blue, radius: 12, shadow: 2), child: const Icon(Icons.emoji_events_outlined, color: Colors.white, size: 22)),
                title: Text('${r['name']}${r['lap'] != null ? ' · Lap ${r['lap']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${r['release_location'] ?? ''}\n${r['release_at_utc'] == null ? 'Release not set' : 'Release ${phDateTime(r['release_at_utc'], seconds: false)}'}'),
                isThreeLine: true,
                trailing: Pill(statusText(r['status']), kind: statusKind(r['status'])),
                onTap: () => _open(r),
              ),
            const SizedBox(height: 90),
          ]),
        ),
      );
}

class RaceFormPage extends StatefulWidget {
  const RaceFormPage({super.key, this.race, required this.points});
  final Map<String, dynamic>? race;
  final List<Map<String, dynamic>> points;

  @override
  State<RaceFormPage> createState() => _RaceFormPageState();
}

class _RaceFormPageState extends State<RaceFormPage> {
  Map<String, dynamic>? get r => widget.race;
  late final _name = TextEditingController(text: '${r?['name'] ?? ''}');
  late final _lap = TextEditingController(text: r?['lap'] == null ? '' : '${r!['lap']}');
  late final _expiry = TextEditingController(text: r?['nfc_expiry_days'] == null ? '' : '${r!['nfc_expiry_days']}');
  late int? _pointId = (r?['race_point_id'] as num?)?.toInt() ?? (widget.points.length == 1 ? (widget.points.first['id'] as num).toInt() : null);
  late String _open = '${r?['open_date'] ?? phToday()}', _end = '${r?['end_date'] ?? phToday()}';
  late String _endTime = r?['end_time'] == null ? '' : '${r!['end_time']}'.substring(0, 5);
  late String _status = '${r?['status'] ?? 'draft'}';
  late String _relDate = utcToPhParts(r?['release_at_utc'])?.$1 ?? '', _relTime = utcToPhParts(r?['release_at_utc'])?.$2 ?? '';
  late bool _practice = r?['is_practice'] == true, _showUp = r?['requires_show_up'] != false, _bonding = r?['requires_bonding'] != false;
  bool _saving = false;

  bool get _released => r?['release_at_utc'] != null;

  @override
  void dispose() {
    _name.dispose();
    _lap.dispose();
    _expiry.dispose();
    super.dispose();
  }

  Future<String?> _pickDate(String current) async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: DateTime.tryParse(current) ?? now, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 3));
    return d == null ? null : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<String?> _pickTime(String current) async {
    final parts = current.split(':');
    final t = await showTimePicker(context: context, initialTime: parts.length == 2 ? TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])) : const TimeOfDay(hour: 6, minute: 0));
    return t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    final releaseAt = _relDate.isEmpty ? null : phLocalToUtc(_relDate, _relTime);
    if (_relDate.isNotEmpty && releaseAt == null) return showMessage(context, 'Choose both the release date and time.', error: true);
    final problems = raceProblems(name: _name.text, pointId: _pointId, openDate: _open, endDate: _end, status: _status, releaseAt: releaseAt, lap: _lap.text.trim(), expiryDays: _expiry.text.trim());
    if (problems.isNotEmpty) return showMessage(context, problems.first, error: true);
    final point = widget.points.firstWhere((p) => (p['id'] as num).toInt() == _pointId);
    if (r != null && _pointId != (r?['race_point_id'] as num?)?.toInt() && !await _confirm('Change the release point of ${r!['name']}?', pointChangeWarning(r)!)) return;
    final values = <String, dynamic>{
      'name': _name.text.trim(),
      'open_date': _open,
      'end_date': _end,
      'end_time': _endTime.isEmpty ? null : _endTime,
      'status': _status,
      'release_at_utc': releaseAt,
      'race_point_id': _pointId,
      'release_location': point['location'],
      'release_latitude': point['latitude'],
      'release_longitude': point['longitude'],
      'lap': _lap.text.trim().isEmpty ? null : int.parse(_lap.text.trim()),
      'nfc_expiry_days': _expiry.text.trim().isEmpty ? null : int.parse(_expiry.text.trim()),
      'is_practice': _practice,
      'requires_show_up': _showUp,
      if (!_released || _bonding != (r?['requires_bonding'] != false)) 'requires_bonding': _bonding,
    };
    if (r != null && _status == 'closed' && r!['status'] != 'closed') {
      final go = await _confirm('Close ${r!['name']}?', 'Clocking stops for this race.${_showUp ? ' Pigeons that did not show up before closing are disqualified.' : ''}');
      if (!go) return;
    }
    setState(() => _saving = true);
    try {
      await Api.saveRace((r?['id'] as num?)?.toInt(), values);
      if (!mounted) return;
      showMessage(context, r == null ? 'Race created.' : 'Race saved.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirm(String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(title: Text(title), content: Text(text), actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes')),
        ]),
      ) ==
      true;

  Future<void> _delete() async {
    if (!await _confirm('Delete ${r!['name']}?', 'A race with pigeons can be deleted only 6 months after its race day; its entries and clockings go with it. This cannot be undone.')) return;
    try {
      await Api.deleteRace((r!['id'] as num).toInt());
      if (!mounted) return;
      showMessage(context, 'Race deleted.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
  }

  Widget _pickTile(String label, String value, IconData icon, Future<void> Function() onTap, {Key? key}) => ListTile(
        key: key,
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: AvColors.blueDeep),
        title: Text(label, style: const TextStyle(color: AvColors.muted, fontSize: 13)),
        subtitle: Text(value.isEmpty ? 'Not set' : value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AvColors.ink)),
        trailing: const Icon(Icons.edit_calendar_outlined),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final release = _relDate.isEmpty ? '' : '$_relDate · $_relTime (PH time)';
    return Scaffold(
      appBar: AppBar(title: Text(r == null ? 'New race' : 'Edit race'), actions: [
        if (r != null) IconButton(key: const Key('delete-race'), tooltip: 'Delete race', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SectionCard(
          title: 'Race',
          icon: Icons.emoji_events_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(key: const Key('race-name'), controller: _name, decoration: const InputDecoration(labelText: 'Race name *')),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: const Key('race-point'),
              initialValue: _pointId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Race point (release point) *'),
              items: [for (final p in widget.points) DropdownMenuItem(value: (p['id'] as num).toInt(), child: Text('${p['location']} · ${p['sector'] ?? ''}', overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _pointId = v),
            ),
            if (pointChangeWarning(r) != null && _pointId != (r?['race_point_id'] as num?)?.toInt())
              Padding(padding: const EdgeInsets.only(top: 6), child: Note(pointChangeWarning(r)!, kind: NoteKind.warn, key: const Key('point-change-warn'))),
            const SizedBox(height: 12),
            TextField(key: const Key('race-lap'), controller: _lap, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Lap (optional)')),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Dates',
          icon: Icons.calendar_month_outlined,
          child: Column(children: [
            _pickTile('Start date', _open, Icons.event, () async {
              final d = await _pickDate(_open);
              if (d != null) setState(() => _open = d);
            }),
            _pickTile('End date', _end, Icons.event_available, () async {
              final d = await _pickDate(_end);
              if (d != null) setState(() => _end = d);
            }),
            _pickTile('End time (the race closes by itself)', _endTime, Icons.schedule, () async {
              final t = await _pickTime(_endTime);
              if (t != null) setState(() => _endTime = t);
            }),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Official release',
          subtitle: 'You can save without it; it is needed to open the race. Philippine time.',
          icon: Icons.flag_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _pickTile('Release date and time', release, Icons.flag, key: const Key('race-release'), () async {
              final d = await _pickDate(_relDate.isEmpty ? _open : _relDate);
              if (d == null) return;
              final t = await _pickTime(_relTime);
              if (t != null) {
                setState(() {
                  _relDate = d;
                  _relTime = t;
                });
              }
            }),
            if (_relDate.isNotEmpty) TextButton(
                  onPressed: () => setState(() {
                        _relDate = '';
                        _relTime = '';
                      }),
                  child: const Text('Clear release')),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Status and options',
          icon: Icons.tune,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<String>(
              key: const Key('race-status'),
              segments: [for (final (v, label) in raceStatuses) ButtonSegment(value: v, label: Text(label))],
              selected: {_status},
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            const SizedBox(height: 8),
            TextField(key: const Key('race-expiry'), controller: _expiry, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'RFID tag expiry in days (optional)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show up required'), subtitle: const Text('Birds are verified at the club before the race closes'), value: _showUp, onChanged: (v) => setState(() => _showUp = v)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bonded birds only'),
              subtitle: Text(_released ? 'Locked: the race is released' : 'Off: ring and sticker typed in on Race entries'),
              value: _bonding,
              onChanged: _released ? null : (v) => setState(() => _bonding = v),
            ),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Practice race'), subtitle: const Text('Not in public results; no credits used'), value: _practice, onChanged: (v) => setState(() => _practice = v)),
          ]),
        ),
        const SizedBox(height: 16),
        MainButton(label: r == null ? 'Create race' : 'Save race', icon: Icons.check, busy: _saving, onPressed: _save),
        const SizedBox(height: 30),
      ]),
    );
  }
}
