// Club → Shared entries: birds other clubs entered and sent here with "Also join",
// for a member who is also in this club (api/lib/entry_shares.php), like the website
// page. Accept: the bird is entered in this club's race with the same ring and sticker
// (no second encoding; this club's price per bird applies), and one scan clocks it in
// both races. Decline: with a reason the sending club sees. The administrator can
// switch receiving on or off.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

typedef SharesLoad = Future<Map<String, dynamic>> Function(String status);
typedef SharesDecide = Future<Map<String, dynamic>> Function(List<int> ids, bool accept, String reason);

class SharedEntriesScreen extends StatefulWidget {
  const SharedEntriesScreen({super.key, this.club, this.admin = true, this.load, this.decide, this.setAccept});
  final String? club;
  final bool admin;
  final SharesLoad? load;
  final SharesDecide? decide;
  final Future<void> Function(bool on)? setAccept;

  @override
  State<SharedEntriesScreen> createState() => _SharedEntriesScreenState();
}

class _SharedEntriesScreenState extends State<SharedEntriesScreen> {
  static const _tabs = [('pending', 'Waiting'), ('accepted', 'Accepted'), ('declined', 'Declined'), ('expired', 'Lapsed')];
  String _status = 'pending';
  bool _accept = true, _loading = true;
  Map<String, int> _counts = const {};
  List<Map<String, dynamic>> _rows = [];
  Object? _error;
  int? _declining;
  final _reason = TextEditingController();
  int _ticket = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await (widget.load ?? Api.sharesList)(_status);
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _accept = data['accept'] == true;
        _counts = {for (final e in Map<String, dynamic>.from(data['counts'] as Map? ?? const {}).entries) e.key: (e.value as num).toInt()};
        _rows = [for (final r in (data['rows'] as List? ?? const [])) Map<String, dynamic>.from(r as Map)];
        _declining = null;
      });
    } catch (e) {
      if (mounted && ticket == _ticket) setState(() => _error = e);
    }
    if (mounted && ticket == _ticket) setState(() => _loading = false);
  }

  Future<void> _decide(List<int> ids, bool accept, [String reason = '']) async {
    try {
      final data = await (widget.decide ?? Api.sharesDecide)(ids, accept, reason);
      _reason.clear();
      await _load();
      final skipped = (data['skipped'] as List? ?? const []);
      if (mounted && skipped.isNotEmpty) showMessage(context, '${data['changed']} accepted. Still waiting: ${skipped.join(' ')}', error: true);
    } catch (e) {
      if (mounted) showMessage(context, errorText(e), error: true);
    }
  }

  Future<void> _acceptAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Accept all?'),
        content: Text('Accept all ${_rows.length} entries shown? Each is entered in its race, and your price per bird applies.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Accept all')),
        ],
      ),
    );
    if (ok == true) await _decide([for (final r in _rows) (r['id'] as num).toInt()], true);
  }

  Future<void> _toggleAccept(bool on) async {
    setState(() => _accept = on);
    try {
      await (widget.setAccept ?? Api.setSharedEntries)(on);
    } catch (e) {
      if (!mounted) return;
      setState(() => _accept = !on);
      showMessage(context, errorText(e), error: true);
    }
  }

  // One row of the list: bird and sticker with the status at the right, then the
  // member, the race, who sent it and the actions (same as the website's list).
  Widget _row(Map<String, dynamic> r) {
    final id = (r['id'] as num).toInt();
    final status = '${r['status']}';
    final member = [r['member_no'], r['member_name']].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
    final (pillText, pillColor) = switch (status) {
      'accepted' => ('✓ Accepted', AvColors.ok),
      'declined' => ('✗ Declined', AvColors.bad),
      'expired' => ('Lapsed', AvColors.muted),
      _ => ('Waiting', AvColors.warn),
    };
    const muted = TextStyle(fontSize: 12.5, color: AvColors.muted);
    Widget line(String label, String value, String small) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Text('$label ', style: const TextStyle(color: AvColors.muted, fontSize: 13.5)), Flexible(child: Text(value, style: const TextStyle(fontSize: 13.5)))]),
            if (small.isNotEmpty) Text(small, style: muted),
          ]),
        );
    final needsBird = r['needs_bird'] == true && status == 'pending';
    return Padding(
      key: Key('se-row-$id'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              Text('${r['pigeon_ring'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text('${r['barcode'] ?? '—'}', style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            ]),
          ),
          Text(pillText, style: TextStyle(color: pillColor, fontWeight: FontWeight.w800, fontSize: 13)),
        ]),
        Text('${member.isEmpty ? '—' : member}${r['loft_name'] != null ? ' · ${r['loft_name']}' : ''}', style: muted),
        if (needsBird)
          Text(
            r['bird_found'] == true
                ? "Bonded birds only: the member's bird with this ring is used."
                : 'Bonded birds only: bond ${r['pigeon_ring'] ?? 'this bird'} to this member on Bird bonding first, then accept.',
            key: Key('se-bird-$id'),
            style: TextStyle(fontSize: 12.5, color: r['bird_found'] == true ? AvColors.muted : AvColors.bad),
          ),
        line('For', '${r['race_name']}', r['release_at_utc'] != null ? 'release ${phDateTime(r['release_at_utc'])}' : '${r['release_location'] ?? ''}'),
        line('From', '${r['from_club'] ?? '—'}', [r['from_race'], r['sent_by'], phDateTime(r['created_at'])].where((x) => x != null && '$x'.isNotEmpty).join(' · ')),
        if (status == 'pending' && _declining != id)
          Row(children: [
            TextButton(key: Key('se-accept-$id'), onPressed: () => _decide([id], true), child: const Text('Accept')),
            TextButton(
              key: Key('se-decline-$id'),
              style: TextButton.styleFrom(foregroundColor: AvColors.bad),
              onPressed: () => setState(() {
                _declining = id;
                _reason.clear();
              }),
              child: const Text('Decline'),
            ),
          ]),
        if (status == 'pending' && _declining == id) ...[
          const SizedBox(height: 6),
          TextField(
            key: const Key('se-reason'),
            controller: _reason,
            maxLength: 300,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Reason (the sending club sees it)', hintText: 'For example: not a member here this season'),
          ),
          Row(children: [
            TextButton(
              key: Key('se-decline-confirm-$id'),
              style: TextButton.styleFrom(foregroundColor: AvColors.bad),
              onPressed: () {
                if (_reason.text.trim().isEmpty) return showMessage(context, 'Write the reason (the sending club sees it).', error: true);
                _decide([id], false, _reason.text.trim());
              },
              child: const Text('Decline'),
            ),
            TextButton(onPressed: () => setState(() => _declining = null), child: const Text('Cancel')),
          ]),
        ],
        if (status != 'pending')
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              [
                '${pillText.replaceFirst(RegExp(r'^[✓✗] '), '')}${r['decided_by'] != null ? ' by ${r['decided_by']}' : ''}',
                if (r['decided_at'] != null) phDateTime(r['decided_at']),
                if (r['reason'] != null && '${r['reason']}'.isNotEmpty) '${r['reason']}',
                if (status == 'expired') 'the race was released or closed before it was accepted',
              ].join(' · '),
              style: muted,
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Shared entries', club: widget.club, subtitle: '${_counts['pending'] ?? 0} waiting', pigeon: 'pigeon-side'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text(
                  'Birds another club entered and sent here with Also join, for a member who is also in your club. Accept to enter the bird in your race with the same ring and sticker (no second encoding; your price per bird applies). One scan of the sticker then clocks it in both races.',
                  style: TextStyle(color: AvColors.muted)),
              if (widget.admin)
                SwitchListTile(
                  key: const Key('se-allow'),
                  contentPadding: EdgeInsets.zero,
                  value: _accept,
                  onChanged: _toggleAccept,
                  title: const Text('Take entries from other clubs', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Other clubs can send their entries of your members to your races.'),
                ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<String>(
                  segments: [for (final (k, l) in _tabs) ButtonSegment(value: k, label: Text('$l ${_counts[k] ?? 0}', key: Key('se-tab-$k')))],
                  selected: {_status},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) {
                    setState(() => _status = s.first);
                    _load();
                  },
                ),
              ),
              if (_status == 'pending' && _rows.length > 1) ...[
                const SizedBox(height: 8),
                FilledButton(key: const Key('se-accept-all'), onPressed: _acceptAll, child: const Text('Accept all')),
              ],
              const SizedBox(height: 12),
              if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
              if (_error != null) Note(errorText(_error!), kind: NoteKind.bad),
              if (!_loading && _error == null && _rows.isEmpty)
                Note(_status == 'pending'
                    ? 'Nothing waiting. When another club sends an entry of one of your members with Also join, it shows here.'
                    : 'No ${_tabs.firstWhere((t) => t.$1 == _status).$2.toLowerCase()} entries.'),
              if (!_loading && _rows.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AvColors.line), borderRadius: BorderRadius.circular(12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final (i, r) in _rows.indexed) ...[if (i > 0) const Divider(height: 1), _row(r)],
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
