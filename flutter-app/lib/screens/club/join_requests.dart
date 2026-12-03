// Club → Member requests (club administrator): members of other clubs asking to
// race with this club. Each shows the members already in the club with the same
// name or loft name (a warning only), a Member ID box, Approve and Decline.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../club_admin_logic.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class JoinRequestsScreen extends StatefulWidget {
  const JoinRequestsScreen({super.key, this.club, this.load, this.decide});
  final String? club;
  /// For tests: the requests and the decision (default: the server).
  final Future<Map<String, dynamic>> Function()? load;
  final Future<int> Function(List<int> ids, bool approve, List<String>? memberNos)? decide;

  @override
  State<JoinRequestsScreen> createState() => _JoinRequestsScreenState();
}

class _JoinRequestsScreenState extends State<JoinRequestsScreen> {
  List<Map<String, dynamic>> _requests = [];
  final Map<int, TextEditingController> _nos = {};
  String? _error;
  bool _loading = true, _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _nos.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await (widget.load ?? Api.joinRequests)();
      var next = (data['next_member_no'] as num?)?.toInt() ?? 1;
      final list = List<Map<String, dynamic>>.from((data['requests'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
      for (final c in _nos.values) {
        c.dispose();
      }
      _nos.clear();
      for (final r in list) {
        _nos[(r['id'] as num).toInt()] = TextEditingController(text: '${next++}');
      }
      if (mounted) {
        setState(() {
          _requests = list;
          _error = null;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = errorText(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _decide(Map<String, dynamic> r, bool approve) async {
    final id = (r['id'] as num).toInt();
    final no = _nos[id]?.text.trim() ?? '';
    if (approve && no.isEmpty) return showMessage(context, 'Give the member a Member ID.', error: true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? 'Approve ${r['full_name'] ?? r['loft_name']}?' : 'Decline ${r['full_name'] ?? r['loft_name']}?'),
        content: Text(approve ? 'They become a member of your club with Member ID $no.' : 'They can ask again later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(key: const Key('join-confirm'), onPressed: () => Navigator.pop(context, true), child: Text(approve ? 'Approve' : 'Decline')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await (widget.decide ?? Api.decideJoinRequests)([id], approve, approve ? [no] : null);
      if (mounted) showMessage(context, approve ? 'Approved: now a member of your club.' : 'Request declined.');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    if (mounted) setState(() => _busy = false);
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: EdgeInsets.zero, children: [
            AvHeader(title: 'Member requests', club: widget.club, subtitle: _loading ? null : '${_requests.length} waiting', pigeon: 'pigeon-side'),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
                if (_error != null) Note(_error!, kind: NoteKind.bad),
                if (!_loading && _error == null && _requests.isEmpty) const Note('No requests right now. Members of other clubs who want to race with your club appear here.'),
                for (final r in _requests) ...[_card(r), const SizedBox(height: 12)],
              ]),
            ),
          ]),
        ),
      );

  Widget _card(Map<String, dynamic> r) {
    final id = (r['id'] as num).toInt();
    final warnings = duplicateLines(r);
    return SectionCard(
      key: Key('join-request-$id'),
      title: '${r['full_name'] ?? '—'}',
      subtitle: 'Loft: ${r['loft_name']}${r['phone'] != null ? ' · ${r['phone']}' : ''}',
      icon: Icons.person_add_alt_1_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Member of: ${r['clubs'] ?? '—'} · asked ${phDateTime(r['created_at'], seconds: false)}', style: const TextStyle(color: AvColors.muted, fontSize: 13)),
        if (r['same_loft'] == false) const Text('Different loft from their first club', style: TextStyle(color: AvColors.muted, fontSize: 13, fontWeight: FontWeight.w700)),
        if ('${r['message'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('“${r['message']}”', style: const TextStyle(fontStyle: FontStyle.italic))),
        const SizedBox(height: 10),
        Note(warnings.isEmpty ? newToClubText : warnings.join('\n'), kind: warnings.isEmpty ? NoteKind.ok : NoteKind.warn, key: Key('join-dup-$id')),
        const SizedBox(height: 12),
        TextField(controller: _nos[id], key: Key('join-no-$id'), decoration: const InputDecoration(labelText: 'Member ID')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(key: Key('join-decline-$id'), onPressed: _busy ? null : () => _decide(r, false), child: const Text('Decline'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(key: Key('join-approve-$id'), onPressed: _busy ? null : () => _decide(r, true), child: const Text('Approve'))),
        ]),
      ]),
    );
  }
}
