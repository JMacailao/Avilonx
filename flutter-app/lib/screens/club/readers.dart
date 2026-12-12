// Club → Loft readers: the RFID readers registered for this club (by the Super
// Admin), with the loft they clock for and whether they are online.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class ReadersScreen extends StatefulWidget {
  const ReadersScreen({super.key, this.club});
  final String? club;

  @override
  State<ReadersScreen> createState() => _ReadersScreenState();
}

class _ReadersScreenState extends State<ReadersScreen> {
  late Future<List<Map<String, dynamic>>> _readers = Api.readers();

  Future<void> _reload() async {
    setState(() {
      _readers = Api.readers();
    });
    await _readers.catchError((_) => <Map<String, dynamic>>[]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: RefreshIndicator(
          onRefresh: _reload,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _readers,
            builder: (context, snap) {
              final list = snap.data ?? const [];
              final online = list.where((d) => d['is_online'] == true).length;
              return ListView(padding: EdgeInsets.zero, children: [
                AvHeader(title: 'Loft readers', club: widget.club, subtitle: snap.hasData ? '$online of ${list.length} online' : null, pigeon: 'pigeon-side'),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (snap.connectionState != ConnectionState.done) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
                    if (snap.hasError) Note(errorText(snap.error!), kind: NoteKind.bad),
                    if (snap.hasData && list.isEmpty) const Note('No loft readers yet. The Super Admin registers each reader for the club.'),
                    for (final d in list) ...[
                      SectionCard(
                        title: '${d['name']}',
                        subtitle: d['member_name'] == null ? 'Register mode (not linked to a loft)' : 'Clocks for ${d['member_name']}',
                        icon: Icons.sensors,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Wrap(spacing: 8, runSpacing: 6, children: [
                            Pill(d['is_online'] == true ? 'Online' : 'Offline', kind: d['is_online'] == true ? NoteKind.ok : NoteKind.warn),
                            Pill('Serial ${d['serial']}'),
                            if (((d['pending_taps'] as num?) ?? 0) > 0) Pill('${d['pending_taps']} taps waiting', kind: NoteKind.warn),
                          ]),
                          const SizedBox(height: 8),
                          Text('Last seen: ${phDateTime(d['last_heartbeat_at'] ?? d['last_seen_at'], seconds: false)}', style: const TextStyle(color: AvColors.muted, fontSize: 13)),
                          if (d['last_tag'] != null) Text('Last tag: ${formatNfcUid('${d['last_tag']}')}', style: const TextStyle(color: AvColors.muted, fontSize: 13)),
                        ]),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ]),
                ),
              ]);
            },
          ),
        ),
      );
}
