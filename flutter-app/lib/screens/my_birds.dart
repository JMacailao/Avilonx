// More → My birds (member): the birds bonded to you in your clubs, with ring,
// name, colour, loft and RFID tag. The club bonds birds; you can see them here.
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class MyBirdsScreen extends StatefulWidget {
  const MyBirdsScreen({super.key, required this.profile, this.club});
  final Profile profile;
  final String? club;

  @override
  State<MyBirdsScreen> createState() => _MyBirdsScreenState();
}

class _MyBirdsScreenState extends State<MyBirdsScreen> {
  late Future<List<Map<String, dynamic>>> _birds = _get();
  String _search = '';

  Future<List<Map<String, dynamic>>> _get() async => Api.myBirds(await Api.myMemberIds(widget.profile));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: RefreshIndicator(
          onRefresh: () async {
            setState(() {
              _birds = _get();
            });
            await _birds.catchError((_) => <Map<String, dynamic>>[]);
          },
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _birds,
            builder: (context, snap) {
              final all = snap.data ?? const [];
              final q = _search.trim().toUpperCase();
              final list = q.isEmpty
                  ? all
                  : all.where((b) => '${b['ring_number']} ${b['bird_name'] ?? ''} ${b['nfc_tag'] ?? ''}'.toUpperCase().contains(q)).toList();
              final active = all.where((b) => b['status'] == 'active').length;
              return ListView(padding: EdgeInsets.zero, children: [
                AvHeader(title: 'My birds', club: widget.club, subtitle: snap.hasData ? '$active active · ${all.length} in all' : null, pigeon: 'pigeon-curious'),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextField(
                      key: const Key('birds-search'),
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Ring number, name or tag'),
                    ),
                    const SizedBox(height: 12),
                    if (snap.connectionState != ConnectionState.done) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
                    if (snap.hasError) Note(errorText(snap.error!), kind: NoteKind.bad),
                    if (snap.hasData && all.isEmpty) const Note('No bonded birds yet. Your club bonds each bird (ring, photo and RFID tag) on Bird bonding.'),
                    for (final b in list)
                      Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: b['status'] == 'active' ? AvColors.blueLight : AvColors.line,
                            child: Icon(b['bond_type'] == 'ring' ? Icons.qr_code_2 : Icons.contactless, color: AvColors.blue),
                          ),
                          title: Row(children: [
                            Flexible(child: Text('${b['ring_number']}', style: const TextStyle(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                            AgeTag(b['age_class']),
                          ]),
                          subtitle: Text([
                            if ('${b['bird_name'] ?? ''}'.isNotEmpty) '${b['bird_name']}',
                            if ('${b['color'] ?? ''}'.isNotEmpty) '${b['color']}',
                            if ('${b['loft_name'] ?? ''}'.isNotEmpty) '${b['loft_name']}',
                            b['nfc_tag'] == null ? 'Ring only' : 'Tag ${formatNfcUid('${b['nfc_tag']}')}',
                          ].join(' · ')),
                          trailing: Pill(b['status'] == 'active' ? 'Active' : 'Retired', kind: b['status'] == 'active' ? NoteKind.ok : NoteKind.info),
                        ),
                      ),
                  ]),
                ),
              ]);
            },
          ),
        ),
      );
}
