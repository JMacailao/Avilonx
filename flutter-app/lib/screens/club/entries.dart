// Club → Race entries: the birds entered in a race. Add one (a bonded bird, or
// ring + sticker when the race does not need bonded birds) or remove one before
// the race is released. Each bird entered uses the club's credits (non-refundable).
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
  List<Map<String, dynamic>> _races = [], _entries = [], _members = [], _birds = [], _clocks = [];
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
      if (!mounted) return;
      setState(() {
        _races = races;
        _members = r[1];
        _birds = r[2];
        _entries = entries;
        _clocks = clocks;
        _credit = credit;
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

  Future<void> _add() async {
    final race = _race;
    if (race == null) return;
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddEntrySheet(race: race, members: _members, birds: _birds, entered: _entries),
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
                const Note('No race to enter birds in. Create the race on the website first.')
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
                if (e['barcode'] != null) 'Sticker ${e['barcode']}',
                if (e['nfc_tag'] != null) 'Tag ${formatNfcUid('${e['nfc_tag']}')}',
              ].join(' · ')),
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
  const AddEntrySheet({super.key, required this.race, required this.members, required this.birds, required this.entered});
  final Map<String, dynamic> race;
  final List<Map<String, dynamic>> members, birds, entered;

  @override
  State<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<AddEntrySheet> {
  final _sticker = TextEditingController(), _ring = TextEditingController(), _search = TextEditingController();
  int? _birdId, _memberId;
  bool _saving = false;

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
    setState(() => _saving = true);
    try {
      await Api.addEntry(values);
      if (!mounted) return;
      showMessage(context, 'Bird entered.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
            TextField(controller: _ring, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Ring number')),
          ],
          const SizedBox(height: 10),
          TextField(key: const Key('entry-sticker'), controller: _sticker, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sticker reference number', hintText: 'e.g. 00012326')),
          const SizedBox(height: 14),
          MainButton(label: 'Enter bird', icon: Icons.check, busy: _saving, onPressed: _save),
        ]),
      ),
    );
  }
}
