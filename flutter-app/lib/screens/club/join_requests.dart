// Club → Member requests (club administrator): members of other clubs asking to
// race with this club. Each shows the members already in the club with the same
// name or loft name (a warning only), "Approve as" (merge the account into one of
// them, or a new member with a Member ID), Approve and Decline.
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
  final Future<int> Function(List<int> ids, bool approve, List<String>? memberNos, List<int?>? links)? decide;

  @override
  State<JoinRequestsScreen> createState() => _JoinRequestsScreenState();
}

class _JoinRequestsScreenState extends State<JoinRequestsScreen> {
  List<Map<String, dynamic>> _requests = [];
  final Map<int, TextEditingController> _nos = {};
  /// Per request: the member to merge into (absent: a new member).
  final Map<int, int?> _link = {};
  int _next = 1;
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
      _next = (data['next_member_no'] as num?)?.toInt() ?? 1;
      final list = List<Map<String, dynamic>>.from((data['requests'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
      for (final c in _nos.values) {
        c.dispose();
      }
      _nos.clear();
      _link.clear();
      for (final r in list) {
        final id = (r['id'] as num).toInt();
        _link[id] = (r['suggested_member_id'] as num?)?.toInt();
        _nos[id] = TextEditingController(text: _link[id] == null ? '${_next++}' : '');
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

  /// The member with the same name AND loft who has their own login (no free one): a new
  /// member would be a second one with that name and loft, so the admin is warned.
  Map<String, dynamic>? _sameWithLogin(Map<String, dynamic> r) {
    final lofts = {for (final m in (r['loft_matches'] as List? ?? const [])) m['id']};
    final same = [for (final m in (r['name_matches'] as List? ?? const [])) if (lofts.contains(m['id'])) Map<String, dynamic>.from(m as Map)];
    if (same.isEmpty || same.any((m) => m['has_login'] != true)) return null;
    return same.first;
  }

  Future<void> _decide(Map<String, dynamic> r, bool approve) async {
    final id = (r['id'] as num).toInt();
    final link = _link[id];
    final into = link == null ? null : mergeCandidates(r).where((m) => m['id'] == link).firstOrNull;
    final no = _nos[id]?.text.trim() ?? '';
    if (approve && link == null && no.isEmpty) return showMessage(context, 'Give the member a Member ID.', error: true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? 'Approve ${r['full_name'] ?? r['loft_name']}?' : 'Decline ${r['full_name'] ?? r['loft_name']}?'),
        content: Text(!approve
            ? 'They can ask again later.'
            : into != null
                ? 'Their account is merged into ${into['full_name']} (ID ${into['member_no']}): the same Member ID, birds and races. No new member is made.'
                : 'They become a member of your club with Member ID $no.${_sameWithLogin(r) != null ? ' This makes a second member with the same name and loft as ${_sameWithLogin(r)!['full_name']} (ID ${_sameWithLogin(r)!['member_no']}).' : ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(key: const Key('join-confirm'), onPressed: () => Navigator.pop(context, true), child: Text(approve ? 'Approve' : 'Decline')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await (widget.decide ?? Api.decideJoinRequests)([id], approve, approve ? [no] : null, approve ? [link] : null);
      if (mounted) {
        showMessage(context, !approve ? 'Request declined.' : into != null ? 'Approved: merged into ${into['full_name']}.' : 'Approved: now a member of your club.');
      }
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
        if (_sameWithLogin(r) != null) ...[
          const SizedBox(height: 6),
          Note('Already in your club with their own login. Approving as a new member makes a second member with the same name and loft.', kind: NoteKind.warn, key: Key('join-login-warn-$id')),
        ],
        if (r['claim_member_id'] != null) ...[
          const SizedBox(height: 6),
          Note('Member says this is them', key: Key('join-claimed-$id')),
        ],
        const SizedBox(height: 12),
        if (mergeCandidates(r).isNotEmpty) ...[
          DropdownButtonFormField<int>(
            key: Key('join-as-$id'),
            initialValue: _link[id] ?? 0,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Approve as'),
            items: [
              for (final m in mergeCandidates(r))
                DropdownMenuItem(
                  value: (m['id'] as num).toInt(),
                  enabled: m['has_login'] != true,
                  child: Text(mergeLabel(m), maxLines: 2, style: TextStyle(color: m['has_login'] == true ? AvColors.muted : null)),
                ),
              const DropdownMenuItem(value: 0, child: Text('A new member')),
            ],
            onChanged: (v) => setState(() {
              _link[id] = v == null || v == 0 ? null : v;
              if (_link[id] == null && (_nos[id]?.text.trim() ?? '').isEmpty) _nos[id]?.text = '${_next++}';
            }),
          ),
          const SizedBox(height: 10),
        ],
        if (_link[id] == null) TextField(controller: _nos[id], key: Key('join-no-$id'), decoration: const InputDecoration(labelText: 'Member ID')),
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
