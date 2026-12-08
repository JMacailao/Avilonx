// Club → Check sticker: birds a member saved with a sticker code that matched no
// sticker of theirs (api/lib/check_sticker.php), like the website page. Each shows
// the code sent next to the bird's real scratch code (the digits that differ
// marked); the club accepts it (a normal clocking) or rejects it with a reason.
// The administrator can switch Check sticker clocking on or off.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

typedef CheckStickerLoad = Future<Map<String, dynamic>> Function(String status, String? date);
typedef CheckStickerDecide = Future<void> Function(List<int> ids, bool accept, String reason);

class CheckStickerScreen extends StatefulWidget {
  const CheckStickerScreen({super.key, this.club, this.admin = true, this.load, this.decide, this.setAllow});
  final String? club;
  final bool admin;
  final CheckStickerLoad? load;
  final CheckStickerDecide? decide;
  final Future<void> Function(bool on)? setAllow;

  @override
  State<CheckStickerScreen> createState() => _CheckStickerScreenState();
}

class _CheckStickerScreenState extends State<CheckStickerScreen> {
  static const _tabs = [('waiting', 'Waiting'), ('accepted', 'Accepted'), ('rejected', 'Rejected')];
  String _status = 'waiting';
  String? _date;
  bool _allow = true, _loading = true;
  Map<String, int> _counts = const {};
  List<Map<String, dynamic>> _rows = [];
  Object? _error;
  int? _rejecting;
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
      final data = await (widget.load ?? Api.checkStickerList)(_status, _date);
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _allow = data['allow'] == true;
        _counts = {for (final e in Map<String, dynamic>.from(data['counts'] as Map? ?? const {}).entries) e.key: (e.value as num).toInt()};
        _rows = [for (final r in (data['rows'] as List? ?? const [])) Map<String, dynamic>.from(r as Map)];
        _rejecting = null;
      });
    } catch (e) {
      if (mounted && ticket == _ticket) setState(() => _error = e);
    }
    if (mounted && ticket == _ticket) setState(() => _loading = false);
  }

  Future<void> _decide(List<int> ids, bool accept, [String reason = '']) async {
    try {
      await (widget.decide ?? Api.checkStickerDecide)(ids, accept, reason);
      _reason.clear();
      await _load();
    } catch (e) {
      if (mounted) showMessage(context, errorText(e), error: true);
    }
  }

  Future<void> _acceptAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Accept all?'),
        content: Text('Accept all ${_rows.length} birds shown? Each becomes a normal clocking in the results.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Accept all')),
        ],
      ),
    );
    if (ok == true) await _decide([for (final r in _rows) (r['id'] as num).toInt()], true);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDate: _date == null ? now : DateTime.parse(_date!),
    );
    if (picked == null) return;
    setState(() => _date = '${picked.year}-${'${picked.month}'.padLeft(2, '0')}-${'${picked.day}'.padLeft(2, '0')}');
    await _load();
  }

  Future<void> _toggleAllow(bool on) async {
    setState(() => _allow = on);
    try {
      await (widget.setAllow ?? Api.setCheckSticker)(on);
    } catch (e) {
      if (!mounted) return;
      setState(() => _allow = !on);
      showMessage(context, errorText(e), error: true);
    }
  }

  /// The code sent, the digits that differ from the sticker's scratch code in red.
  Widget _codeDiff(String? sent, String? real) {
    final a = sent ?? '';
    const mono = TextStyle(fontFamily: 'monospace', fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 2, color: AvColors.ink);
    if (real == null || real.isEmpty) return Text(a.isEmpty ? '—' : a, style: mono);
    return Text.rich(TextSpan(children: [
      for (var i = 0; i < a.length; i++)
        TextSpan(
          text: a[i],
          style: i < real.length && real[i] == a[i] ? mono : mono.copyWith(color: AvColors.bad, backgroundColor: AvColors.badBg),
        ),
    ]), key: const Key('cs-sent'));
  }

  Widget _card(Map<String, dynamic> r) {
    final id = (r['id'] as num).toInt();
    final status = '${r['status']}';
    final member = [r['member_no'], r['member_name']].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
    final (pillText, pillColor) = switch (status) {
      'accepted' => ('✓ Accepted', AvColors.ok),
      'rejected' => ('✗ Rejected', AvColors.bad),
      _ => ('⚠ Waiting', AvColors.warn),
    };
    Widget cell(String label, Widget value, [String? small]) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AvColors.muted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            value,
            if (small != null) Text(small, style: const TextStyle(fontSize: 12, color: AvColors.muted)),
          ]),
        );
    return Card(
      key: Key('cs-row-$id'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r['pigeon_ring'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text('${member.isEmpty ? '—' : member}${r['loft_name'] != null ? ' · ${r['loft_name']}' : ''}', style: const TextStyle(color: AvColors.muted)),
              ]),
            ),
            Text(pillText, style: TextStyle(color: pillColor, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 6),
          Text('${r['race_name']} · sent ${phDateTime(r['sent_at'])}', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            cell('Code sent', _codeDiff(r['code'] as String?, r['scratch_code'] as String?)),
            cell("Bird's sticker", Text('${r['scratch_code'] ?? 'No scratch code'}', style: const TextStyle(fontFamily: 'monospace', fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 2)),
                'Barcode ${r['barcode'] ?? '—'}'),
            cell('Speed · Rank', Text(r['speed_m_per_min'] == null ? '—' : '${speed(r['speed_m_per_min'])} m/min', style: const TextStyle(fontWeight: FontWeight.w700)),
                r['rank'] == null ? '—' : '#${r['rank']}'),
          ]),
          const SizedBox(height: 10),
          if (status == 'waiting' && _rejecting != id)
            Row(children: [
              Expanded(child: FilledButton(key: Key('cs-accept-$id'), onPressed: () => _decide([id], true), child: const Text('Accept'))),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: Key('cs-reject-$id'),
                  style: OutlinedButton.styleFrom(foregroundColor: AvColors.bad),
                  onPressed: () => setState(() {
                    _rejecting = id;
                    _reason.clear();
                  }),
                  child: const Text('Reject'),
                ),
              ),
            ]),
          if (status == 'waiting' && _rejecting == id) ...[
            TextField(
              key: const Key('cs-reason'),
              controller: _reason,
              maxLength: 300,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Reason (the member sees it)', hintText: 'For example: the sticker on the bird has another code'),
            ),
            Row(children: [
              Expanded(
                child: FilledButton(
                  key: Key('cs-reject-confirm-$id'),
                  style: FilledButton.styleFrom(backgroundColor: AvColors.bad),
                  onPressed: () {
                    if (_reason.text.trim().isEmpty) return showMessage(context, 'Write the reason for the reject (the member sees it).', error: true);
                    _decide([id], false, _reason.text.trim());
                  },
                  child: const Text('Reject this bird'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () => setState(() => _rejecting = null), child: const Text('Cancel'))),
            ]),
          ],
          if (status != 'waiting')
            Text(
              [
                '${status == 'accepted' ? 'Accepted' : 'Rejected'}${r['decided_by'] != null ? ' by ${r['decided_by']}' : ''}',
                if (r['decided_at'] != null) phDateTime(r['decided_at']),
                if (r['reason'] != null && '${r['reason']}'.isNotEmpty) '${r['reason']}',
              ].join(' · '),
              style: const TextStyle(fontSize: 12.5, color: AvColors.muted),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Check sticker', club: widget.club, subtitle: '${_counts['waiting'] ?? 0} waiting', pigeon: 'pigeon-side'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text("Birds a member saved with a sticker code that did not match. They show in the results with a Check sticker tag. Check the code against the bird's sticker, then accept it (a normal clocking) or reject it (the bird leaves the results).",
                  style: TextStyle(color: AvColors.muted)),
              if (widget.admin)
                SwitchListTile(
                  key: const Key('cs-allow'),
                  contentPadding: EdgeInsets.zero,
                  value: _allow,
                  onChanged: _toggleAllow,
                  title: const Text('Allow Check sticker clocking', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Members can save a code that did not match for one of their birds.'),
                ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: [for (final (k, l) in _tabs) ButtonSegment(value: k, label: Text('$l ${_counts[k] ?? 0}', key: Key('cs-tab-$k')))],
                selected: {_status},
                showSelectedIcon: false,
                onSelectionChanged: (s) {
                  setState(() => _status = s.first);
                  _load();
                },
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('cs-date'),
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(_date == null ? 'Any race date' : 'Race date $_date'),
                  ),
                ),
                if (_date != null)
                  IconButton(
                    tooltip: 'Any date',
                    onPressed: () {
                      setState(() => _date = null);
                      _load();
                    },
                    icon: const Icon(Icons.close),
                  ),
                if (_status == 'waiting' && _rows.length > 1) ...[
                  const SizedBox(width: 8),
                  FilledButton(key: const Key('cs-accept-all'), onPressed: _acceptAll, child: const Text('Accept all')),
                ],
              ]),
              const SizedBox(height: 12),
              if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
              if (_error != null) Note(errorText(_error!), kind: NoteKind.bad),
              if (!_loading && _error == null && _rows.isEmpty)
                Note(_status == 'waiting'
                    ? 'Nothing to check. When a member saves a clocking with Check sticker, it shows here.'
                    : 'No $_status birds${_date != null ? ' on this date' : ''}.'),
              if (!_loading) for (final r in _rows) _card(r),
            ]),
          ),
        ]),
      ),
    );
  }
}
