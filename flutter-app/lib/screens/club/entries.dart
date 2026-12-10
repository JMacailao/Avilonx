// Club → Race entries: the birds entered in a race. Add one (a bonded bird, or
// ring + sticker when the race does not need bonded birds) with its category, race
// type, pooling and remarks, or remove one before the race is released. Each bird
// entered uses the club's credits (non-refundable). As on the website, the race's
// overall laps show above the list (SUPERSET Lap 2 of 5 · tick SS · minimum speed),
// and a bird that had the remark in an earlier lap gets it ticked.
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class EntriesScreen extends StatefulWidget {
  const EntriesScreen({super.key, this.club});
  final String? club;

  @override
  State<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends State<EntriesScreen> {
  List<Map<String, dynamic>> _races = [], _entries = [], _members = [], _birds = [], _clocks = [], _laps = [];
  /// Shared entries: this race's sends to other clubs, by entry id.
  Map<int, List<Map<String, dynamic>>> _shares = {};
  List<String> _remarks = [];
  /// Remark (upper case) → the overall categories it is linked to.
  Map<String, String> _overallByRemark = {};
  Map<String, dynamic>? _credit;
  int? _raceId;
  bool _loading = true;
  String? _error;

  Map<String, dynamic>? get _race => _races.where((r) => r['id'] == _raceId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([Api.clubRaces(), Api.membersFull(), Api.bondedBirds()]);
      final races = r[0].where((x) => x['status'] != 'closed').toList();
      _raceId ??= races.isEmpty ? null : (races.first['id'] as num).toInt();
      if (_raceId != null && !races.any((x) => x['id'] == _raceId)) _raceId = races.isEmpty ? null : (races.first['id'] as num).toInt();
      final entries = _raceId == null ? <Map<String, dynamic>>[] : await Api.entriesOfRace(_raceId!);
      final clocks = await Api.clocksOfEntries(entries.map((e) => (e['id'] as num).toInt()).toList());
      final credit = await Api.creditStatus();
      final extra = await Future.wait<Object>([
        Api.remarks().catchError((_) => <Map<String, dynamic>>[]),
        Api.overallCategories().catchError((_) => <Map<String, dynamic>>[]),
        _raceId == null ? Future.value(<Map<String, dynamic>>[]) : Api.raceOverallLaps(_raceId!).catchError((_) => <Map<String, dynamic>>[]),
        _raceId == null ? Future.value(<Map<String, dynamic>>[]) : Api.sharesOfRace(_raceId!).catchError((_) => <Map<String, dynamic>>[]),
      ]);
      final remarkRows = extra[0] as List<Map<String, dynamic>>, cats = extra[1] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _races = races;
        _members = r[1];
        _birds = r[2];
        _entries = entries;
        _shares = {};
        for (final s in extra[3] as List<Map<String, dynamic>>) {
          _shares.putIfAbsent((s['entry_id'] as num).toInt(), () => []).add(s);
        }
        _clocks = clocks;
        _credit = credit;
        _remarks = [for (final o in remarkRows) if (o['is_active'] != false && o['is_active'] != 0) '${o['label']}'];
        _overallByRemark = {};
        for (final c in cats) {
          final label = '${c['remark_label'] ?? ''}'.trim().toUpperCase();
          if (label.isEmpty) continue;
          _overallByRemark[label] = _overallByRemark[label] == null ? '${c['name']}' : '${_overallByRemark[label]}, ${c['name']}';
        }
        _laps = extra[2] as List<Map<String, dynamic>>;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _member(Object? id) {
    final m = _members.where((x) => x['id'] == id).firstOrNull;
    return m == null ? 'Member' : '${m['full_name']} (${m['member_no'] ?? '—'})';
  }

  Future<void> _remove(Map<String, dynamic> e) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${e['pigeon_ring']}?'),
        content: const Text('The credits used for this bird are not refunded.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove'))],
      ),
    );
    if (go != true) return;
    try {
      await Api.deleteEntry((e['id'] as num).toInt());
      if (mounted) showMessage(context, 'Entry removed.');
      _load();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
  }

  /// Also join: tick the member's other clubs' races this entry is sent to.
  Future<void> _alsoJoin(Map<String, dynamic> e) async {
    final id = (e['id'] as num).toInt();
    final List<Map<String, dynamic>> targets;
    try {
      targets = await Api.shareTargets((e['member_id'] as num).toInt());
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
      return;
    }
    if (!mounted) return;
    if (targets.isEmpty) {
      return showMessage(context, 'This member is not in another club that takes shared entries, or that club has no race open for entries.');
    }
    final list = _shares[id] ?? const <Map<String, dynamic>>[];
    final joined = {for (final s in list) if (s['status'] == 'accepted') (s['race_id'] as num).toInt()};
    final picked = {for (final s in list) if (s['status'] == 'pending' || s['status'] == 'accepted') (s['race_id'] as num).toInt()};
    final send = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text('Also join · ${e['pigeon_ring']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Sticker ${e['barcode']}. The club of each race ticked gets this entry to accept: no second encoding there, and one scan clocks the bird in every race. Untick a waiting one to take it back.',
                  style: const TextStyle(color: AvColors.muted)),
              const SizedBox(height: 10),
              AlsoJoinPicker(targets: targets, picked: picked, locked: joined, onChanged: () => set(() {})),
              const SizedBox(height: 12),
              FilledButton(key: const Key('also-join-send'), onPressed: () => Navigator.pop(c, true), child: const Text('Send')),
            ]),
          ),
        ),
      ),
    );
    if (send != true) return;
    try {
      final r = await Api.shareSend(id, [...{...picked, ...joined}]);
      if (!mounted) return;
      final sent = (r['sent'] as num?)?.toInt() ?? 0, back = (r['cancelled'] as num?)?.toInt() ?? 0;
      showMessage(context, sent == 0 && back == 0 ? 'Nothing changed.' : [if (sent > 0) 'Sent to $sent race${sent == 1 ? '' : 's'}: waiting for that club to accept.', if (back > 0) '$back taken back.'].join(' '));
      _load();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
  }

  Future<void> _add() async {
    final race = _race;
    if (race == null) return;
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddEntrySheet(race: race, members: _members, birds: _birds, entered: _entries, remarks: _remarks, overallByRemark: _overallByRemark, laps: _laps),
    );
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final race = _race;
    final released = race?['release_at_utc'] != null;
    final price = (_credit?['bird_price'] as num?)?.toDouble() ?? 0, balance = (_credit?['balance'] as num?)?.toDouble() ?? 0;
    return Scaffold(
      floatingActionButton: race == null || released
          ? null
          : FloatingActionButton.extended(key: const Key('add-entry'), onPressed: _add, icon: const Icon(Icons.add), label: const Text('Enter a bird')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Race entries', club: widget.club, subtitle: '${_entries.length} birds entered', pigeon: 'pigeon-curious'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_error != null) ...[Note(_error!, kind: NoteKind.bad), const SizedBox(height: 10)],
              if (_credit != null && price > 0) ...[
                Note(
                  balance < price ? 'No credits left: birds cannot be entered. Buy credits on Billing.' : '${balance.toStringAsFixed(0)} credits · about ${(balance / price).floor()} birds (${price.toStringAsFixed(2)} per bird).',
                  kind: balance < price ? NoteKind.bad : (_credit!['low'] == true ? NoteKind.warn : NoteKind.info),
                ),
                const SizedBox(height: 10),
              ],
              if (_races.isEmpty && !_loading)
                const Note('No race to enter birds in. Create the race first (Races tab).')
              else
                DropdownButtonFormField<int>(
                  key: const Key('entries-race'),
                  initialValue: _raceId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Race', prefixIcon: Icon(Icons.emoji_events_outlined)),
                  items: [for (final r in _races) DropdownMenuItem(value: (r['id'] as num).toInt(), child: Text('${r['name']} · ${r['release_location'] ?? ''}', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) {
                    setState(() => _raceId = v);
                    _load();
                  },
                ),
              if (released) ...[const SizedBox(height: 10), const Note('This race is released: entries can no longer be added, edited or removed.', kind: NoteKind.warn)],
              for (final l in _laps) ...[const SizedBox(height: 10), OverallLapBanner(lap: l)],
            ]),
          ),
          if (_loading && _entries.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          if (!_loading && race != null && _entries.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Note('No birds entered yet.')),
          for (final e in _entries)
            ListTile(
              key: Key('entry-${e['id']}'),
              leading: Icon(e['nfc_tag'] != null ? Icons.contactless : Icons.qr_code_2, color: AvColors.blueDeep),
              title: Text('${e['pigeon_ring']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([
                _member(e['member_id']),
                if (entryRemarks(e['remarks']).isNotEmpty) entryRemarks(e['remarks']).join(', '),
                if (e['barcode'] != null) 'Sticker ${e['barcode']}',
                if (e['nfc_tag'] != null) 'Tag ${formatNfcUid('${e['nfc_tag']}')}',
                for (final s in _shares[(e['id'] as num).toInt()] ?? const <Map<String, dynamic>>[]) shareLine(s),
              ].join(' · ')),
              // Also join: send this entry to the member's other clubs (sticker needed).
              onTap: released || e['barcode'] == null ? null : () => _alsoJoin(e),
              trailing: _clocks.any((c) => c['race_entry_id'] == e['id'])
                  ? const Pill('Clocked', kind: NoteKind.ok)
                  : released
                      ? null
                      : IconButton(tooltip: 'Remove', onPressed: () => _remove(e), icon: const Icon(Icons.delete_outline)),
            ),
          const SizedBox(height: 90),
        ]),
      ),
    );
  }
}

/// Enter one bird: a bonded bird (its member, ring and tag come with it) plus
/// its sticker, or (races without bonding) member, ring and sticker or tag.
class AddEntrySheet extends StatefulWidget {
  const AddEntrySheet({super.key, required this.race, required this.members, required this.birds, required this.entered, this.remarks = const [], this.overallByRemark = const {}, this.laps = const [], this.save, this.targets, this.share});
  final Map<String, dynamic> race;
  final List<Map<String, dynamic>> members, birds, entered;
  /// The club's remarks (tick boxes), the overall categories each feeds, the race's overall laps.
  final List<String> remarks;
  final Map<String, String> overallByRemark;
  final List<Map<String, dynamic>> laps;
  /// For tests (default: the server): saving (the saved row), the member's other clubs, sending.
  final Future<Object?> Function(Map<String, dynamic> values)? save;
  final Future<List<Map<String, dynamic>>> Function(int memberId)? targets;
  final Future<Map<String, dynamic>> Function(int entryId, List<int> raceIds)? share;

  @override
  State<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<AddEntrySheet> {
  final _sticker = TextEditingController(), _ring = TextEditingController(), _search = TextEditingController();
  int? _birdId, _memberId;
  bool _saving = false;
  String _category = entryCategories.first, _raceType = entryRaceTypes.first;
  bool _pooling = false;
  final Set<String> _ticked = {};
  /// Remarks ticked by themselves (bird of an earlier lap) and those the user changed.
  final Set<String> _autoTicked = {}, _manual = {};
  /// Also join: the member's other clubs and races, and the races ticked.
  List<Map<String, dynamic>> _targets = const [];
  int? _targetsOf;
  final Set<int> _join = {};

  void _loadTargets(int? member) {
    if (member == _targetsOf) return;
    _targetsOf = member;
    _join.clear();
    _targets = const [];
    if (member == null) return;
    (widget.targets ?? Api.shareTargets)(member).then((t) {
      if (mounted && _targetsOf == member) setState(() => _targets = t);
    }).catchError((_) {});
  }

  bool get _bonding => widget.race['requires_bonding'] != false;

  @override
  void dispose() {
    _sticker.dispose();
    _ring.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final values = <String, dynamic>{'race_id': widget.race['id']};
    if (_bonding) {
      if (_birdId == null) return showMessage(context, 'Choose a bonded bird.', error: true);
      values['pigeon_id'] = _birdId;
    } else {
      if (_memberId == null || _ring.text.trim().isEmpty) return showMessage(context, 'Choose the member and type the ring number.', error: true);
      values['member_id'] = _memberId;
      values['pigeon_ring'] = _ring.text.trim().toUpperCase();
    }
    if (_sticker.text.trim().isNotEmpty) values['barcode'] = _sticker.text.trim();
    values['category'] = _category;
    values['race_type'] = _raceType;
    values['pooling'] = _pooling ? 1 : 0;
    if (_ticked.isNotEmpty) values['remarks'] = [for (final r in widget.remarks) if (_ticked.contains(r)) r];
    setState(() => _saving = true);
    try {
      final saved = await (widget.save ?? Api.addEntry)(values);
      var note = '';
      final id = saved is Map ? (saved['id'] as num?)?.toInt() : null;
      if (_join.isNotEmpty && id != null) {
        try {
          final r = await (widget.share ?? Api.shareSend)(id, _join.toList());
          final n = (r['sent'] as num?)?.toInt() ?? 0;
          if (n > 0) note = ' Sent to $n other club race${n == 1 ? '' : 's'}: waiting for that club to accept.';
        } catch (error) {
          note = ' Not sent to the other club: ${errorText(error)}';
        }
      }
      if (!mounted) return;
      showMessage(context, 'Bird entered.$note');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// The member and ring chosen now (a bonded bird brings both).
  (int?, String) get _who {
    if (_bonding) {
      final b = widget.birds.where((x) => x['id'] == _birdId).firstOrNull;
      return ((b?['member_id'] as num?)?.toInt(), '${b?['ring_number'] ?? ''}'.trim().toUpperCase());
    }
    return (_memberId, _ring.text.trim().toUpperCase());
  }

  /// The laps whose remark this bird had in an earlier lap: ticked by themselves.
  List<Map<String, dynamic>> get _earlierLaps {
    final (member, ring) = _who;
    if (member == null || ring.isEmpty) return const [];
    return [
      for (final l in widget.laps)
        if ((l['earlier_birds'] as List? ?? const []).any((b) => (b as Map)['member_id'] == member && '${b['pigeon_ring'] ?? ''}'.trim().toUpperCase() == ring)) l,
    ];
  }

  void _autoTick() {
    final earlier = {for (final l in _earlierLaps) '${l['remark']}'.trim().toUpperCase()};
    for (final r in widget.remarks) {
      final key = r.trim().toUpperCase();
      if (_manual.contains(r)) continue;
      if (earlier.contains(key) && !_ticked.contains(r)) {
        _ticked.add(r);
        _autoTicked.add(r);
      } else if (!earlier.contains(key) && _autoTicked.remove(r)) {
        _ticked.remove(r);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    _autoTick();
    _loadTargets(_who.$1);
    final earlierLaps = _earlierLaps;
    final taken = widget.entered.map((e) => e['pigeon_id']).toSet();
    final q = _search.text.trim().toLowerCase();
    String owner(Object? id) => '${widget.members.where((m) => m['id'] == id).firstOrNull?['full_name'] ?? ''}';
    final birds = widget.birds.where((b) => !taken.contains(b['id']) && (q.isEmpty || '${b['ring_number']} ${b['bird_name'] ?? ''} ${owner(b['member_id'])}'.toLowerCase().contains(q))).take(60).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('Enter a bird in ${widget.race['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (_bonding) ...[
            TextField(controller: _search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search ring, bird name or member'), onChanged: (_) => setState(() {})),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView(shrinkWrap: true, children: [
                if (birds.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No bonded bird found. Bond birds on the website (Bird bonding).')),
                for (final b in birds)
                  ListTile(
                    key: Key('bird-${b['id']}'),
                    selected: _birdId == b['id'],
                    leading: Icon(_birdId == b['id'] ? Icons.check_circle : Icons.circle_outlined, color: _birdId == b['id'] ? AvColors.blue : AvColors.muted),
                    onTap: () => setState(() => _birdId = (b['id'] as num).toInt()),
                    title: Text('${b['ring_number']}${(b['bird_name'] ?? '') != '' ? ' · ${b['bird_name']}' : ''}'),
                    subtitle: Text('${owner(b['member_id'])} · ${b['bond_type'] == 'ring' ? 'ring only' : 'RFID'}'),
                  ),
              ]),
            ),
          ] else ...[
            DropdownButtonFormField<int>(
              initialValue: _memberId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Member'),
              items: [for (final m in widget.members) DropdownMenuItem(value: (m['id'] as num).toInt(), child: Text('${m['full_name']} (${m['member_no'] ?? '—'})', overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _memberId = v),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('entry-ring'),
              controller: _ring,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Ring number'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 10),
          TextField(key: const Key('entry-sticker'), controller: _sticker, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sticker reference number', hintText: 'e.g. 00012326')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: const Key('entry-category'),
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [for (final c in entryCategories) DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                key: const Key('entry-race-type'),
                initialValue: _raceType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Race type'),
                items: [for (final c in entryRaceTypes) DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _raceType = v ?? _raceType),
              ),
            ),
          ]),
          SwitchListTile(
            key: const Key('entry-pooling'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Pooling'),
            value: _pooling,
            onChanged: (v) => setState(() => _pooling = v),
          ),
          for (final l in widget.laps) ...[OverallLapBanner(lap: l, compact: true), const SizedBox(height: 6)],
          if (widget.remarks.isNotEmpty) ...[
            const Text('Remarks', style: TextStyle(fontWeight: FontWeight.w700)),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final r in widget.remarks)
                FilterChip(
                  key: Key('entry-remark-$r'),
                  selected: _ticked.contains(r),
                  label: Text(widget.overallByRemark[r.trim().toUpperCase()] == null ? r : '$r 🏆 ${widget.overallByRemark[r.trim().toUpperCase()]}'),
                  onSelected: (on) => setState(() {
                    _manual.add(r);
                    on ? _ticked.add(r) : _ticked.remove(r);
                  }),
                ),
            ]),
            for (final l in earlierLaps)
              if (widget.remarks.any((r) => r.trim().toUpperCase() == '${l['remark']}'.trim().toUpperCase()))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${l['remark']} ticked: this bird was in ${l['name']} in an earlier lap. Untick it to leave ${l['name']}.',
                      key: Key('entry-auto-${l['category_id']}'), style: const TextStyle(fontSize: 12.5, color: AvColors.blue)),
                ),
          ],
          if (_targets.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Also join', style: TextStyle(fontWeight: FontWeight.w700)),
            const Text('This member is also in another club. Tick its races to send this entry there: that club accepts it, with no second encoding of the sticker.',
                style: TextStyle(fontSize: 12.5, color: AvColors.muted)),
            const SizedBox(height: 6),
            AlsoJoinPicker(targets: _targets, picked: _join, onChanged: () => setState(() {})),
          ],
          const SizedBox(height: 14),
          MainButton(label: 'Enter bird', icon: Icons.check, busy: _saving, onPressed: _save),
        ]),
      ),
    );
  }
}

/// The choices of the website's entry form.
const entryCategories = ['Open Category', 'Young Bird', 'Old Bird', 'Special Category'];
const entryRaceTypes = ['Regular Race/Set', 'Training Toss', 'Special Race'];

/// An entry's remarks (a JSON list or a list).
List<String> entryRemarks(Object? value) {
  if (value is List) return [for (final r in value) '$r'];
  if (value is String && value.trim().startsWith('[')) {
    try {
      return [for (final r in jsonDecode(value) as List) '$r'];
    } catch (_) {/* not JSON */}
  }
  return const [];
}

/// One overall category this race is a lap of (as on the website): the lap, the remark
/// to tick, the minimum speed and the birds counted; 'next' (becomes the next Auto lap
/// when you tick it) and 'full' (every lap taken: the remark here does not count).
List<String> overallLapLines(Map<String, dynamic> l) {
  String n(Object? v) => v is num ? (v == v.roundToDouble() ? '${v.toInt()}' : '$v') : '${v ?? ''}';
  final entered = (l['entered'] as num?)?.toInt() ?? 0;
  if (l['state'] == 'full') {
    return [
      '🏆 ${l['name']} is full (${l['laps']} of ${l['laps']} laps).',
      '⚠ ${l['remark']} ticked in this race does not count for ${l['name']}${entered > 0 ? ' ($entered bird${entered == 1 ? '' : 's'} entered with it here)' : ''}. Add a lap on Overall results to count it.',
    ];
  }
  final missing = [for (final m in (l['missing'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
  final notEntered = (l['not_entered'] as num?)?.toInt() ?? 0;
  return [
    '🏆 ${l['name']} · ${l['state'] == 'next' ? 'becomes Lap ${l['lap']} of ${l['laps']} when you tick' : 'Lap ${l['lap']} of ${l['laps']} · tick'} ${l['remark']} · minimum ${n(l['min_speed'])} m/min${l['kind'] == 'knockout' ? ' · knockout' : ''}',
    '$entered bird${entered == 1 ? '' : 's'} entered with ${l['remark']}${l['entered_before'] != null ? ' (Lap ${(l['lap'] as num) - 1}: ${l['entered_before']})' : ''}.'
        '${notEntered > 0 ? ' $notEntered bird${notEntered == 1 ? '' : 's'} from earlier laps not entered yet.' : ''}',
    if (missing.isNotEmpty)
      '⚠ Entered here without ${l['remark']} (in ${l['name']} in an earlier lap, so this lap counts 0): '
          '${missing.take(8).map((m) => '${m['pigeon_ring']} (${m['member']})').join(', ')}${missing.length > 8 ? ' and ${missing.length - 8} more' : ''}.',
  ];
}

class OverallLapBanner extends StatelessWidget {
  const OverallLapBanner({super.key, required this.lap, this.compact = false});
  final Map<String, dynamic> lap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final lines = overallLapLines(lap);
    final full = lap['state'] == 'full';
    return Container(
      key: Key('overall-lap-banner-${lap['category_id']}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: full ? AvColors.warnBg : AvColors.blueLight, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(lines.first, style: TextStyle(fontWeight: FontWeight.w800, color: full ? AvColors.warn : AvColors.blueDeep)),
        for (final line in lines.skip(1).take(compact ? 1 : lines.length))
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(line, style: TextStyle(fontSize: 12.5, color: line.startsWith('⚠') ? AvColors.warn : AvColors.ink)),
          ),
      ]),
    );
  }
}

/// One send of an entry to another club's race: "Joined: Club · Race".
String shareLine(Map<String, dynamic> s) {
  final what = switch (s['status']) {
    'accepted' => 'Joined',
    'declined' => 'Declined',
    'expired' => 'Lapsed',
    _ => 'Waiting',
  };
  final reason = '${s['reason'] ?? ''}'.trim();
  return '$what: ${s['club_name']} · ${s['race_name']}${reason.isEmpty ? '' : ' ($reason)'}';
}

/// The member's other clubs and their races, as chips to tick (Also join).
class AlsoJoinPicker extends StatelessWidget {
  const AlsoJoinPicker({super.key, required this.targets, required this.picked, this.locked = const {}, required this.onChanged});
  final List<Map<String, dynamic>> targets;
  final Set<int> picked, locked;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final t in targets) ...[
          Text('${t['club_name']} · member ${t['member_no'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, color: AvColors.blueDeep)),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final r in (t['races'] as List? ?? const []).map((x) => Map<String, dynamic>.from(x as Map)))
              FilterChip(
                key: Key('also-join-${r['id']}'),
                selected: picked.contains((r['id'] as num).toInt()) || locked.contains((r['id'] as num).toInt()),
                label: Text('${r['name']}${r['release_location'] != null ? ' · ${r['release_location']}' : ''}${locked.contains((r['id'] as num).toInt()) ? ' (joined)' : ''}'),
                onSelected: locked.contains((r['id'] as num).toInt())
                    ? null
                    : (on) {
                        final id = (r['id'] as num).toInt();
                        on ? picked.add(id) : picked.remove(id);
                        onChanged();
                      },
              ),
          ]),
          const SizedBox(height: 6),
        ],
      ]);
}
