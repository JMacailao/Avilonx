// More → Join a club (member): ask another club to let you race with it. The
// club administrator approves it (Member requests). Requests waiting can be
// cancelled; answered ones show for 30 days.
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class JoinClubScreen extends StatefulWidget {
  const JoinClubScreen({super.key, this.club});
  final String? club;

  @override
  State<JoinClubScreen> createState() => _JoinClubScreenState();
}

class _JoinClubScreenState extends State<JoinClubScreen> {
  late Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _data = _get();
  final _loft = TextEditingController(), _message = TextEditingController();
  int? _clubId;
  bool _sending = false;

  Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _get() async => (await Api.myClubs(), await Api.allClubs());

  @override
  void dispose() {
    _loft.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_clubId == null) return showMessage(context, 'Choose a club.', error: true);
    if (_loft.text.trim().length < 2) return showMessage(context, 'Enter your loft name.', error: true);
    setState(() => _sending = true);
    try {
      await Api.joinClub(_clubId!, _loft.text, _message.text);
      _message.clear();
      _clubId = null;
      if (mounted) showMessage(context, 'Request sent. The club administrator will approve it.');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    if (mounted) {
      setState(() {
        _sending = false;
        _data = _get();
      });
    }
  }

  Future<void> _cancel(int id) async {
    try {
      await Api.cancelJoin(id);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    if (mounted) setState(() => _data = _get());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: FutureBuilder<(Map<String, dynamic>, List<Map<String, dynamic>>)>(
          future: _data,
          builder: (context, snap) {
            final mine = List<Map<String, dynamic>>.from(snap.data?.$1['clubs'] ?? const []);
            final requests = List<Map<String, dynamic>>.from(snap.data?.$1['requests'] ?? const []);
            final taken = {...mine.map((c) => c['club_id']), ...requests.where((r) => r['status'] == 'pending').map((r) => r['club_id'])};
            final choices = (snap.data?.$2 ?? const []).where((c) => !taken.contains(c['club_id'])).toList();
            if (_loft.text.isEmpty && mine.isNotEmpty) _loft.text = '${mine.first['loft_name'] ?? ''}';
            return ListView(padding: EdgeInsets.zero, children: [
              AvHeader(title: 'Join a club', club: widget.club, pigeon: 'pigeon-side'),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (snap.connectionState != ConnectionState.done) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
                  if (snap.hasError) Note(errorText(snap.error!), kind: NoteKind.bad),
                  if (snap.hasData) ...[
                    SectionCard(
                      title: 'Ask to join',
                      subtitle: 'Race with another club too. Your birds and loft stay the same; the club gives you a Member ID.',
                      icon: Icons.group_add_outlined,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (choices.isEmpty)
                          const Note('You are a member of every club, or your requests are waiting.')
                        else ...[
                          DropdownButtonFormField<int>(
                            key: const Key('join-club'),
                            initialValue: _clubId,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Club'),
                            items: [for (final c in choices) DropdownMenuItem(value: (c['club_id'] as num).toInt(), child: Text('${c['club_name']}'))],
                            onChanged: (v) => setState(() => _clubId = v),
                          ),
                          const SizedBox(height: 10),
                          TextField(controller: _loft, key: const Key('join-loft'), decoration: const InputDecoration(labelText: 'Loft name')),
                          const SizedBox(height: 10),
                          TextField(controller: _message, maxLength: 500, maxLines: 2, decoration: const InputDecoration(labelText: 'Message to the club (optional)')),
                          const SizedBox(height: 8),
                          MainButton(label: 'Send request', icon: Icons.send, busy: _sending, onPressed: _send),
                        ],
                      ]),
                    ),
                    if (requests.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SectionCard(
                        title: 'My requests',
                        icon: Icons.hourglass_top,
                        child: Column(children: [
                          for (final r in requests)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('${r['club_name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: Text('Asked ${phDateTime(r['created_at'], seconds: false)}'),
                              trailing: r['status'] == 'pending'
                                  ? TextButton(onPressed: () => _cancel((r['id'] as num).toInt()), child: const Text('Cancel'))
                                  : Pill(r['status'] == 'approved' ? 'Approved' : 'Declined', kind: r['status'] == 'approved' ? NoteKind.ok : NoteKind.bad),
                            ),
                        ]),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text('Switch your clubs On or Off in Settings → My clubs.', style: TextStyle(color: AvColors.muted, fontSize: 13)),
                  ],
                ]),
              ),
            ]);
          },
        ),
      );
}
